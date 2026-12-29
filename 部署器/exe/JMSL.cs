// JMSL.exe：双击就打开部署器。界面和逻辑都在 deploy\*.ps1，这里只负责在自己的进程里运行它们，
// 这样任务栏显示的是 JMSL 的图标和名字，也没有黑色窗口。由 build.ps1 用系统自带的 csc 编译。
using System;
using System.Diagnostics;
using System.IO;
using System.Management.Automation;
using System.Management.Automation.Runspaces;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

[assembly: AssemblyTitle("JMSL 服务器部署器（SLATT团队定制版）")]
[assembly: AssemblyProduct("JMSL")]
[assembly: AssemblyCompany("Jinkra")]
[assembly: AssemblyCopyright("© Jinkra")]
[assembly: AssemblyVersion("0.0.0.0")]

static class Program {
    [DllImport("kernel32.dll")] static extern bool AttachConsole(int pid);

    // 部署器要调用 netstat 这类命令行程序。先借一个没有窗口的控制台，它们就不会一个个弹出黑色窗口
    static void BorrowConsole() {
        try {
            var info = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "cmd.exe"), "/q /k") { UseShellExecute = false, CreateNoWindow = true, RedirectStandardInput = true, RedirectStandardOutput = true };
            using (var p = Process.Start(info)) {
                for (int i = 0; i < 40 && !AttachConsole(p.Id); i++) Thread.Sleep(25);
                p.StandardInput.Close();
                if (!p.WaitForExit(2000)) p.Kill();
            }
        } catch (Exception) { }
    }

    [STAThread]
    static int Main(string[] args) {
        string exe = Assembly.GetExecutingAssembly().Location, script = Path.Combine(Path.GetDirectoryName(exe), "deploy", "launcher.ps1");
        if (!File.Exists(script)) {
            MessageBox.Show("旁边没有 deploy 文件夹。\n\n请把压缩包完整解压，再双击里面的 JMSL.exe，不要单独把它拿出来。\n想放到桌面，可以右键它，发送到桌面快捷方式。", "JMSL", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            return 1;
        }
        BorrowConsole();
        Directory.SetCurrentDirectory(Path.GetDirectoryName(exe));
        // 只对这个进程有效，不改系统的脚本执行策略
        Environment.SetEnvironmentVariable("PSExecutionPolicyPreference", "Bypass");
        Environment.SetEnvironmentVariable("JMSL_EXE", exe);
        try {
            using (var space = RunspaceFactory.CreateRunspace()) {
                space.ApartmentState = ApartmentState.STA;
                space.ThreadOptions = PSThreadOptions.UseCurrentThread;
                space.Open();
                using (var ps = PowerShell.Create()) {
                    ps.Runspace = space;
                    ps.AddCommand(script);
                    // -名字 值，或单独的 -开关
                    for (int i = 0; i < args.Length; i++) {
                        if (!args[i].StartsWith("-")) continue;
                        if (i + 1 < args.Length && !args[i + 1].StartsWith("-")) ps.AddParameter(args[i].Substring(1), args[++i]);
                        else ps.AddParameter(args[i].Substring(1), true);
                    }
                    ps.Invoke();
                }
            }
            return 0;
        } catch (Exception e) {
            MessageBox.Show("JMSL 打不开：\n\n" + e.Message + "\n\n可以先双击 start-all.bat 打开。", "JMSL", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }
}
