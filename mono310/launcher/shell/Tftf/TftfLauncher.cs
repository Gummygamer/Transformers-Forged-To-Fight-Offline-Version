// Newly authored. First-run screen: the user picks their own 3.1.0 and 9.2.0 APKs and the Netflix 3.0.1 release (split
// package, e.g. .xapk), then the installer prepares the
// game data on the phone. Shown only until installation has completed once.
using System.Collections;
using System.IO;
using UnityEngine;
using UnityEngine.Networking;

public sealed class TftfLauncher : MonoBehaviour
{
    public const string LauncherVersion = "1.1.1";   // the launcher's own version; the game inside stays 3.1.0
#if UNITY_STANDALONE_WIN
    const string DeviceName = "PC";
#elif UNITY_IOS
    const string DeviceName = "device";
#else
    const string DeviceName = "phone";
#endif
    public const bool RestartAfterInstall = true;
    string _root;
    const int Slots = 3;                           // 0 = 3.1.0 APK, 1 = 9.2.0 APK, 2 = Netflix 3.0.1 release
    string[] _names = { "", "", "" };
    string[] _paths = { "", "", "" };
    bool _installing, _finished;
    byte[] _trees;
    Texture2D _logo;
    string _message = "";
    GUIStyle _label, _button, _small;

    public bool Finished { get { return _finished; } }

    public static TftfLauncher Create(string root)
    {
        var go = new GameObject("TftfLauncher");   // the Java picker reports to this name
        DontDestroyOnLoad(go);
        var cam = go.AddComponent<Camera>();       // nothing else renders yet: clear to black so the GUI redraws cleanly
        cam.clearFlags = CameraClearFlags.SolidColor;
        cam.backgroundColor = Color.black;
        cam.cullingMask = 0;
        var l = go.AddComponent<TftfLauncher>();
        l._root = root;
        return l;
    }

    IEnumerator Start()
    {
        var req = UnityWebRequest.Get(StreamUrl("trees.bin"));
        yield return req.SendWebRequest();
        if (req.result == UnityWebRequest.Result.Success) _trees = req.downloadHandler.data;
        else _trees = ResolveTrees();
        if (_trees == null) _message = "Launcher data is missing from this build.";
        // Test hook: tftf/autopick.txt (three lines: the 3.1.0 APK, the 9.2.0 APK and the Netflix 3.0.1 package paths, readable by the app) pre-selects the
        // files, so automated tests do not have to drive the system file picker.
        try
        {
            string hook = Path.Combine(_root, "autopick.txt");
            if (File.Exists(hook))
            {
                var lines = File.ReadAllLines(hook);
                for (int slot = 0; slot < Slots && slot < lines.Length; slot++)
                {
                    string path = lines[slot].Trim();
                    if (path.Length == 0 || !File.Exists(path)) continue;
                    string problem = Validate(path, slot);
                    if (problem != null) { _message = problem; continue; }
                    _paths[slot] = path; _names[slot] = Path.GetFileName(path);
                }
            }
            for (int slot = 0; slot < Slots; slot++)
            {
                if (string.IsNullOrEmpty(_paths[slot]))
                {
                    string candidate = Path.Combine(_root, "picked_" + slot + ".apk");
                    if (File.Exists(candidate) && Validate(candidate, slot) == null)
                    {
                        _paths[slot] = candidate;
                        _names[slot] = Path.GetFileName(candidate);
                    }
                }
            }
        }
        catch (System.Exception e) { Debug.LogWarning("[TFTF] autopick failed: " + e.Message); }
        var logo = UnityWebRequestTexture.GetTexture(StreamUrl("revival-icon.png"));
        yield return logo.SendWebRequest();
        if (logo.result == UnityWebRequest.Result.Success) _logo = DownloadHandlerTexture.GetContent(logo);
    }

    public static string StreamUrl(string name)
    {
#if UNITY_STANDALONE_WIN
        return "file:///" + Path.Combine(Application.streamingAssetsPath, name).Replace('\\', '/');
#elif UNITY_IOS
        return new System.Uri(Application.streamingAssetsPath + "/" + name).AbsoluteUri;     // iOS needs file:// (Data/Raw is a folder)
#else
        return Application.streamingAssetsPath + "/" + name;
#endif
    }

