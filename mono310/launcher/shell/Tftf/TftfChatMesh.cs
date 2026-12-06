using System;
using System.Collections.Generic;
using System.IO;
using System.Threading;
using Tftf.Odr;

public static class TftfChatMesh
{
    const long Week = 604800;
    static readonly object Gate = new object();
    static readonly Dictionary<string, List<Record>> Store = new Dictionary<string, List<Record>>();
    static readonly Dictionary<string, string> Nodes = new Dictionary<string, string>();
    static readonly Dictionary<string, List<long>> Rates = new Dictionary<string, List<long>>(), Requests = new Dictionary<string, List<long>>();
    static readonly Queue<string> Pending = new Queue<string>();
    static HashSet<string> links = new HashSet<string>();
    static TftfRaidNet.Identity identity;
    static Thread worker;
    static bool running;
    static string path;
    static long digestAt, sendAt;
    public static volatile bool Paused;
    public static volatile string LastError = "";
    public static Func<string, string[]> RoomMembers;
    public static Func<IEnumerable<string>> Rooms;
    public static string Uid { get { lock (Gate) return identity == null ? "" : identity.Uid; } }
    static void Error(Exception e) { LastError = e.Message; UnityEngine.Debug.Log("[CHATMESH] " + e.Message); }
    static string S(JObj o, string key) { return o == null || o[key] == null ? "" : Convert.ToString(o[key]); }
    static long N(object value) { try { return Convert.ToInt64(value); } catch { return 0; } }
    static bool Token(string s, int max) {
        if (string.IsNullOrEmpty(s) || s.Length > max) return false;
        foreach (char c in s) if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '_' || c == '-' || c == '.')) return false;
        return true;
    }
    static bool Private(string room) {
        string[] p = room.Split('_'); if (p.Length != 2 || p[0].Length == 0 || p[1].Length == 0) return false;
        foreach (string part in p) foreach (char c in part) if (c < '0' || c > '9') return false;
        return true;
    }
    static string[] Members(string room) {
        if (!Token(room, 64) || Private(room) || RoomMembers == null) return new string[0];
        return RoomMembers(room) ?? new string[0];
    }
    static bool Contains(string[] members, string uid) { return Array.IndexOf(members, uid) >= 0; }
    public static bool Shared(string room) { return room == "global" || Members(room).Length > 0; }

    public sealed class Record
    {
        public string Id, Room, Uid, Name, Text, Wire;
        public long Ts;
        public JObj Attributes;
        public JObj Item() {
            var attrs = JsonLite.Parse(JsonLite.Write(Attributes, false)) as JObj;
            attrs["uid"] = Uid; attrs["name"] = Name;
            var item = new JObj(); item["id"] = Id + "-" + Uid; item["uid"] = Uid; item["name"] = Name; item["text"] = Text;
            item["attributes"] = attrs; item["ts"] = Ts; item["channel"] = Room; item["lang"] = "en"; item["locale"] = "en"; return item;
        }
        public static Record Parse(string wire, long now) {
            try {
                if (wire == null || wire.Length > 1050) return null;
                string[] f = wire.Split(' '); long ts;
                if (f.Length != 10 || f[0] != "1" || !Token(f[1], 64) || !Token(f[2], 64) || f[7].Length > 400 || !long.TryParse(f[4], out ts) || ts < now - Week || ts > now + 300) return null;
                string name = Uri.UnescapeDataString(f[5]), text = Uri.UnescapeDataString(f[6]);
                var attrs = JsonLite.Parse(Uri.UnescapeDataString(f[7])) as JObj;
                if (name.Length == 0 || name.Length > 40 || text.Length == 0 || text.Length > 500 || attrs == null || !TftfRaidNet.Verify(f[3], f[8], wire.Substring(0, wire.LastIndexOf(' ')), f[9])) return null;
                return new Record { Id = f[1], Room = f[2], Uid = f[3], Ts = ts, Name = name, Text = text, Attributes = attrs, Wire = wire };
            } catch { return null; }
        }
        public static Record Create(TftfRaidNet.Identity key, string room, JObj item) {
            try {
                string id = S(item,"id"), name = S(item,"name"), text = S(item,"text"); long ts = N(item["ts"]);
                if (!Token(id,64) || !Token(room,64) || name.Length == 0 || text.Length == 0) return null;
                if (name.Length > 40) { name = name.Substring(0,40); if (char.IsHighSurrogate(name[name.Length-1])) name = name.Substring(0,name.Length-1); }
                if (text.Length > 500) { text = text.Substring(0,500); if (char.IsHighSurrogate(text[text.Length-1])) text = text.Substring(0,text.Length-1); }
                var attrs = JsonLite.Parse(JsonLite.Write(item["attributes"] as JObj ?? new JObj(), false)) as JObj; attrs["uid"] = key.Uid;
                string encoded = Uri.EscapeDataString(JsonLite.Write(attrs,false)); if (encoded.Length > 400) encoded = "%7B%7D";
                while (text.Length > 0) {
                    string body = "1 " + id + " " + room + " " + key.Uid + " " + ts + " " + Uri.EscapeDataString(name) + " " + Uri.EscapeDataString(text) + " " + encoded + " " + key.Public;
                    string wire = body + " " + key.Sign(body);
                    if (wire.Length <= 1050) return Parse(wire, TftfRaidNet.Now());
                    if (encoded != "%7B%7D") { encoded = "%7B%7D"; continue; }
                    int length = text.Length - 1; if (length > 0 && char.IsHighSurrogate(text[length-1]) && char.IsLowSurrogate(text[length])) length--; text = text.Substring(0,length);
                }
            } catch { } return null;
        }
    }
    static bool Add(Record record) {
        List<Record> list; if (!Store.TryGetValue(record.Room, out list)) Store[record.Room] = list = new List<Record>();
        list.RemoveAll(x => x.Ts < TftfRaidNet.Now() - Week);
        if (list.Exists(x => x.Id == record.Id && x.Uid == record.Uid)) return false;
        list.Add(record); list.Sort((a,b) => { int c = a.Ts.CompareTo(b.Ts); return c != 0 ? c : string.CompareOrdinal(a.Id + a.Uid,b.Id + b.Uid); });
        while (list.Count > 100) list.RemoveAt(0); return true;
    }
    static void Save() {
        var lines = new List<string>(); long now = TftfRaidNet.Now();
        foreach (var list in Store.Values) { list.RemoveAll(x => x.Ts < now - Week); foreach (var r in list) lines.Add(r.Wire); }
        TftfRaidNet.Atomic(path, string.Join("\n", lines.ToArray()));
    }
    public static void Start(string root) {
        lock (Gate) {
            if (running) return;
            try {
                Directory.CreateDirectory(root); path = Path.Combine(root,"tftf_chat_mesh.txt"); identity = new TftfRaidNet.Identity(Path.Combine(root,"tftf_raid_key.txt"));
                Store.Clear(); Nodes.Clear(); Rates.Clear(); Requests.Clear(); Pending.Clear(); links.Clear(); digestAt = sendAt = 0;
                if (File.Exists(path)) foreach (string line in File.ReadAllLines(path)) { var record = Record.Parse(line,TftfRaidNet.Now()); if (record != null) Add(record); }
                running = true; TftfSocialNet.LocalSent += Local; worker = new Thread(Work) { IsBackground = true, Name = "TftfChatMesh" }; worker.Start();
                UnityEngine.Debug.Log("[CHATMESH] started uid=" + identity.Uid);
            } catch (Exception e) { if (identity != null) identity.Dispose(); identity = null; Error(e); }
        }
    }
    public static void Stop() {
        Thread t; lock (Gate) { if (!running) return; running = false; TftfSocialNet.LocalSent -= Local; t = worker; }
        if (t != null && t != Thread.CurrentThread) t.Join(5000);
        lock (Gate) { if (identity != null) identity.Dispose(); identity = null; }
    }
    static void Local(string room, JObj item) {
        try { lock (Gate) {
            if (!running || !Shared(room)) return;
            var record = Record.Create(identity,room,item); if (record == null || !Add(record)) return; Save();
            if (!TftfMesh.Running) return;
            if (room == "global") { if (Pending.Count < 20) Pending.Enqueue(record.Wire); }
            else {
                bool fallback = false; foreach (string member in Members(room)) { if (member == Uid) continue; string node; if (Nodes.TryGetValue(member,out node)) TftfMesh.SendService(node,"CM " + record.Wire,8); else fallback = true; }
                if (fallback) TftfMesh.SendService("*","CM " + record.Wire,4);
            }
        } } catch (Exception e) { Error(e); }
    }
    static bool Allow(Dictionary<string,List<long>> windows, string key, long now, int limit) {
        List<long> times; if (!windows.TryGetValue(key,out times)) windows[key] = times = new List<long>();
        times.RemoveAll(x => x <= now - 60); if (times.Count >= limit) return false; times.Add(now); return true;
    }
    static void Digest(string link) {
        var entries = new List<string>(); entries.Add("global:" + Latest("global"));
        var rooms = new HashSet<string>(Store.Keys);
        if (Rooms != null) { var extra = Rooms(); if (extra != null) foreach (string room in extra) if (room != null) rooms.Add(room); }
        foreach (string room in rooms) if (room != "global" && Shared(room) && Contains(Members(room),Uid)) { string entry = room + ":" + Latest(room); if (string.Join(",",entries.ToArray()).Length + entry.Length + Uid.Length + 5 > 1100) break; entries.Add(entry); }
        TftfMesh.ToNeighbour(link,"CH " + Uid + " " + string.Join(",",entries.ToArray()));
    }
    static long Latest(string room) { List<Record> list; long ts = 0; if (Store.TryGetValue(room,out list)) foreach (var r in list) ts = Math.Max(ts,r.Ts); return ts; }
    static void Handle(TftfMesh.ServicePacket packet, long now) {
        int i = packet.Body.IndexOf(' '); if (i < 0) return; string cmd = packet.Body.Substring(0,i), rest = packet.Body.Substring(i+1);
        if (cmd == "CH" && packet.Neighbour) {
            int split = rest.IndexOf(' '); if (split < 1) return; string uid = rest.Substring(0,split); long n; if (!long.TryParse(uid,out n) || n < 0) return;
            Nodes[uid] = packet.Source; if (!Allow(Requests,packet.Source,now,4)) return;
            int sent = 0; foreach (string entry in rest.Substring(split+1).Split(',')) {
                string[] f = entry.Split(':'); long ts; if (f.Length != 2 || !Token(f[0],64) || !long.TryParse(f[1],out ts)) continue;
                if (f[0] != "global" && (!Contains(Members(f[0]),uid) || !Contains(Members(f[0]),Uid))) continue;
                List<Record> list; if (!Store.TryGetValue(f[0],out list)) continue; int count = 0;
                foreach (var r in list) if (r.Ts > ts && r.Ts >= now - Week && count < 20 && sent < 40) { TftfMesh.ToNeighbour(packet.Source,"CR " + r.Wire); count++; sent++; }
            } return;
        }
        if (cmd != "CG" && cmd != "CM" && !(cmd == "CR" && packet.Neighbour)) return;
        var record = Record.Parse(rest,now); if (record == null || record.Uid == Uid || Private(record.Room)) return;
        if (cmd == "CG" && record.Room != "global") return;
        if (cmd == "CM" && record.Room == "global") return;
        if (record.Room != "global") { var members = Members(record.Room); if (!Contains(members,record.Uid) || !Contains(members,Uid)) return; }
        Nodes[record.Uid] = packet.Source;
        if (!Allow(Rates,record.Uid,now,30) || !Add(record)) return;
        Save(); TftfSocialNet.Deliver(record.Room,record.Item()); UnityEngine.Debug.Log("[CHATMESH] accepted room=" + record.Room + " uid=" + record.Uid);
    }
    static void Work() {
        while (true) {
            try { lock (Gate) {
                if (!running) break;
                if (!Paused && TftfMesh.Running) {
                    long now = TftfRaidNet.Now(); foreach (var p in TftfMesh.DrainServices("C")) Handle(p,now);
                    var current = new HashSet<string>(TftfMesh.LinkIds()); foreach (string link in current) if (!links.Contains(link) || now - digestAt >= 120) Digest(link);
                    if (now - digestAt >= 120) digestAt = now; links = current;
                    if (Pending.Count > 0 && now - sendAt >= 2) { TftfMesh.SendService("*","CG " + Pending.Dequeue(),6); sendAt = now; }
                } else if (!TftfMesh.Running) links.Clear();
            } } catch (Exception e) { Error(e); }
            Thread.Sleep(500);
        }
    }
}
