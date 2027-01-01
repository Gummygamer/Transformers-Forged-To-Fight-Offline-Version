"""Run with .NET 8 or newer. Compare a year of generated routes with the recorded output of the original Java sampler."""
import subprocess
import tempfile
from pathlib import Path

SHELL = Path(__file__).resolve().parents[2] / "mono310/launcher/shell"
SOURCE = SHELL / "Tftf/TftfDailyRoutes.cs"
# SHA-256 of both routes for days 20000 to 20365, one per line, from the launcher 1.2 add-on's DailyRoutes.java.
REFERENCE = "080da02b79800b7fa0cec729552bafa6c26ce0ff2b731390d67c07a7be9c5263"


def test_routes():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / "scores").write_bytes((SHELL / "daily/laya-scores-v1.bin").read_bytes())
        (root / "Test.csproj").write_text("""<Project Sdk="Microsoft.NET.Sdk">
<PropertyGroup><TargetFramework>net8.0</TargetFramework><RollForward>Major</RollForward><OutputType>Exe</OutputType>
<DefineConstants>UNITY_ANDROID</DefineConstants></PropertyGroup></Project>""")
        (root / SOURCE.name).write_bytes(SOURCE.read_bytes())
        (root / "Program.cs").write_text("""
using System;
using System.IO;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
namespace UnityEngine {
    static class Debug { public static string Last; public static void LogWarning(string msg) { Last = msg; } }
}
class Program {
    static void Main() {
        byte[] data = File.ReadAllBytes("scores");
        TftfDailyRoutes.Start("logs", data);
        if (UnityEngine.Debug.Last != null) throw new Exception(UnityEngine.Debug.Last);
        if (Directory.GetFiles("logs", "daily-*").Length != 2) throw new Exception("today and tomorrow expected");
        TftfDailyRoutes.Start("bad", new byte[3]);      // the server falls back to its bundled routes
        if (UnityEngine.Debug.Last == null || Directory.Exists("bad")) throw new Exception("bad scores accepted");
        var scores = new float[36];
        Buffer.BlockCopy(data, 0, scores, 0, 144);
        var generate = typeof(TftfDailyRoutes).GetMethod("Generate", BindingFlags.Static | BindingFlags.NonPublic);
        var all = new StringBuilder();
        for (long day = 20000; day < 20366; day++) {
            generate.Invoke(null, new object[] { ".", scores, day });
            all.Append(File.ReadAllText("daily-" + day));
        }
        Console.WriteLine(Convert.ToHexString(SHA256.HashData(Encoding.ASCII.GetBytes(all.ToString()))).ToLower());
    }
}
""")
        out = subprocess.run(["dotnet", "run"], cwd=root, check=True, capture_output=True, text=True).stdout
        assert out.split()[-1] == REFERENCE, out


if __name__ == "__main__":
    test_routes()
    print("ok")
