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
    float nextCheck;
    void Update()
    {
        if (Time.unscaledTime < nextCheck) return;
        nextCheck = Time.unscaledTime + 2f;
        if (TftfRaidNet.Uid.Length > 0) TftfChatMesh.Start(Path.Combine(Application.persistentDataPath, "tftf"));
    }
    void OnApplicationPause(bool paused) { TftfChatMesh.Paused = paused; }
    void OnApplicationQuit() { TftfChatMesh.Stop(); TftfSocialNet.Stop(); }
}
