// Newly authored. The in-game way to load or remove the optional daily missions add-on (Tftf/TftfDailyAddon.cs): the
// Settings screen's SUPPORT button, which has no site to open offline, becomes DAILY MISSIONS (compat310.py P_DAILY) and
// opens the game's own confirmation popups. The file comes from the system file picker (Activity.java slot 3). A loaded or
// removed add-on takes effect after a restart, because the server reads it at start-up. Compiled into Assembly-CSharp.
using System.IO;
using UnityEngine;

public class TftfDailyAddonUi : MonoBehaviour
{
#if !UNITY_ANDROID || UNITY_EDITOR
    public static void Attach(GameObject button) { }

    public static bool Open() { return false; }
#else
    const string Title = "DAILY MISSIONS";
    const int PickSlot = 3;

    static TftfDailyAddonUi _instance;
    bool _picking, _copying, _installing;
    string _copyPath;

    public static void Attach(GameObject button)
    {
        if (button == null) return;
        foreach (var label in button.GetComponentsInChildren<UILabel>(true))
            if (label.name == "Label") Relabel(label, Title);
        // The line beside the button (SupportContainer/LabelGetTechnical) described the support site.
        var container = button.transform;
        while (container != null && container.name != "SupportContainer") container = container.parent;
        if (container == null) return;
        foreach (var label in container.GetComponentsInChildren<UILabel>(true))
            if (label.name == "LabelGetTechnical")
                Relabel(label, TftfDailyAddon.Installed ? "Daily missions add-on loaded: new maps every day."
                                                        : "Optional add-on: new daily mission maps every day.");
    }

    // Localization components would put the original text back.
    static void Relabel(UILabel label, string text)
    {
        foreach (var c in label.GetComponents<MonoBehaviour>())
            if (c != null && c.GetType().Name.Contains("Locali")) Destroy(c);
        label.text = text;
    }

    /// <summary>Opens the add-on popup; false on platforms without the add-on (the button keeps its own action).</summary>
    public static bool Open()
    {
        if (!TftfDailyAddon.Supported) return false;
        Runner();
        if (TftfDailyAddon.Current == TftfDailyAddon.State.Working || _instance._copying)
        {
            Popup("Loading the add-on: " + Mathf.RoundToInt(TftfDailyAddon.Progress * 100) + "%.\n\nThe game restarts by itself when it is ready.", "OK", null);
        }
        else if (TftfDailyAddon.Installed)
        {
            Popup("The add-on is loaded. Daily Patrol and Daily Expedition get new maps every day, generated on this phone.\n\n" +
                  "Removing it frees about 600 MB and turns daily missions off. The game restarts.", "REMOVE", "KEEP", i =>
            {
                if (i != 0) return;
                TftfDailyAddon.Remove();
                TftfDailyAddon.Restart();
            });
        }
        else
        {
            Popup("Daily Patrol and Daily Expedition need the optional add-on file " + TftfDailyAddon.FileName +
                  " (about 600 MB).\n\nChoose it on this phone to load it.", "CHOOSE FILE", "CANCEL", i =>
            {
                if (i == 0) _instance.Pick();
            });
        }
        return true;
    }

    static void Runner()
    {
        if (_instance != null) return;
        var go = new GameObject("TftfDailyAddonUi");
        DontDestroyOnLoad(go);
        _instance = go.AddComponent<TftfDailyAddonUi>();
    }

    static void Popup(string body, string button, string second, System.Action<int> callback = null)
    {
        var labels = second == null ? new[] { button } : new[] { button, second };
        ConfirmationPopup.Show(Title, body, false, labels, i => { if (callback != null) callback(i); });
    }

    static AndroidJavaObject Activity()
    {
        using (var player = new AndroidJavaClass("com.unity3d.player.UnityPlayer"))
            return player.GetStatic<AndroidJavaObject>("currentActivity");
    }

    void Pick()
    {
        try
        {
            using (var activity = Activity()) activity.Call("tftfPickFile", PickSlot);
            _picking = true;
        }
        catch (System.Exception e) { Debug.LogWarning("[TFTF] add-on picker: " + e.Message); }
    }

    void Update()
    {
        if (_picking) PollPick();
        if (_copying) PollCopy();
        if (!_installing) return;
        var state = TftfDailyAddon.Current;
        if (state == TftfDailyAddon.State.Done)
        {
            _installing = false;
            TftfDailyAddon.Restart();
        }
        else if (state == TftfDailyAddon.State.Failed)
        {
            _installing = false;
            Popup("The add-on could not be loaded: " + TftfDailyAddon.Error, "OK", null);
        }
    }

    void PollPick()
    {
        string name, path = "";
        try
        {
            using (var activity = Activity())
            {
                name = activity.Call<string>("tftfTakePicked", PickSlot);
                if (name == null) return;
                _picking = false;
                if (name.Length == 0) return;    // cancelled
                int fd = activity.Call<int>("tftfOpenPicked", PickSlot);
                if (fd >= 0) path = "/proc/self/fd/" + fd;
                string problem = path.Length > 0 ? TftfDailyAddon.Validate(path) : "unreadable";
                if (problem == null) { Begin(path, null, false); return; }
                if (problem != "unreadable") { Popup(problem, "OK", null); return; }
                // Some providers (cloud folders, download managers) hand out descriptors that cannot be read in place.
                if (Short(true)) return;
                _copyPath = Path.Combine(Application.persistentDataPath, "daily-addon.zip");
                activity.Call("tftfCopyPicked", PickSlot, _copyPath);
                _copying = true;
                Popup("Copying " + name + " to the phone. The game restarts by itself when the add-on is ready.", "OK", null);
            }
        }
        catch (System.Exception e) { _picking = false; Debug.LogWarning("[TFTF] add-on pick: " + e.Message); }
    }

    void PollCopy()
    {
        int state;
        using (var activity = Activity()) state = activity.Call<int>("tftfCopyState", PickSlot);
        if (state == 1) return;
        _copying = false;
        string problem = state == 2 ? TftfDailyAddon.Validate(_copyPath) : "Could not copy the file to the phone (is there enough free space?).";
        if (problem == null) Begin(_copyPath, _copyPath, true);
        else
        {
            try { File.Delete(_copyPath); } catch { }
            Popup(problem, "OK", null);
        }
    }

    bool Short(bool alsoCopy)
    {
        long missing = TftfDailyAddon.MissingBytes(alsoCopy);
        if (missing == 0) return false;
        Popup("Not enough free space: free about " + ((missing >> 20) + 1) + " MB more and try again.", "OK", null);
        return true;
    }

    void Begin(string path, string deleteAfter, bool copied)
    {
        if (!copied && Short(false)) return;
        TftfDailyAddon.Install(path, deleteAfter);
        _installing = true;
        if (!copied) Popup("Loading the add-on. This takes about a minute; the game restarts by itself when it is ready.", "OK", null);
    }
#endif
}
