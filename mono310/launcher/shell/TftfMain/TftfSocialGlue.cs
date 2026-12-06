using System;
using System.Collections.Generic;
using System.IO;
using EB.Sparx;
using UnityEngine;

public sealed class TftfSocialGlue : MonoBehaviour
{
    static TftfSocialGlue instance;
    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
    static void Init()
    {
        if (instance != null) return;
        TftfSocialNet.Start(Path.Combine(Application.persistentDataPath, "tftf"));
        TftfChatMesh.RoomMembers = RoomMembers;
        TftfChatMesh.Rooms = Rooms;
        var go = new GameObject("TftfSocialGlue");
        UnityEngine.Object.DontDestroyOnLoad(go);
        instance = go.AddComponent<TftfSocialGlue>();
    }
    static string MeshAid() { string aid=TftfAllianceMesh.CurrentAid; return aid=="offline" || aid=="none" || aid=="2000000000001" ? "" : aid; }
    static IEnumerable<string> Rooms() { string a=MeshAid(); return string.IsNullOrEmpty(a) ? new string[0] : new [] { a,a+"a",a+"_bg0",a+"_bg1",a+"_bg2",a+"o" }; }
    static string[] RoomMembers(string room) { string a=MeshAid(); if(string.IsNullOrEmpty(a))return new string[0]; if(room==a+"o")return TftfAllianceMesh.Officers(a); if(room==a || room==a+"a" || room==a+"_bg0" || room==a+"_bg1" || room==a+"_bg2")return TftfAllianceMesh.Members(a); return new string[0]; }
    float nextCheck;
    int changed;
    void Update()
    {
        try {
            if (Time.unscaledTime < nextCheck) return;
            nextCheck = Time.unscaledTime + 2f;
            if (TftfRaidNet.Uid.Length == 0) return;
            string root=Path.Combine(Application.persistentDataPath, "tftf");
            TftfChatMesh.Start(root); TftfAllianceMesh.Start(root); TftfAveMesh.Start(root);
            TftfAllianceMesh.DisplayName = SocialUtils.GetLocalUserName() ?? "";
            TftfAveMesh.DisplayName = TftfAllianceMesh.DisplayName;
            if(changed!=TftfAllianceMesh.Changed && Hub.Instance!=null && Hub.Instance.AlliancesManager!=null) {
                changed=TftfAllianceMesh.Changed;
                Hub.Instance.AlliancesManager.Refresh((err,db) => {});
            }
        } catch(Exception e) { Debug.Log("[ALLIANCEMESH] " + e.Message); }
    }
    void OnApplicationPause(bool paused) { TftfChatMesh.Paused = paused; TftfAllianceMesh.Paused=paused; TftfAveMesh.Paused=paused; }
    void OnApplicationQuit() { TftfAveMesh.Stop(); TftfAllianceMesh.Stop(); TftfChatMesh.Stop(); TftfSocialNet.Stop(); }
}
