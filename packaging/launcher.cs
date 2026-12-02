using System;
using System.Diagnostics;
using System.IO;
using System.Text;
using System.Windows.Forms;

namespace PaperMindLauncher
{
    internal static class Program
    {
        [STAThread]
        private static int Main(string[] args)
        {
            try
            {
                string appDir = AppDomain.CurrentDomain.BaseDirectory.TrimEnd('\\', '/');
                string[] candidates = new[]
                {
                    Path.Combine(appDir, "runtime", "python", "python.exe"),
                    Path.Combine(appDir, ".venv", "Scripts", "python.exe")
                };

                string pythonExe = null;
                foreach (string c in candidates)
                {
                    if (File.Exists(c))
                    {
                        pythonExe = c;
                        break;
                    }
                }

                if (pythonExe == null)
                {
                    MessageBox.Show(
                        "未找到 PaperMind 内嵌 Python 运行时：\n" + candidates[0] + "\n\n请确认已完整解压压缩包，不要单独移动 PaperMind.exe。",
                        "PaperMind 启动失败",
                        MessageBoxButtons.OK,
                        MessageBoxIcon.Error);
                    return 1;
                }

                StringBuilder argBuilder = new StringBuilder("-m backend.desktop");
                foreach (string a in args)
                {
                    argBuilder.Append(' ');
                    if (a.IndexOfAny(new[] { ' ', '\t', '"' }) >= 0)
                    {
                        argBuilder.Append('"').Append(a.Replace("\"", "\\\"")).Append('"');
                    }
                    else
                    {
                        argBuilder.Append(a);
                    }
                }

                ProcessStartInfo psi = new ProcessStartInfo
                {
                    FileName = pythonExe,
                    Arguments = argBuilder.ToString(),
                    WorkingDirectory = appDir,
                    UseShellExecute = false,
                    CreateNoWindow = true,
                    RedirectStandardError = true,
                    RedirectStandardOutput = true,
                    StandardErrorEncoding = Encoding.UTF8,
                    StandardOutputEncoding = Encoding.UTF8
                };

                psi.EnvironmentVariables["PYTHONUTF8"] = "1";
                psi.EnvironmentVariables["PYTHONNOUSERSITE"] = "1";
                psi.EnvironmentVariables["PYTHONDONTWRITEBYTECODE"] = "1";

                using (Process proc = Process.Start(psi))
                {
                    if (proc == null)
                    {
                        MessageBox.Show("无法启动 PaperMind 后台运行时。", "PaperMind 启动失败", MessageBoxButtons.OK, MessageBoxIcon.Error);
                        return 1;
                    }

                    StringBuilder errBuf = new StringBuilder();
                    StringBuilder outBuf = new StringBuilder();
                    proc.ErrorDataReceived += (s, ev) => { if (ev.Data != null && errBuf.Length < 4000) errBuf.AppendLine(ev.Data); };
                    proc.OutputDataReceived += (s, ev) => { if (ev.Data != null && outBuf.Length < 4000) outBuf.AppendLine(ev.Data); };
                    proc.BeginErrorReadLine();
                    proc.BeginOutputReadLine();
                    proc.WaitForExit();

                    if (proc.ExitCode != 0)
                    {
                        string detail = errBuf.Length > 0 ? errBuf.ToString().Trim() : outBuf.ToString().Trim();
                        if (detail.Length > 1000) detail = detail.Substring(detail.Length - 1000);
                        MessageBox.Show(
                            "PaperMind 运行时异常退出（代码 " + proc.ExitCode + "）：\n\n" +
                            (string.IsNullOrEmpty(detail) ? "请查看 storage\\runtime-logs 中的日志文件。" : detail),
                            "PaperMind 启动提示",
                            MessageBoxButtons.OK,
                            MessageBoxIcon.Warning);
                    }
                    return proc.ExitCode;
                }
            }
            catch (Exception ex)
            {
                MessageBox.Show("PaperMind 启动失败：\n" + ex.Message, "PaperMind 错误", MessageBoxButtons.OK, MessageBoxIcon.Error);
                return 1;
            }
        }
    }
}