    static byte[] ResolveTrees()
    {
        try
        {
            string apkPath = Application.dataPath;
            if (File.Exists(apkPath))
            {
                using (var zip = new System.IO.Compression.ZipArchive(File.OpenRead(apkPath), System.IO.Compression.ZipArchiveMode.Read))
                {
                    var entry = zip.GetEntry("assets/trees.bin");
                    if (entry != null)
                    {
                        using (var s = entry.Open())
                        using (var ms = new MemoryStream())
                        {
                            s.CopyTo(ms);
                            return ms.ToArray();
                        }
                    }
                }
            }
        }
        catch (System.Exception e) { Debug.LogWarning("[TFTF] ResolveTrees zip failed: " + e.Message); }

        try
        {
            string fallbackPath = Path.Combine(Application.persistentDataPath, "trees.bin");
            if (File.Exists(fallbackPath)) return File.ReadAllBytes(fallbackPath);
        }
        catch (System.Exception e) { Debug.LogWarning("[TFTF] ResolveTrees disk failed: " + e.Message); }
        return null;
    }

    // The Java side keeps what the picker returned until it is fetched here (a message sent to Unity while the picker was open could
    // be lost when Android recreated the activity): name = display name, "" = cancelled.
    void Poll()
    {
#if UNITY_STANDALONE_WIN
        PollWindows();
#endif
#if UNITY_IOS && !UNITY_EDITOR
        PollIos();
#endif
#if UNITY_ANDROID && !UNITY_EDITOR
        try
        {
            using (var player = new AndroidJavaClass("com.unity3d.player.UnityPlayer"))
            using (var activity = player.GetStatic<AndroidJavaObject>("currentActivity"))
                for (int slot = 0; slot < Slots; slot++)
                {
                    if (_copying[slot])
                    {
                        int state = activity.Call<int>("tftfCopyState", slot);
                        if (state == 1) continue;
                        _copying[slot] = false;
                        if (state == 2) Accept(slot, _copyDest[slot]);
                        else { _names[slot] = ""; _message = "Could not copy that file to the phone (is there enough free space?)."; }
                        continue;
                    }
                    string name = activity.Call<string>("tftfTakePicked", slot);
                    if (name == null || name.Length == 0) continue;
                    _names[slot] = name;
                    int fd = activity.Call<int>("tftfOpenPicked", slot);
                    string path = fd >= 0 ? "/proc/self/fd/" + fd : "";
                    if (path.Length > 0 && Validate(path, slot) != "unreadable") { Accept(slot, path); continue; }
                    // some providers (cloud folders, downloads managers) hand out descriptors that cannot be read as a file: copy it instead
                    _copyDest[slot] = Path.Combine(Application.persistentDataPath, "picked" + slot + ".apk");
                    _copying[slot] = true; _message = "Copying " + name + " to the phone...";
                    activity.Call("tftfCopyPicked", slot, _copyDest[slot]);
                }
        }
        catch (System.Exception e) { Debug.LogWarning("[TFTF] pick poll failed: " + e.Message); }
#endif
    }

#if UNITY_STANDALONE_WIN
    // Windows: the standard file dialog, opened through PowerShell (Windows Forms); the result is read back by Poll().
    string[] _pickedWin = { null, null, null };
    bool[] _pickingWin = { false, false, false };

