using System.IO;
using UnityEngine;

public sealed class TftfSocialGlue : MonoBehaviour
{
    static TftfSocialGlue instance;
    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
    static void Init()
    {
        if (instance != null) return;
        TftfSocialNet.Start(Path.Combine(Application.persistentDataPath, "tftf"));
        var go = new GameObject("TftfSocialGlue");
        Object.DontDestroyOnLoad(go);
        instance = go.AddComponent<TftfSocialGlue>();
    }
    void OnApplicationQuit() { TftfSocialNet.Stop(); }
}
