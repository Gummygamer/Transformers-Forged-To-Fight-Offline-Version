"""Run with .NET 8 and JDK 17+. Compare both samplers for a year."""
import subprocess
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
SOURCE = HERE.parents[1] / "mono310/launcher/shell/Tftf/TftfDailyIos.cs"


def test_embedded_routes():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        daily = root / "daily"
        daily.mkdir()
        scores = (SOURCE.parents[1] / "ios/daily/laya-scores-v1.bin").read_bytes()
        (daily / "laya-scores-v1.bin").write_bytes(scores)
        (root / "scores").write_bytes(scores)
        # Compile the actual Android sampling methods without Android or ONNX dependencies.
        java = (HERE / "DailyRoutes.java").read_text()
        (root / "Reference.java").write_text("""
import java.nio.*;
import java.nio.file.*;
import java.util.Random;
class Reference {
    public static void main(String[] args) throws Exception {
        FloatBuffer data = ByteBuffer.wrap(Files.readAllBytes(Path.of("scores")))
                                     .order(ByteOrder.LITTLE_ENDIAN).asFloatBuffer();
        String[] previous = new String[2];
        for (int day = 20000; day < 20366; day++) {
            Random rng = new Random(day);
            for (int mode = 0; mode < 2; mode++) {
                float[] scores = new float[3];
                data.position(3 * ((day + mode * 5) % 12)).get(scores);
                previous[mode] = freshRoute(scores, rng, previous[mode], mode == 0 ? 7 : 11);
                System.out.println(previous[mode]);
            }
        }
    }
""" + java[java.index("    static String freshRoute"):])
        expected = subprocess.check_output(["java", "Reference.java"], cwd=root)
        (root / "reference").write_bytes(expected)
        (root / "Test.csproj").write_text("""<Project Sdk="Microsoft.NET.Sdk">
<PropertyGroup><TargetFramework>net8.0</TargetFramework><OutputType>Exe</OutputType>
<DefineConstants>UNITY_IOS</DefineConstants></PropertyGroup></Project>""")
        (root / SOURCE.name).write_bytes(SOURCE.read_bytes())
        (root / "Program.cs").write_text("""
using System;
using System.IO;
using System.Reflection;
using Addon = TftfDailyAddon;
namespace UnityEngine {
    static class Application { public static string streamingAssetsPath = Directory.GetCurrentDirectory(); }
    static class Debug { public static void LogWarning(string msg) { throw new Exception(msg); } }
}
class Program {
    static void Main(string[] args) {
        Directory.CreateDirectory("tftf");
        if (!Addon.ServerEnvironment("tftf").Contains("TFTF_DAILY_MISSIONS=1")) throw new Exception();
        if (Directory.GetFiles("tftf/Server/logs", "daily-*").Length != 2) throw new Exception();
        var scores = new float[36];
        Buffer.BlockCopy(File.ReadAllBytes("daily/laya-scores-v1.bin"), 0, scores, 0, 144);
        var generate = typeof(Addon).GetMethod("Generate", BindingFlags.Static | BindingFlags.NonPublic);
        using var reference = File.OpenText("reference");
        for (long day = 20000; day < 20366; day++) {
            generate.Invoke(null, new object[] { ".", scores, day });
            string[] lines = File.ReadAllLines("daily-" + day);
            if (lines.Length != 2 || lines[0] != reference.ReadLine() || lines[1] != reference.ReadLine())
                throw new Exception("route mismatch on " + day);
        }
    }
}
""")
        subprocess.run(["dotnet", "run"], cwd=root, check=True)


if __name__ == "__main__":
    test_embedded_routes()