    void PickWindows(int slot)
    {
        if (_pickingWin[slot]) return;
        _pickingWin[slot] = true;
        string title = slot == 0 ? "Select the 3.1.0 APK" : slot == 1 ? "Select the 9.2.0 APK" : "Select the Netflix 3.0.1 package (.xapk)";
        var t = new System.Threading.Thread(() =>
        {
            string result = "";
            try
            {
                string ps = "Add-Type -AssemblyName System.Windows.Forms; $d = New-Object System.Windows.Forms.OpenFileDialog; $d.Title = '" + title + "'; $d.Filter = 'Android packages (*.apk;*.xapk;*.apks;*.apkm)|*.apk;*.xapk;*.apks;*.apkm|All files (*.*)|*.*'; if ($d.ShowDialog() -eq 'OK') { [Console]::Out.Write($d.FileName) }";
                var psi = new System.Diagnostics.ProcessStartInfo("powershell.exe", "-NoProfile -STA -ExecutionPolicy Bypass -Command \"" + ps + "\"")
                { UseShellExecute = false, RedirectStandardOutput = true, CreateNoWindow = true };
                using (var proc = System.Diagnostics.Process.Start(psi)) { result = proc.StandardOutput.ReadToEnd().Trim(); proc.WaitForExit(); }
            }
            catch (System.Exception) { }
            _pickedWin[slot] = result;
        });
        t.IsBackground = true;
        t.Start();
    }

    void PollWindows()
    {
        for (int slot = 0; slot < Slots; slot++)
        {
            string r = _pickedWin[slot];
            if (r == null) continue;
            _pickedWin[slot] = null;
            _pickingWin[slot] = false;
            if (r.Length == 0) continue;
            _names[slot] = Path.GetFileName(r);
            Accept(slot, r);
        }
    }
#endif

    bool[] _copying = { false, false, false };
    string[] _copyDest = { "", "", "" };

    void Accept(int slot, string path)
    {
        string problem = Validate(path, slot);
        if (problem == null)
        {
            _paths[slot] = path;
            if (_trees != null) _message = "";
        }
        else { _names[slot] = ""; _paths[slot] = ""; _message = problem; }
    }

    const long RequiredBytes = 1300L << 20;      // content package 470 MB + converted data + base files + working room

    static long FreeBytes()
    {
#if UNITY_ANDROID && !UNITY_EDITOR
        try
        {
            using (var fs = new AndroidJavaObject("android.os.StatFs", Application.persistentDataPath))
                return fs.Call<long>("getAvailableBytes");
        }
        catch { return -1; }
#elif UNITY_STANDALONE_WIN
        try { return new DriveInfo(Path.GetPathRoot(Application.persistentDataPath)).AvailableFreeSpace; }
        catch { return -1; }
#elif UNITY_IOS && !UNITY_EDITOR
        try { return TftfIosFreeBytes(Application.persistentDataPath); }
        catch { return -1; }
#else
        return -1;
#endif
    }

    // What each game file must contain; also recognises files picked in the wrong slot.
    const string Marker310 = "assets/bin/Data/globalgamemanagers";
    const string Marker92 = "assets/assetpack/characters/moves.assetbundle";

    static string Validate(string path, int slot)
    {
        if (slot == 2) return ValidateNetflix(path);
        try
        {
            using (var zip = new System.IO.Compression.ZipArchive(File.OpenRead(path), System.IO.Compression.ZipArchiveMode.Read))
            {
                bool is310 = zip.GetEntry(Marker310) != null, is92 = zip.GetEntry(Marker92) != null;
                if (slot == 0 && is310) return null;
                if (slot == 1 && is92) return null;
                bool isNetflix = zip.GetEntry(TftfInstaller.NetflixMarkers[1]) != null;
                if (isNetflix) return "That file is part of the Netflix 3.0.1 release. Choose the whole package (.xapk) with the third button.";
                if (slot == 0 && is92) return "That is the 9.2.0 APK. Choose it with the second button, and pick the 3.1.0 APK here.";
                if (slot == 1 && is310) return "That is the 3.1.0 APK. Choose it with the first button, and pick the 9.2.0 APK here.";
                return "That file is not the " + (slot == 0 ? "3.1.0" : "9.2.0") + " game APK.";
            }
        }
        catch (System.Exception ex) { return path.StartsWith("/proc/self/fd/") ? "unreadable" : ("That file could not be read as an APK: " + ex.Message); }
    }

