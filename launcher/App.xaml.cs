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
            if (!mine) { Shutdown(); return; }
            new MainWindow(updated).Show();
        }
    }
}
