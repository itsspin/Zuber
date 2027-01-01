using System;
using System.Windows.Forms;
using System.Net;
using System.Reflection;
using System.Runtime.Versioning;

[assembly: AssemblyTitle("Zuber Helper")]
[assembly: AssemblyProduct("Zuber Helper")]
[assembly: AssemblyVersion("1.0.1.0")]
[assembly: AssemblyFileVersion("1.0.1.0")]
[assembly: TargetFramework(".NETFramework,Version=v4.8")]

namespace ZuberHelper
{
    internal static class Program
    {
        [STAThread]
        static int Main(string[] args)
        {
            ServicePointManager.SecurityProtocol = SecurityProtocolType.Tls12;
            if (args.Length == 0)
            {
                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);
                Application.Run(new Dashboard());
                return 0;
            }
            // Unattended one-shot sync for testing or a user-managed launcher.
            if (args.Length != 4 || (args[0] != "--sync" && args[0] != "--local" && args[0] != "--preview"))
            {
                Console.Error.WriteLine("Usage: ZuberHelper.exe --sync|--local|--preview <_forever_ folder> US-PvE H");
                return 2;
            }
            try
            {
                var r=Sync.Run(args[1],args[0]!="--local",args[0]!="--preview",args[2],args[3]);
                if (r.ListDrivers>=0)
                    Console.WriteLine("{0} {1}: {2} drivers, {3} riders, {4} clickers, {5} names.",
                        args[2],args[3],r.ListDrivers,r.Riders,r.Clickers,r.ListDrivers+r.Riders+r.Clickers);
                Console.WriteLine("Local {0}, shared {1}, routes {2}, servers {3}. {4}",r.Local,r.Imported,r.Routes,r.Servers,r.Note);
                return 0;
            }
            catch (Exception e)
            {
                Console.Error.WriteLine(e.Message);
                return 1;
            }
        }
    }
}