    // The Netflix 3.0.1 release is a split package (.xapk/.apks/.apkm); its base APK holds the pack indexes and its
    // default.apk the bundles, so the whole package is picked and read in place.
    static string ValidateNetflix(string path)
    {
        try
        {
            using (var set = Tftf.Odr.SplitApkSet.Open(path, Path.Combine(Application.temporaryCachePath, "split_check")))
            {
                foreach (var m in TftfInstaller.NetflixMarkers)
                    if (set.Find(m) == null)
                    {
                        if (set.Find(Marker310) != null) return "That is the 3.1.0 APK. Choose it with the first button, and pick the Netflix 3.0.1 package here.";
                        if (set.Find(Marker92) != null) return "That is the 9.2.0 APK. Choose it with the second button, and pick the Netflix 3.0.1 package here.";
                        return "That file is not the Netflix 3.0.1 release with its asset packs (pick the whole .xapk, .apks or .apkm package).";
                    }
                return null;
            }
        }
        catch (System.Exception ex) { return path.StartsWith("/proc/self/fd/") ? "unreadable" : ("That file could not be read as a package: " + ex.Message); }
    }

    void Pick(int slot)
    {
#if UNITY_ANDROID && !UNITY_EDITOR
        using (var player = new AndroidJavaClass("com.unity3d.player.UnityPlayer"))
        using (var activity = player.GetStatic<AndroidJavaObject>("currentActivity"))
            activity.Call("tftfPickFile", slot);
#elif UNITY_STANDALONE_WIN
        PickWindows(slot);
#elif UNITY_IOS && !UNITY_EDITOR
        if (TftfIosPickState(slot) != 1) { TftfIosPickFile(slot, Path.Combine(_root, "picked_" + slot + ".apk")); _message = ""; }
#endif
    }

#if UNITY_IOS && !UNITY_EDITOR
    // iOS: the system document picker (launcher/shell/ios/TftfIos.mm) imports the chosen file and moves it to the given path.
    [System.Runtime.InteropServices.DllImport("__Internal")] static extern void TftfIosPickFile(int slot, string destination);
    [System.Runtime.InteropServices.DllImport("__Internal")] static extern int TftfIosPickState(int slot);     // 0 idle, 1 open/copying, 2 done, 3 failed
    [System.Runtime.InteropServices.DllImport("__Internal")] static extern string TftfIosTakePicked(int slot);   // display name; resets the slot to idle
    [System.Runtime.InteropServices.DllImport("__Internal")] static extern long TftfIosFreeBytes(string path);

    void PollIos()
    {
        for (int slot = 0; slot < Slots; slot++)
        {
            int state = TftfIosPickState(slot);
            if (state < 2) continue;
            string name = TftfIosTakePicked(slot) ?? "";
            if (state == 3) { if (name.Length > 0) _message = "Could not copy " + name + " to the device (is there enough free space?)."; continue; }
            _names[slot] = name;
            Accept(slot, Path.Combine(_root, "picked_" + slot + ".apk"));
        }
    }
#endif

    void Update()
    {
        Poll();
        if (_installing && TftfInstaller.Done) { _installing = false; _finished = true; }
        if (_installing && TftfInstaller.Error != null) { _installing = false; _message = "Installation failed: " + TftfInstaller.Error; }
    }

#if TFTF_VR
    TftfVrPanel _panel;

    void LateUpdate()
    {
        if (_panel == null) _panel = TftfVrPanel.Create("TftfLauncherPanel");
        _panel.Begin();
        if (!_finished) Layout(TftfVr.Width, TftfVr.Height);
        _panel.End();
    }

    void OnDestroy() { if (_panel != null) Destroy(_panel.gameObject); }
#else
    void OnGUI()
    {
        if (_finished) return;
        if (_label == null)
        {
            _label = new GUIStyle(GUI.skin.label) { fontSize = 22, wordWrap = true, alignment = TextAnchor.MiddleCenter };
            _small = new GUIStyle(GUI.skin.label) { fontSize = 16, wordWrap = true, alignment = TextAnchor.MiddleCenter };
            _button = new GUIStyle(GUI.skin.button) { fontSize = 22 };
        }
        float s = Screen.height / 540f;
        GUI.matrix = Matrix4x4.Scale(new Vector3(s, s, 1));
        GUI.color = Color.white;
        Layout(Screen.width, Screen.height);
    }
#endif

    // The first-run screen in a 540-unit-high layout, drawn by IMGUI or, in VR, by the panel (scaled to pixels there).
    float _s;

