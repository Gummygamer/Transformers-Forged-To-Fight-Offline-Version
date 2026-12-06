using System;
using System.Collections.Generic;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Text;
using System.Threading;
using Tftf.Odr;

public static class TftfSocialNet
{
    public static int Port = 8091;
    public static volatile string LastError = "";
    public static event Action<string, JObj> LocalSent;
    static readonly object Gate = new object();
    static readonly Dictionary<string, List<JObj>> Rooms = new Dictionary<string, List<JObj>>();
    static readonly List<Client> Clients = new List<Client>();
    static TcpListener listener;
    static string storePath;
    static long counter;
    public static bool Running { get { lock (Gate) return listener != null; } }
    static long Now() { return (long)(DateTime.UtcNow - new DateTime(1970, 1, 1)).TotalSeconds; }
    static string S(JObj o, string k) { return o == null || o[k] == null ? "" : Convert.ToString(o[k]); }
    static long N(object v) { try { return Convert.ToInt64(v); } catch { return 0; } }
    static JObj Obj(params object[] v) { var o = new JObj(); for (int i = 0; i < v.Length; i += 2) o[(string)v[i]] = v[i + 1]; return o; }
    static List<object> Arr(params object[] v) { return new List<object>(v); }
    static void Error(Exception e) { LastError = e.Message; UnityEngine.Debug.Log("[CHATNET] " + e.Message); }
    public static void Start(string root)
    {
        lock (Gate) {
            if (listener != null) return;
            try {
                Directory.CreateDirectory(root); storePath = Path.Combine(root, "tftf_chat_store.txt"); Rooms.Clear();
                if (File.Exists(storePath)) foreach (string line in File.ReadAllLines(storePath)) try { var item = JsonLite.Parse(line) as JObj; if (item != null) Add(S(item, "channel"), item); } catch { }
                var l = new TcpListener(IPAddress.Loopback, Port); l.Start(); listener = l;
                new Thread(() => Accept(l)) { IsBackground = true }.Start();
                UnityEngine.Debug.Log("[CHATNET] listening on loopback:" + Port);
            } catch (Exception e) { listener = null; Error(e); }
        }
    }
    public static void Stop()
    {
        lock (Gate) {
            if (listener == null) return;
            var l = listener; listener = null; l.Stop();
            foreach (var c in Clients.ToArray()) c.Close(); Clients.Clear();
        }
    }
    static void Accept(TcpListener l)
    {
        try { while (true) { var tcp = l.AcceptTcpClient(); var c = new Client(tcp); lock (Gate) { if (listener != l) { tcp.Close(); break; } Clients.Add(c); } new Thread(c.Run) { IsBackground = true }.Start(); } }
        catch (Exception e) { lock (Gate) { if (listener == l) Error(e); } }
    }
    static bool Add(string room, JObj item)
    {
        string id = S(item, "id"); long ts = N(item["ts"]);
        if (room.Length == 0 || id.Length == 0 || S(item, "uid").Length == 0 || S(item, "name").Length == 0 || S(item, "text").Length == 0 || !(item["attributes"] is JObj) || ts < Now() - 604800 || ts > Now() + 300 || S(item, "channel") != room) return false;
        item["filtered"] = S(item, "text");
        List<JObj> list; if (!Rooms.TryGetValue(room, out list)) Rooms[room] = list = new List<JObj>();
        list.RemoveAll(x => N(x["ts"]) < Now() - 604800);
        if (list.Exists(x => S(x, "id") == id)) return false;
        list.Add(item); list.Sort((a,b) => string.CompareOrdinal(S(a,"id"), S(b,"id")));
        while (list.Count > 100) list.RemoveAt(0);
        return true;
    }
    static void Save()
    {
        var lines = new List<string>(); foreach (var list in Rooms.Values) { list.RemoveAll(x => N(x["ts"]) < Now() - 604800); foreach (var item in list) lines.Add(JsonLite.Write(item, false)); }
        string temp = storePath + ".tmp"; File.WriteAllText(temp, string.Join("\n", lines.ToArray()), new UTF8Encoding(false));
        if (File.Exists(storePath)) File.Replace(temp, storePath, null); else File.Move(temp, storePath);
    }
    static void Push(string room, JObj item)
    {
        Client[] clients; lock (Gate) clients = Clients.ToArray();
        foreach (var c in clients) if (c.Joined(room)) try { c.Send(Arr(0, Interlocked.Increment(ref counter), room, Arr(item))); } catch { c.Close(); }
    }
    public static bool Deliver(string room, JObj item)
    {
        if (item == null) return false;
        try { lock (Gate) { if (listener == null || !Add(room, item)) return false; Save(); } Push(room, item); return true; }
        catch (Exception e) { Error(e); return false; }
    }
    static List<object> History(string room, JObj options)
    {
        var result = new List<object>(); lock (Gate) {
            List<JObj> list; if (!Rooms.TryGetValue(room, out list)) return result;
            list.RemoveAll(x => N(x["ts"]) < Now() - 604800);
            string last = S(options, "last"); int limit = (int)N(options == null ? null : options["limit"]); if (limit <= 0 || limit > 100) limit = 100;
            for (int i = list.Count - 1; i >= 0 && result.Count < limit; i--) if (last == "" || string.CompareOrdinal(S(list[i], "id"), last) < 0) result.Add(list[i]);
        } return result;
    }
    sealed class Client
    {
        readonly TcpClient tcp; readonly NetworkStream stream; readonly object writeGate = new object(); readonly HashSet<string> joined = new HashSet<string>();
        public Client(TcpClient t) { tcp = t; stream = t.GetStream(); }
        public bool Joined(string room) { lock (joined) return joined.Contains(room); }
        public void Close() { try { tcp.Close(); } catch { } }
        static byte[] Read(Stream s, int n) { var b = new byte[n]; int p = 0; while (p < n) { int k = s.Read(b, p, n-p); if (k <= 0) throw new EndOfStreamException(); p += k; } return b; }
        void Handshake()
        {
            var bytes = new List<byte>(); while (bytes.Count < 16384) { int b = stream.ReadByte(); if (b < 0) throw new EndOfStreamException(); bytes.Add((byte)b); int n = bytes.Count; if (n >= 4 && bytes[n-4] == 13 && bytes[n-3] == 10 && bytes[n-2] == 13 && bytes[n-1] == 10) break; }
            string request = Encoding.ASCII.GetString(bytes.ToArray()); string key = null, protocol = "";
            foreach (string line in request.Split(new string[] { "\r\n" }, StringSplitOptions.None)) { int i = line.IndexOf(':'); if (i < 0) continue; string name = line.Substring(0,i).Trim(); string value = line.Substring(i+1).Trim(); if (name.Equals("Sec-WebSocket-Key", StringComparison.OrdinalIgnoreCase)) key = value; if (name.Equals("Sec-WebSocket-Protocol", StringComparison.OrdinalIgnoreCase)) protocol = value; }
            if (key == null || !request.StartsWith("GET ")) throw new IOException("Invalid handshake");
            string accept; using (var sha = SHA1.Create()) accept = Convert.ToBase64String(sha.ComputeHash(Encoding.ASCII.GetBytes(key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11")));
            string response = "HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: " + accept + "\r\n";
            foreach (string p in protocol.Split(',')) if (p.Trim() == "io.sparx.chat") { response += "Sec-WebSocket-Protocol: io.sparx.chat\r\n"; break; }
            byte[] output = Encoding.ASCII.GetBytes(response + "\r\n"); stream.Write(output,0,output.Length);
        }
        void Frame(int opcode, byte[] data)
        {
            lock (writeGate) { var h = new List<byte>(); h.Add((byte)(128 | opcode)); if (data.Length < 126) h.Add((byte)data.Length); else if (data.Length <= 65535) { h.Add(126); h.Add((byte)(data.Length >> 8)); h.Add((byte)data.Length); } else { h.Add(127); ulong length = (ulong)data.Length; for (int i = 7; i >= 0; i--) h.Add((byte)(length >> (8 * i))); } stream.Write(h.ToArray(),0,h.Count); stream.Write(data,0,data.Length); }
        }
        public void Send(object value) { Frame(1, Encoding.UTF8.GetBytes(JsonLite.Write(value,false))); }
        void Reply(object id, object err, object value) { Send(Arr(1,id,err,value)); }
        void Rpc(string json)
        {
            var call = JsonLite.Parse(json) as List<object>; if (call == null || call.Count != 4) throw new IOException("Invalid RPC");
            long type = N(call[0]); if (type == 1) return; if (type != 0 && type != 2) throw new IOException("Invalid RPC type");
            object id = call[1]; string method = call[2] as string; var args = call[3] as List<object>; if (method == null || args == null) throw new IOException("Invalid RPC arguments");
            bool reply = type == 0; string room = args.Count > 0 ? args[0] as string : null;
            if ((method == "join" || method == "history") && !string.IsNullOrEmpty(room)) {
                if (method == "join") lock (joined) joined.Add(room);
                if (reply) Reply(id,null,History(room,args.Count > 1 ? args[1] as JObj : null)); return;
            }
            if (method == "send" && !string.IsNullOrEmpty(room) && args.Count >= 3) {
                string text = (args[1] as string ?? "").Trim(); var attrs = args[2] as JObj;
                if (text.Length == 0 || text.Length > 500 || attrs == null || !Joined(room)) { if (reply) Reply(id,"invalid",null); return; }
                long ms = (long)(DateTime.UtcNow - new DateTime(1970,1,1)).TotalMilliseconds;
                var item = Obj("id", ms.ToString("D13") + "-" + Interlocked.Increment(ref counter).ToString("D12"), "uid", S(attrs,"uid"), "text",text,"attributes",attrs,"name",S(attrs,"name"),"ts",Now(),"channel",room,"lang","en","locale","en");
                lock (Gate) { if (!Add(room,item)) throw new IOException("Could not store message"); Save(); }
                if (reply) Reply(id,null,new JObj()); Push(room,item);
                var handler = LocalSent; if (handler != null) try { handler(room,item); } catch (Exception e) { Error(e); }
                return;
            }
            if (reply) Reply(id,null,Obj("success",false));
        }
        public void Run()
        {
            try {
                tcp.ReceiveTimeout = 30000; Handshake(); tcp.ReceiveTimeout = 0; UnityEngine.Debug.Log("[CHATNET] client connected");
                var fragments = new MemoryStream(); bool fragmented = false;
                while (true) {
                    byte[] h = Read(stream,2); bool fin = (h[0]&128)!=0; int op = h[0]&15; if ((h[0]&112)!=0 || (h[1]&128)==0) throw new IOException("Invalid frame");
                    ulong len = (ulong)(h[1]&127); if (len == 126) { byte[] x=Read(stream,2); len=(ulong)(x[0]*256+x[1]); } else if (len == 127) { byte[] x=Read(stream,8); len=0; foreach(byte b in x) len=(len<<8)|b; }
                    if (len > 65536 || (op >= 8 && (!fin || len > 125))) throw new IOException("Invalid frame length");
                    byte[] mask=Read(stream,4), data=Read(stream,(int)len); for(int i=0;i<data.Length;i++) data[i]^=mask[i%4];
                    if (op==8) { Frame(8,data); break; } if (op==9) { Frame(10,data); continue; } if (op==10) continue;
                    if (op==1 && !fragmented) { fragments.SetLength(0); } else if (op!=0 || !fragmented) throw new IOException("Invalid opcode");
                    fragments.Write(data,0,data.Length); if (fragments.Length > 65536) throw new IOException("Message too large"); fragmented=!fin;
                    if (fin) Rpc(new UTF8Encoding(false,true).GetString(fragments.ToArray()));
                }
            } catch (Exception e) { if (!(e is EndOfStreamException) && !(e is ObjectDisposedException)) Error(e); }
            finally { Close(); lock (Gate) Clients.Remove(this); UnityEngine.Debug.Log("[CHATNET] client disconnected"); }
        }
    }
}
