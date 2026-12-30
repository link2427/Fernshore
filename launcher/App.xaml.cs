using System;
using System.Linq;
using System.Threading;
using System.Windows;

namespace Fernshore.Launcher
{
    public partial class App : Application
    {
        Mutex only;

        protected override void OnStartup(StartupEventArgs e)
        {
            base.OnStartup(e);
            var updated = e.Args.Contains("--updated");
            only = new Mutex(false, "Local\\FernshoreLauncher");
            bool mine;
            // After an update of the launcher itself the old copy may still be closing, so wait for it.
            try { mine = only.WaitOne(updated ? 10000 : 0); }
            catch (AbandonedMutexException) { mine = true; }
            if (!mine) { ShowTheOther(); Shutdown(); return; }
            var window = new MainWindow(updated);
            wake = new EventWaitHandle(false, EventResetMode.AutoReset, Wake);
            ThreadPool.RegisterWaitForSingleObject(wake, (s, late) => Dispatcher.BeginInvoke((Action)window.ComeForward), null, -1, false);
            window.Show();
        }

        // Starting the launcher a second time brings the open one to the front.
        const string Wake = "Local\\FernshoreLauncherWake";
        EventWaitHandle wake;
        static void ShowTheOther()
        {
            if (EventWaitHandle.TryOpenExisting(Wake, out var other)) using (other) other.Set();
        }
    }
}
