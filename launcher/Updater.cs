using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Net.Http;
using System.Reflection;
using System.Security.Cryptography;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;

namespace Fernshore.Launcher
{
    /// One file of a release, as latest.json describes it.
    public class Download
    {
        public string version { get; set; }
        public string file { get; set; }
        public long size { get; set; }
        public string sha256 { get; set; }
    }

    /// latest.json: build.ps1 writes it and every release carries it.
    public class Release
    {
        public string notes { get; set; }
        public Download game { get; set; }
        public Download launcher { get; set; }
    }

    /// installed.json: which of the folders in versions\ is the one to play.
    public class Installed
    {
        public string version { get; set; }
        public string sha256 { get; set; }
        public string folder { get; set; }
        public string notes { get; set; }
    }

    /// Finds, downloads and unpacks releases. Knows nothing about the window.
    public class Updater
    {
        const string Repo = "https://github.com/link2427/Fernshore";
        const string GameExe = "Fernshore.exe";

        // Both can be pointed elsewhere to try a release before it is published. See launcher\README.md.
        readonly string source = (Environment.GetEnvironmentVariable("FERNSHORE_SOURCE") ?? Repo).TrimEnd('/');
        readonly string home = Environment.GetEnvironmentVariable("FERNSHORE_HOME")
            ?? Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Fernshore");

        readonly HttpClient http = new HttpClient { Timeout = Timeout.InfiniteTimeSpan };
        readonly JavaScriptSerializer json = new JavaScriptSerializer();

        public Installed Current { get; private set; }

        string Versions => Path.Combine(home, "versions");
        string Record => Path.Combine(home, "installed.json");
        static string Self => Assembly.GetExecutingAssembly().Location;
        public string GamePath => Current == null ? null : Path.Combine(Versions, Current.folder, GameExe);

        public Updater()
        {
            http.DefaultRequestHeaders.UserAgent.ParseAdd("Fernshore-Launcher");
            try { Current = json.Deserialize<Installed>(File.ReadAllText(Record)); }
            catch (Exception) { }      // not installed yet, or unreadable: the same thing to the player
            if (Current != null && (string.IsNullOrEmpty(Current.folder) || !File.Exists(GamePath))) Current = null;
        }

        /// Asks GitHub for the newest release. This is a plain file, not the GitHub API, so there is no request limit.
        public async Task<Release> Latest(CancellationToken stop)
        {
            using (var limit = CancellationTokenSource.CreateLinkedTokenSource(stop))
            {
                limit.CancelAfter(15000);
                using (var r = await http.GetAsync(source + "/releases/latest/download/latest.json", limit.Token))
                {
                    r.EnsureSuccessStatusCode();
                    var found = json.Deserialize<Release>(await r.Content.ReadAsStringAsync());
                    Check(found?.game);
                    if (found.launcher != null) Check(found.launcher);
                    return found;
                }
            }
        }

        /// The version and file name end up in paths and addresses, so only plain ones are let through.
        static void Check(Download d)
        {
            if (d == null || d.size <= 0
                || !Regex.IsMatch(d.version ?? "", @"^\d+(\.\d+){1,3}$")
                || !Regex.IsMatch(d.file ?? "", @"^[A-Za-z0-9][A-Za-z0-9._-]*$")
                || !Regex.IsMatch(d.sha256 ?? "", "^[0-9a-f]{64}$"))
                throw new InvalidDataException("The release information could not be read.");
        }

        /// Any difference counts, not only a higher number: two players can only meet on the same version.
        public bool NeedsUpdate(Release latest) => Current == null || Current.sha256 != latest.game.sha256;

        /// The version being played is not touched until the new one is complete and checked.
        public async Task Install(Release latest, IProgress<double> progress, CancellationToken stop)
        {
            var g = latest.game;
            Directory.CreateDirectory(Versions);
            var zip = Path.Combine(home, "download.zip");
            var staging = Path.Combine(home, "unpacking");
            var folder = g.version + "-" + g.sha256.Substring(0, 8);
            var target = Path.Combine(Versions, folder);
            try
            {
                await Fetch(g, latest, zip, progress, stop);
                await Task.Run(() =>
                {
                    Remove(staging);
                    ZipFile.ExtractToDirectory(zip, staging);
                    if (!File.Exists(Path.Combine(staging, GameExe)))
                        throw new InvalidDataException("The download has no game in it.");
                    Remove(target);
                    Directory.Move(staging, target);
                });
                var now = new Installed { version = g.version, sha256 = g.sha256, folder = folder, notes = latest.notes };
                File.WriteAllText(Record + ".new", json.Serialize(now));
                if (File.Exists(Record)) File.Replace(Record + ".new", Record, null);
                else File.Move(Record + ".new", Record);
                Current = now;
            }
            finally
            {
                Try(() => File.Delete(zip));
                Try(() => Remove(staging));
            }
        }

