using System;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Net.Http;
using System.Runtime.InteropServices;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Interop;
using System.Windows.Media.Imaging;
using System.Windows.Shell;
using System.Windows.Threading;

namespace Fernshore.Launcher
{
    public partial class MainWindow : Window
    {
        readonly Updater updater = new Updater();
        readonly Settings settings;
        readonly DispatcherTimer again = new DispatcherTimer { Interval = TimeSpan.FromMinutes(20) };
        bool justUpdated;
        CancellationTokenSource stop = new CancellationTokenSource();
        Release latest;
        Action onGo;
        bool busy;              // checking, downloading or replacing something
        Process game;

        public MainWindow(bool justUpdated)
        {
            this.justUpdated = justUpdated;
            settings = Settings.Load(updater.SettingsPath);
            InitializeComponent();
            // Noon by day, the campfire at dusk after dark.
            var hour = DateTime.Now.Hour;
            Picture.Source = new BitmapImage(new Uri("pack://application:,,,/art/" + (hour >= 7 && hour < 18 ? "day" : "night") + ".jpg"));
            AutoGame.IsChecked = settings.autoGame;
            AutoLauncher.IsChecked = settings.autoLauncher;
            StayOpen.IsChecked = settings.stayOpen;
            LauncherVersion.Text = "Launcher " + Updater.SelfVersion.ToString(3);
            ShowVersion();
            again.Tick += async (s, e) => { if (!busy && game == null) await Look(true); };
            Loaded += async (s, e) =>
            {
                updater.Tidy();
                again.Start();
                var running = updater.Running();
                if (running != null) Watch(running);
                else await Look();
            };
            Closing += (s, e) => stop.Cancel();
        }

        // ------------------------------------------------------------ updates
        /// Looks for a newer launcher first, then for a newer game. Quiet: nothing changes on the page unless there is one.
        async Task Look(bool quiet = false)
        {
            if (busy) return;
            stop = new CancellationTokenSource();
            Busy(true);
            LauncherStatus.Text = "Checking for updates";
            if (!quiet) Show("Checking for updates", "Checking", null);
            try { latest = await updater.Latest(stop.Token); }
            catch (OperationCanceledException) when (stop.IsCancellationRequested) { Busy(false); return; }
            catch (Exception)
            {
                Busy(false);
                LauncherStatus.Text = "Could not check for updates.";
                if (quiet) return;
                if (updater.Current != null) Ready("Could not check for updates. You can still play.");
                else Show("Could not reach the download. Check your internet connection.", "Try again", () => _ = Look());
                return;
            }
            Busy(false);
            ShowLauncherUpdate();
            // Only once by itself, so a launcher that cannot be replaced does not keep trying.
            if (updater.LauncherNeedsUpdate(latest) && settings.autoLauncher && !justUpdated && !quiet)
            {
                justUpdated = true;
                if (await GetLauncher()) return;
            }
            if (!updater.NeedsUpdate(latest)) { if (!quiet) Ready("Ready to play"); }
            else if (updater.Current == null) Offer();
            else if (settings.autoGame) await Get();
            else
            {
                ShowNotes(latest.game.version, latest.notes);
                Show("Version " + latest.game.version + " is available. Friends need the same version to play together.", "Update", () => _ = Get());
            }
        }

        void Offer()
        {
            ShowNotes(latest.game.version, latest.notes);
            Show("Version " + latest.game.version + " is ready to install", "Install", () => _ = Get());
            VersionText.Text = Size(latest.game.size) + " download";
        }

        void ShowLauncherUpdate()
        {
            var newer = updater.LauncherNeedsUpdate(latest);
            LauncherButton.Visibility = LauncherButton2.Visibility = newer ? Visibility.Visible : Visibility.Collapsed;
            LauncherStatus.Text = newer ? "Version " + latest.launcher.version + " is available." : "Up to date. Last checked " + DateTime.Now.ToShortTimeString() + ".";
        }

        /// Replaces this program and starts the new one. False when that did not work: this one still does.
        async Task<bool> GetLauncher()
        {
            var mine = stop = new CancellationTokenSource();
            Busy(true);
            var was = Status.Text;
            var button = Go.Content as string;
            var go = onGo;
            LauncherStatus.Text = "Updating to " + latest.launcher.version;
            Show("Updating the launcher to " + latest.launcher.version, "Updating", null);
            var bar = Track(latest.launcher.size, null, mine);
            string problem = null;
            try
            {
                await updater.UpdateSelf(latest, bar, mine.Token);
                Process.Start(new ProcessStartInfo(Updater.SelfPath, "--updated") { UseShellExecute = false });
                Application.Current.Shutdown();
                return true;
            }
            catch (Exception e) { problem = e is OperationCanceledException ? "Canceled." : Reason(e, "Could not replace the launcher: "); }
            HideBar();
            Busy(false);
            LauncherStatus.Text = "The launcher was not updated. " + problem;
            Show(was, button, go);
            return false;
        }