    void Layout(float screenW, float screenH)
    {
        _s = screenH / 540f;
        float w = screenW / _s, h = screenH / _s;
        UiTexture(new Rect(0, 0, w, h), Texture2D.blackTexture);
        float x = w * 0.5f - 280;
        float tx = x;
        if (_logo != null) { UiTexture(new Rect(x, 12, 84, 84), _logo); tx = x + 96; }
        UiLabel(new Rect(tx, 16, 560 - (tx - x), 40), "Transformers: Forged to Fight - revival launcher", false);
        UiLabel(new Rect(tx, 58, 560 - (tx - x), 56), "Pick your own copies of the 3.1.0 and 9.2.0 game APKs and the Netflix 3.0.1 release. Nothing leaves your " + DeviceName + ".", true);
        UiLabel(new Rect(x, h - 30, 560, 24), "Launcher " + LauncherVersion + "  (game build 3.1.0-822754)", true);
        if (_installing)
        {
            UiLabel(new Rect(x, 170, 560, 40), TftfInstaller.Status, false);
            UiBar(new Rect(x, 230, 560, 24), TftfInstaller.Progress);
            return;
        }
        if (UiButton(new Rect(x, 124, 560, 52), _names[0].Length == 0 ? "Select the 3.1.0 APK" : "3.1.0: " + _names[0], true)) Pick(0);
        if (UiButton(new Rect(x, 184, 560, 52), _names[1].Length == 0 ? "Select the 9.2.0 APK" : "9.2.0: " + _names[1], true)) Pick(1);
        if (UiButton(new Rect(x, 244, 560, 52), _names[2].Length == 0 ? "Select the Netflix 3.0.1 package (.xapk)" : "Netflix 3.0.1: " + _names[2], true)) Pick(2);
        bool ready = _paths[0].Length > 0 && _paths[1].Length > 0 && _paths[2].Length > 0 && _trees != null;
        if (UiButton(new Rect(x, 312, 560, 60), "Install and play", ready))
        {
            long free = FreeBytes();
            if (free >= 0 && free < RequiredBytes)
            {
                _message = "Not enough free space: about " + (RequiredBytes >> 20) + " MB are needed, " + (free >> 20) + " MB are free.";
                return;
            }
            _installing = true; _message = "";
            TftfInstaller.Start(_root, _paths[0], _paths[1], _paths[2], _trees, Path.Combine(Application.persistentDataPath, "asset_cache/odr"));
            return;
        }
        if (_message.Length > 0) UiLabel(new Rect(x, 384, 560, 80), _message, true);
    }

#if TFTF_VR
    Rect Px(Rect r) { return new Rect(r.x * _s, r.y * _s, r.width * _s, r.height * _s); }

    void UiTexture(Rect r, Texture tex) { _panel.Image(Px(r), tex, Color.white); }

    void UiLabel(Rect r, string text, bool small) { _panel.Label(Px(r), text, Mathf.RoundToInt((small ? 16 : 22) * _s), Color.white); }

    bool UiButton(Rect r, string text, bool enabled) { return _panel.Button(Px(r), text, Mathf.RoundToInt(22 * _s), enabled); }

    void UiBar(Rect r, float progress)
    {
        _panel.Image(Px(r), null, new Color(0.25f, 0.27f, 0.32f));
        _panel.Image(Px(new Rect(r.x + 2, r.y + 2, (r.width - 4) * progress, r.height - 4)), null, Color.white);
    }
#else
    void UiTexture(Rect r, Texture tex) { GUI.DrawTexture(r, tex); }

    void UiLabel(Rect r, string text, bool small) { GUI.Label(r, text, small ? _small : _label); }

    bool UiButton(Rect r, string text, bool enabled)
    {
        GUI.enabled = enabled;
        bool clicked = GUI.Button(r, text, _button);
        GUI.enabled = true;
        return clicked;
    }

    void UiBar(Rect r, float progress)
    {
        GUI.Box(r, "");
        GUI.DrawTexture(new Rect(r.x + 2, r.y + 2, (r.width - 4) * progress, r.height - 4), Texture2D.whiteTexture);
    }
#endif
}
