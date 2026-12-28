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

namespace Fernshore.Launcher
{
    public partial class MainWindow : Window
    {
        readonly Updater updater = new Updater();
        readonly bool justUpdated;
        CancellationTokenSource stop = new CancellationTokenSource();
        Release latest;
        Action onGo;

        public MainWindow(bool justUpdated)
        {
            this.justUpdated = justUpdated;
            InitializeComponent();
            // The same island as outside the window: the beach by day, the campfire after dark.
            var hour = DateTime.Now.Hour;
            Picture.Source = new BitmapImage(new Uri("pack://application:,,,/art/" + (hour >= 7 && hour < 19 ? "day" : "night") + ".jpg"));
            ShowVersion();
            Loaded += async (s, e) => { updater.Tidy(); await Look(); };
            Closing += (s, e) => stop.Cancel();
        }

        /// Looks for a newer version. Someone who already has the game gets it without having to ask.
        async Task Look()
        {
            Show("Checking for updates", "Checking", null);
            try
            {
                latest = await updater.Latest(stop.Token);
                if (!justUpdated && await updater.UpdateSelf(latest, stop.Token))
                {
                    Process.Start(new ProcessStartInfo(Updater.SelfPath, "--updated") { UseShellExecute = false });
                    Application.Current.Shutdown();
                    return;
                }
            }
            catch (OperationCanceledException) when (stop.IsCancellationRequested) { return; }
            catch (Exception)
            {
                if (updater.Current != null) Ready("Could not check for updates. You can still play.");
                else Show("Could not reach the download. Check your internet connection.", "Try again", () => _ = Look());
                return;
            }
            if (!updater.NeedsUpdate(latest)) Ready("Up to date");
            else if (updater.Current != null) await Get();
            else
            {
                ShowNotes(latest.game.version, latest.notes);
                Show("Download size: " + Size(latest.game.size), "Install", () => _ = Get());
            }
        }

        async Task Get()
        {
            var had = updater.Current != null;
            stop = new CancellationTokenSource();
            var mine = stop;
            var doing = (had ? "Updating to " : "Downloading ") + latest.game.version;
            ShowNotes(latest.game.version, latest.notes);
            Show(doing, "Cancel", () => mine.Cancel(), quiet: true);
            BarBox.Visibility = Visibility.Visible;
            Bar.Width = 0;
            var progress = new Progress<double>(f =>
            {
                if (onGo == null || mine.IsCancellationRequested) return;
                Bar.Width = BarBox.ActualWidth * f;
                Status.Text = f < 1 ? doing + ", " + Size((long)(latest.game.size * f)) + " of " + Size(latest.game.size) : "Unpacking";
            });
            string problem = null;
            try { await updater.Install(latest, progress, mine.Token); }
            catch (OperationCanceledException) { problem = "Canceled."; }
            catch (HttpRequestException) { problem = "The download failed. Check your internet connection."; }
            catch (TimeoutException e) { problem = e.Message; }
            catch (InvalidDataException e) { problem = e.Message; }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException)
            {
                problem = "Could not save the game: " + e.Message;
            }
            catch (Exception e) { problem = "The download failed: " + e.Message; }
            onGo = null;      // late progress reports must not write over what follows
            BarBox.Visibility = Visibility.Collapsed;
            ShowVersion();
            if (problem == null) { updater.Tidy(); Ready(had ? "Updated to " + latest.game.version : "Ready to play"); }
            else if (had) Ready(problem + " You can still play " + updater.Current.version + ", but only with friends who also have it.");
            else Show(problem, problem == "Canceled." ? "Install" : "Try again", () => _ = Get());
        }

        void Play()
        {
            try
            {
                Process.Start(new ProcessStartInfo(updater.GamePath)
                {
                    UseShellExecute = false,
                    WorkingDirectory = Path.GetDirectoryName(updater.GamePath)
                });
                Close();
            }
            catch (Exception e) when (e is Win32Exception || e is IOException || e is InvalidOperationException)
            {
                Show("The game did not start: " + e.Message, "Try again", Play);
            }
        }

        void Ready(string text) => Show(text, "Play", Play);

        void Show(string text, string button, Action go, bool quiet = false)
        {
            Status.Text = text;
            Go.Content = button;
            Go.Style = (Style)FindResource(quiet ? "Second" : "Main");
            Go.IsEnabled = go != null;
            onGo = go;
        }

        void ShowVersion()
        {
            var c = updater.Current;
            VersionText.Text = c == null ? "Not installed yet" : "Version " + c.version;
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
                Notes.Children.Add(new TextBlock { Text = text, TextWrapping = TextWrapping.Wrap, LineHeight = 20, Margin = new Thickness(0, 0, 0, 10) });
            }
        }

        static string Size(long bytes) => Math.Max(1, bytes / 1000000) + " MB";

        void GoClicked(object s, RoutedEventArgs e) => onGo?.Invoke();
        void MinimizeClicked(object s, RoutedEventArgs e) => WindowState = WindowState.Minimized;
        void CloseClicked(object s, RoutedEventArgs e) => Close();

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