        async Task Get()
        {
            if (busy) return;
            var had = updater.Current != null;
            var same = had && !updater.NeedsUpdate(latest);
            var mine = stop = new CancellationTokenSource();
            Busy(true);
            var doing = (same ? "Reinstalling " : had ? "Updating to " : "Installing ") + latest.game.version;
            ShowNotes(latest.game.version, latest.notes);
            Show(doing, "Cancel", () => mine.Cancel(), quiet: true);
            string problem = null;
            try { await updater.Install(latest, Track(latest.game.size, "Unpacking", mine), mine.Token); }
            catch (OperationCanceledException) { problem = "Canceled."; }
            catch (Exception e) { problem = Reason(e, "Could not save the game: "); }
            HideBar();
            Busy(false);
            ShowVersion();
            if (problem == null) { updater.Tidy(); Ready(same ? "Reinstalled" : had ? "Updated to " + latest.game.version : "Ready to play"); }
            else if (same && updater.Current != null) Ready(problem + " The installed game was not changed.");
            else if (had) Show(problem + " You can still play " + updater.Current.version + " with friends who have it too.", "Play", Play);
            else Show(problem, problem == "Canceled." ? "Install" : "Try again", () => _ = Get());
        }

        static string Reason(Exception e, string saving)
        {
            if (e is HttpRequestException) return "The download failed. Check your internet connection.";
            if (e is TimeoutException || e is InvalidDataException) return e.Message;
            if (e is IOException || e is UnauthorizedAccessException) return saving + e.Message;
            return "The download failed: " + e.Message;
        }

        /// Shows the bar and returns what fills it: how far, how fast and how long still.
        IProgress<double> Track(long size, string afterwards, CancellationTokenSource mine)
        {
            BarBox.Visibility = Visibility.Visible;
            VersionText.Visibility = Visibility.Collapsed;
            Bar.Width = 0;
            Numbers.Text = "";
            Taskbar.ProgressState = TaskbarItemProgressState.Normal;
            Taskbar.ProgressValue = 0;
            var clock = Stopwatch.StartNew();
            double shown = -1, from = 0, speed = 0;
            var tracked = ++tracking;
            return new Progress<double>(f =>
            {
                if (tracked != tracking || mine.IsCancellationRequested) return;      // a late report must not write over what follows
                Bar.Width = BarBox.ActualWidth * f;
                Taskbar.ProgressValue = f;
                if (f >= 1)
                {
                    if (afterwards == null) return;
                    Status.Text = afterwards;
                    Numbers.Text = "";
                    Taskbar.ProgressState = TaskbarItemProgressState.Indeterminate;
                    return;
                }
                var now = clock.Elapsed.TotalSeconds;
                if (shown >= 0 && now - shown < 0.5) return;
                if (shown >= 0)
                {
                    var fresh = (f - from) * size / (now - shown);
                    speed = speed == 0 ? fresh : speed * 0.75 + fresh * 0.25;
                }
                shown = now;
                from = f;
                Numbers.Text = Size((long)(size * f)) + " of " + Size(size) + (speed > 1 ? "   ·   " + (speed / 1e6).ToString("0.0") + " MB/s   ·   " + Remaining(size * (1 - f) / speed) : "");
            });
        }
        int tracking;

        static string Remaining(double seconds) => seconds < 60 ? Math.Max(1, (int)seconds) + " s left" : (int)Math.Ceiling(seconds / 60) + " min left";

        void HideBar()
        {
            tracking++;
            BarBox.Visibility = Visibility.Collapsed;
            VersionText.Visibility = Visibility.Visible;
            Numbers.Text = "";
            Taskbar.ProgressState = TaskbarItemProgressState.None;
        }

        // ------------------------------------------------------------ playing
        void Play()
        {
            try
            {
                var started = Process.Start(new ProcessStartInfo(updater.GamePath) { UseShellExecute = false, WorkingDirectory = updater.GameFolder });
                if (settings.stayOpen) Watch(started);
                else Close();
            }
            catch (Exception e) when (e is Win32Exception || e is IOException || e is InvalidOperationException)
            {
                Show("The game did not start: " + e.Message, "Try again", Play);
            }
        }

        void Watch(Process started)
        {
            game = started;
            Show("Fernshore is running", "Playing", null);
            Busy(busy);
            game.EnableRaisingEvents = true;
            game.Exited += (s, e) => Dispatcher.BeginInvoke((Action)Stopped);
            if (game.HasExited) Stopped();
        }

        async void Stopped()
        {
            if (game == null) return;
            game = null;
            Busy(busy);
            Ready("Ready to play");
            await Look();
        }

        // ------------------------------------------------------------ the page
        void Ready(string text) => Show(text, "Play", Play);

        void Show(string text, string button, Action go, bool quiet = false)
        {
            Status.Text = text;
            Go.Content = button;
            Go.Style = (Style)FindResource(quiet ? "Second" : "Main");
            Go.IsEnabled = go != null;
            onGo = go;
        }

        void Busy(bool on)
        {
            busy = on;
            var still = !on && game == null;
            CheckButton.IsEnabled = LauncherButton.IsEnabled = LauncherButton2.IsEnabled = still;
            RepairButton.IsEnabled = RemoveButton.IsEnabled = still && updater.Current != null;
        }

