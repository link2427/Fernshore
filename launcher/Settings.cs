using System;
using System.IO;
using System.Web.Script.Serialization;

namespace Fernshore.Launcher
{
    /// launcher.json: what the player chose on the settings page.
    public class Settings
    {
        public bool autoGame { get; set; } = true;
        public bool autoLauncher { get; set; } = true;
        public bool stayOpen { get; set; } = false;

        public static Settings Load(string file)
        {
            try { return new JavaScriptSerializer().Deserialize<Settings>(File.ReadAllText(file)) ?? new Settings(); }
            catch (Exception) { return new Settings(); }      // never saved, or unreadable
        }

        public void Save(string file)
        {
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(file));
                File.WriteAllText(file, new JavaScriptSerializer().Serialize(this));
            }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { }
        }
    }
}
