// Newly authored. The player's frame-rate choice (30, 60 or 120 FPS), kept in PlayerPrefs. Every place the game sets
// Application.targetFrameRate reads Target instead of a fixed number (compat310.py P_FPS1); the fight's pause menu changes
// it (TftfMain/TftfFrameRateUi). The offline fight simulation keeps its own fixed 60 Hz step whatever the choice.
using UnityEngine;

public static class TftfFrameRate
{
    public static readonly int[] Choices = { 30, 60, 120 };
    const string Key = "tftf_fps";
    const int Default = 120;
    static int _target;

    public static int Target
    {
        get
        {
            if (_target == 0)
            {
                int v = Default;
                try { v = PlayerPrefs.GetInt(Key, Default); } catch { }
                _target = System.Array.IndexOf(Choices, v) >= 0 ? v : Default;
            }
            return _target;
        }
    }

    /// <summary>The choice after the current one, wrapping round.</summary>
    public static int Next()
    {
        int i = System.Array.IndexOf(Choices, Target);
        return Choices[(i + 1) % Choices.Length];
    }

    public static void Set(int fps)
    {
        if (System.Array.IndexOf(Choices, fps) < 0) return;
        _target = fps;
        try { PlayerPrefs.SetInt(Key, fps); PlayerPrefs.Save(); } catch { }
        QualitySettings.vSyncCount = 0;
        Application.targetFrameRate = fps;
        Debug.Log("[TFTF] frame rate " + fps + " FPS");
    }
}
