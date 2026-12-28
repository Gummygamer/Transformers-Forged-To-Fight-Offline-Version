// Newly authored. The optional daily missions add-on (tools/daily_android/build_addon.py): Laya, its inference runtime
// and the code that runs it, about 600 MB. It is unpacked into tftf/daily, where TftfProcess.java finds it at the next
// start and turns Daily Patrol and Daily Expedition on. The in-game Settings screen drives it (TftfMain/TftfDailyAddonUi).
using System.IO;
using System.IO.Compression;
using System.Threading;
using UnityEngine;

#if !UNITY_IOS || UNITY_EDITOR
public static class TftfDailyAddon
{
    public const string FileName = "tftf-daily-missions-addon-1.2.zip";
    const string Marker = "tftf-daily-addon.txt";
    const long UnpackedBytes = 650L << 20;      // model 570 MiB + runtime for one ABI + working room

    public enum State { Idle, Working, Done, Failed }

    static volatile State _state;
    static volatile float _progress;
    public static State Current { get { return _state; } }
    public static float Progress { get { return _progress; } }
    public static string Error { get; private set; }

    public static string Root { get { return Path.Combine(Application.persistentDataPath, "tftf"); } }
    static string Dir { get { return Path.Combine(Root, "daily"); } }

    public static bool Supported
    {
#if UNITY_ANDROID && !UNITY_EDITOR
        get { return true; }
#else
        get { return false; }
#endif
    }

    public static bool Installed
    {
        get { return File.Exists(Path.Combine(Dir, "classes.dex")) && File.Exists(Path.Combine(Dir, "daily-int8.onnx")); }
    }

    static string Abi { get { return System.IntPtr.Size == 8 ? "arm64-v8a" : "armeabi-v7a"; } }

    /// <summary>null when the file is the add-on, "unreadable" when the picked descriptor cannot be read in place, else a message.</summary>
    public static string Validate(string path)
    {
        try
        {
            using (var zip = new ZipArchive(File.OpenRead(path), ZipArchiveMode.Read))
            {
                if (zip.GetEntry(Marker) == null || zip.GetEntry("daily-int8.onnx") == null)
                    return "That file is not the daily missions add-on. Choose " + FileName + ".";
                if (zip.GetEntry("lib/" + Abi + "/libonnxruntime.so") == null)
                    return "That add-on has no support for this phone (" + Abi + ").";
                return null;
            }
        }
        catch (System.Exception e)
        {
            return path.StartsWith("/proc/self/fd/") ? "unreadable" : "That file could not be read: " + e.Message;
        }
    }

    public static long FreeBytes()
    {
#if UNITY_ANDROID && !UNITY_EDITOR
        try
        {
            using (var fs = new AndroidJavaObject("android.os.StatFs", Application.persistentDataPath))
                return fs.Call<long>("getAvailableBytes");
        }
        catch { return -1; }
#else
        return -1;
#endif
    }

    /// <summary>The space the add-on needs, in bytes, or 0 when there is enough.</summary>
    public static long MissingBytes(bool alsoCopy)
    {
        long need = UnpackedBytes + (alsoCopy ? UnpackedBytes : 0), free = FreeBytes();
        return free >= 0 && free < need ? need - free : 0;
    }

    /// <summary>Unpacks the add-on for this phone's ABI on a worker thread; deleteAfter is a temporary copy to remove.</summary>
    public static void Install(string path, string deleteAfter)
    {
        if (_state == State.Working) return;
        _state = State.Working; _progress = 0; Error = null;
        string root = Root, abi = Abi;
        var t = new Thread(() =>
        {
            string dir = Path.Combine(root, "daily"), tmp = dir + ".new";
            try
            {
                if (Directory.Exists(tmp)) Directory.Delete(tmp, true);
                Directory.CreateDirectory(tmp);
                using (var zip = new ZipArchive(File.OpenRead(path), ZipArchiveMode.Read))
                {
                    long total = 0, done = 0;
                    foreach (var e in zip.Entries) if (Wanted(e.FullName, abi)) total += e.Length;
                    var buffer = new byte[1 << 20];
                    foreach (var e in zip.Entries)
                    {
                        if (!Wanted(e.FullName, abi)) continue;
                        string dest = Path.Combine(tmp, e.FullName);
                        Directory.CreateDirectory(Path.GetDirectoryName(dest));
                        using (var input = e.Open())
                        using (var output = File.Create(dest))
                        {
                            int n;
                            while ((n = input.Read(buffer, 0, buffer.Length)) > 0)
                            {
                                output.Write(buffer, 0, n);
                                done += n;
                                _progress = total > 0 ? (float)done / total : 1f;
                            }
                        }
                    }
                }
                if (!File.Exists(Path.Combine(tmp, "classes.dex")) || !File.Exists(Path.Combine(tmp, "daily-int8.onnx")))
                    throw new IOException("the add-on is incomplete");
                if (Directory.Exists(dir)) Directory.Delete(dir, true);
                Directory.Move(tmp, dir);
                _state = State.Done;
            }
            catch (System.Exception e)
            {
                try { if (Directory.Exists(tmp)) Directory.Delete(tmp, true); } catch { }
                Error = e.Message;
                _state = State.Failed;
            }
            finally
            {
                if (deleteAfter != null) try { File.Delete(deleteAfter); } catch { }
            }
        });
        t.IsBackground = true;
        t.Start();
    }

    // Only this phone's native libraries; nothing outside the add-on folder.
    static bool Wanted(string name, string abi)
    {
        if (name.EndsWith("/") || name.Contains("..") || name.StartsWith("/")) return false;
        return !name.StartsWith("lib/") || name.StartsWith("lib/" + abi + "/");
    }

    public static void Remove()
    {
        try { if (Directory.Exists(Dir)) Directory.Delete(Dir, true); }
        catch (System.Exception e) { Debug.LogWarning("[TFTF] daily add-on removal: " + e.Message); }
    }

    public static void Restart() { TftfBootstrap.RestartApp(); }
}
#endif