        async Task Fetch(Download d, Release latest, string to, IProgress<double> progress, CancellationToken stop)
        {
            // Named by version rather than "latest", so a release made meanwhile cannot mix the two up.
            var url = source + "/releases/download/v" + latest.game.version + "/" + d.file;
            using (var stall = CancellationTokenSource.CreateLinkedTokenSource(stop))
            {
                stall.CancelAfter(30000);
                try
                {
                    using (var r = await http.GetAsync(url, HttpCompletionOption.ResponseHeadersRead, stall.Token))
                    using (stall.Token.Register(r.Dispose))
                    {
                        r.EnsureSuccessStatusCode();
                        using (var sha = SHA256.Create())
                        using (var from = await r.Content.ReadAsStreamAsync())
                        using (var file = File.Create(to))
                        {
                            var part = new byte[1 << 17];
                            long done = 0;
                            int n;
                            while ((n = await from.ReadAsync(part, 0, part.Length, stall.Token)) > 0)
                            {
                                stall.CancelAfter(30000);
                                done += n;
                                if (done > d.size) throw new InvalidDataException("The download was damaged on the way.");
                                sha.TransformBlock(part, 0, n, null, 0);
                                await file.WriteAsync(part, 0, n, stall.Token);
                                progress?.Report((double)done / d.size);
                            }
                            sha.TransformFinalBlock(part, 0, 0);
                            var got = BitConverter.ToString(sha.Hash).Replace("-", "").ToLowerInvariant();
                            if (done != d.size || got != d.sha256)
                                throw new InvalidDataException("The download was damaged on the way.");
                        }
                    }
                }
                catch (Exception) when (stop.IsCancellationRequested) { throw new OperationCanceledException(stop); }
                catch (Exception e) when (stall.IsCancellationRequested && !(e is InvalidDataException))
                {
                    throw new TimeoutException("The connection stopped responding.", e);
                }
            }
        }

        public static Version SelfVersion
        {
            get
            {
                var v = Assembly.GetExecutingAssembly().GetName().Version;
                return new Version(v.Major, v.Minor, v.Build);
            }
        }

        public bool LauncherNeedsUpdate(Release latest) => latest?.launcher != null && new Version(latest.launcher.version) > SelfVersion;

        /// Puts the release's launcher in the place of this one. Start SelfPath afterwards; this copy keeps running until it closes.
        public async Task UpdateSelf(Release latest, IProgress<double> progress, CancellationToken stop)
        {
            var fresh = Self + ".new";
            var old = Self + ".old";
            try
            {
                await Fetch(latest.launcher, latest, fresh, progress, stop);
                File.Delete(old);
                File.Move(Self, old);      // Windows lets a running program be renamed, but not overwritten
                try { File.Move(fresh, Self); }
                catch (Exception) { File.Move(old, Self); throw; }
            }
            finally { Try(() => File.Delete(fresh)); }
        }

        /// Takes the game off this computer. Worlds are kept elsewhere and stay.
        public void Uninstall()
        {
            foreach (var dir in Directory.Exists(Versions) ? Directory.GetDirectories(Versions) : new string[0])
            {
                var exe = Path.Combine(dir, GameExe);
                if (File.Exists(exe)) File.Delete(exe);      // fails while it runs, before anything else is touched
                Remove(dir);
            }
            File.Delete(Record);
            Current = null;
        }

        public string SettingsPath => Path.Combine(home, "launcher.json");
        public string GameFolder => Current == null ? null : Path.GetDirectoryName(GamePath);
        public static string Worlds => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Godot", "app_userdata", "Fernshore", "islands");

        /// The game started from here, also when an earlier launcher did it.
        public Process Running()
        {
            if (Current == null) return null;
            foreach (var p in Process.GetProcessesByName(Path.GetFileNameWithoutExtension(GameExe)))
                try { if (string.Equals(p.MainModule.FileName, GamePath, StringComparison.OrdinalIgnoreCase)) return p; }
                catch (Exception) { }      // not ours to look at, or just closed
            return null;
        }

        public static string SelfPath => Self;

        /// Removes what earlier versions left behind. A version that is still being played stays until next time.
        public void Tidy()
        {
            Try(() => File.Delete(Self + ".old"));
            if (Current == null || !Directory.Exists(Versions)) return;
            foreach (var dir in Directory.GetDirectories(Versions).Where(d => Path.GetFileName(d) != Current.folder))
                Try(() =>
                {
                    var exe = Path.Combine(dir, GameExe);
                    if (File.Exists(exe)) File.Delete(exe);      // fails while it runs, before anything else is touched
                    Directory.Delete(dir, true);
                });
        }

        static void Remove(string dir) { if (Directory.Exists(dir)) Directory.Delete(dir, true); }
        static void Try(Action a) { try { a(); } catch (Exception) { } }
    }
}
