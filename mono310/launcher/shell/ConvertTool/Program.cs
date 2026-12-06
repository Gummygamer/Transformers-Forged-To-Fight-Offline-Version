// PC test harness for Tftf.Convert: converts an extracted assets/bin/Data folder with the same code the launcher runs
// on the phone. Usage: mono ConvertTool.exe <Data dir> <trees.bin> <out bundle>
using System;
using System.IO;
using Tftf.Convert;

class DirSource : IPlayerDataSource
{
    readonly string _dir;
    public DirSource(string dir) { _dir = dir; }
    public byte[] Read(string name)
    {
        string p = Path.Combine(_dir, name);
        return File.Exists(p) ? File.ReadAllBytes(p) : null;
    }
}

static class Program
{
    static int Main(string[] a)
    {
        if ((a.Length == 5 || a.Length == 6) && a[0] == "odr")      // odr <9.2.0 apk> <out dir> <cdn> <cl> [<Netflix 3.0.1 .xapk>]
        {
            if (a.Length == 5) { Tftf.Odr.OdrWadBuilder.Build(a[1], a[2], a[3], a[4], Console.WriteLine); return 0; }
            using (var netflix = Tftf.Odr.SplitApkSet.Open(a[5], Path.Combine(a[2], "split_tmp")))
                Tftf.Odr.OdrWadBuilder.Build(a[1], a[2], a[3], a[4], Console.WriteLine, netflix: netflix);
            return 0;
        }
        if (a.Length == 3 && a[0] == "downgrade")      // downgrade <2021 bundle> <out bundle>
        {
            File.WriteAllBytes(a[2], BundleRetarget.Downgrade(File.ReadAllBytes(a[1])));
            return 0;
        }
        if (a.Length == 3 && a[0] == "tree")      // tree <trees.bin> <engine class id>
        {
            var tdb = TreeDb.Load(File.ReadAllBytes(a[1]));
            foreach (var n in tdb.Engine[int.Parse(a[2])].Flatten())
                Console.WriteLine(new string(' ', n.Level * 2) + n.Type + " " + n.Name + " size=" + n.ByteSize + " flags=" + n.MetaFlag.ToString("x"));
            return 0;
        }
        if (a.Length != 3) { Console.Error.WriteLine("usage: ConvertTool <Data dir> <trees.bin> <out bundle>"); return 2; }
        var db = TreeDb.Load(File.ReadAllBytes(a[1]));
        var stats = new ConvertStats();
        var sw = System.Diagnostics.Stopwatch.StartNew();
        var bundle = PlayerDataConverter.Convert(new DirSource(a[0]), db, stats, s => Console.WriteLine(s));
        File.WriteAllBytes(a[2], bundle);
        File.WriteAllText(a[2] + ".shadermap.txt", stats.ShaderMap);
        Console.WriteLine(stats + " bytes=" + bundle.Length + " seconds=" + sw.Elapsed.TotalSeconds.ToString("F1"));
        return 0;
    }
}