        void ShowVersion()
        {
            var c = updater.Current;
            VersionText.Text = c == null ? "Not installed" : "Version " + c.version;
            FolderText.Text = c == null ? "Not installed" : updater.GameFolder;
            FolderButton.IsEnabled = c != null;
            WorldsButton.IsEnabled = Directory.Exists(Updater.Worlds);
            Busy(busy);
            if (c != null) ShowNotes(c.version, c.notes);
        }

        void ShowNotes(string version, string notes)
        {
            NotesBox.Visibility = string.IsNullOrWhiteSpace(notes) ? Visibility.Hidden : Visibility.Visible;
            NotesTitle.Text = "New in " + version;
            Notes.Children.Clear();
            // Each "- " in CHANGELOG.md starts a new point; other lines carry on the one before.
            foreach (var point in Regex.Split(notes ?? "", @"(?:^|\n)\s*[-*]\s+|\n\s*\n"))
            {
                var text = Regex.Replace(point, @"\s*\n\s*", " ").Replace("**", "").Replace("`", "").Trim();
                if (text == "") continue;
                Notes.Children.Add(new TextBlock { Text = text, TextWrapping = TextWrapping.Wrap, LineHeight = 20, Margin = new Thickness(0, 0, 0, 12) });
            }
        }

        static string Size(long bytes) => Math.Max(1, bytes / 1000000) + " MB";

        void GoClicked(object s, RoutedEventArgs e) => onGo?.Invoke();
        void MinimizeClicked(object s, RoutedEventArgs e) => WindowState = WindowState.Minimized;
        void CloseClicked(object s, RoutedEventArgs e) => Close();

        void TabChanged(object s, RoutedEventArgs e)
        {
            if (SettingsPage == null) return;      // still being made
            var on = SettingsTab.IsChecked == true;
            SettingsPage.Visibility = on ? Visibility.Visible : Visibility.Collapsed;
            PlayPage.Visibility = on ? Visibility.Collapsed : Visibility.Visible;
            sure = false;
            RemoveButton.Content = "Uninstall";
        }

        void SettingClicked(object s, RoutedEventArgs e)
        {
            settings.autoGame = AutoGame.IsChecked == true;
            settings.autoLauncher = AutoLauncher.IsChecked == true;
            settings.stayOpen = StayOpen.IsChecked == true;
            settings.Save(updater.SettingsPath);
        }

        async void CheckClicked(object s, RoutedEventArgs e) { justUpdated = true; await Look(); }      // a launcher found by hand is offered, not taken
        async void UpdateLauncherClicked(object s, RoutedEventArgs e) => await GetLauncher();

        async void RepairClicked(object s, RoutedEventArgs e)
        {
            var had = updater.Current?.sha256;
            if (latest == null) { justUpdated = true; await Look(); }
            if (updater.Current?.sha256 != had) return;      // just got a new one
            if (latest != null && !busy) await Get();
        }

        bool sure;
        void RemoveClicked(object s, RoutedEventArgs e)
        {
            if (!sure)      // the second click does it
            {
                sure = true;
                RemoveButton.Content = "Uninstall the game?";
                return;
            }
            sure = false;
            RemoveButton.Content = "Uninstall";
            string problem = null;
            try { updater.Uninstall(); }
            catch (Exception x) when (x is IOException || x is UnauthorizedAccessException) { problem = "Could not uninstall: " + x.Message; }
            ShowVersion();
            if (problem != null) Status.Text = problem;
            else if (latest != null) Offer();
            else Show("Not installed", "Install", () => _ = Look());
        }

        void FolderClicked(object s, RoutedEventArgs e) => Open(updater.GameFolder);
        void WorldsClicked(object s, RoutedEventArgs e) => Open(Updater.Worlds);
        static void Open(string folder)
        {
            if (Directory.Exists(folder)) Process.Start(new ProcessStartInfo(folder) { UseShellExecute = true });
        }

        void ShortcutClicked(object s, RoutedEventArgs e)
        {
            try
            {
                dynamic shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
                dynamic link = shell.CreateShortcut(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), "Fernshore.lnk"));
                link.TargetPath = Updater.SelfPath;
                link.WorkingDirectory = Path.GetDirectoryName(Updater.SelfPath);
                link.Save();
                LauncherStatus.Text = "Shortcut added to the desktop.";
            }
            catch (Exception x) { LauncherStatus.Text = "Could not add the shortcut: " + x.Message; }
        }

        public void ComeForward()
        {
            if (WindowState == WindowState.Minimized) WindowState = WindowState.Normal;
            Activate();
        }

        protected override void OnSourceInitialized(EventArgs e)
        {
            base.OnSourceInitialized(e);
            var round = 2;      // rounded corners on Windows 11; Windows 10 ignores this
            DwmSetWindowAttribute(new WindowInteropHelper(this).Handle, 33, ref round, sizeof(int));
        }

        [DllImport("dwmapi.dll")]
        static extern int DwmSetWindowAttribute(IntPtr window, int attribute, ref int value, int size);
    }
}
