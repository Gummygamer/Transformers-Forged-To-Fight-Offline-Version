using System;
using System.IO;
using System.Net.Sockets;
using System.Text;
using System.Collections.Generic;
using Tftf.Odr;

class Harness
{
    static void Check(bool value, string name) { if (!value) throw new Exception(name); Console.WriteLine("ok " + name); }
    static List<object> A(params object[] v) { return new List<object>(v); }
    static JObj O(params object[] v) { var o=new JObj(); for(int i=0;i<v.Length;i+=2)o[(string)v[i]]=v[i+1]; return o; }
    class Peer : IDisposable
    {
        readonly TcpClient client = new TcpClient(); readonly NetworkStream stream;
        public Peer() {
            client.Connect("127.0.0.1",8091); client.ReceiveTimeout=3000; stream=client.GetStream();
            byte[] req=Encoding.ASCII.GetBytes("GET /chat HTTP/1.1\r\nHost: 127.0.0.1:8091\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\nSec-WebSocket-Protocol: io.sparx.chat\r\n\r\n"); stream.Write(req,0,req.Length);
            var sb=new StringBuilder(); while(!sb.ToString().EndsWith("\r\n\r\n")) { int b=stream.ReadByte(); if(b<0)throw new Exception("handshake EOF"); sb.Append((char)b); }
            string s=sb.ToString(); Check(s.Contains("101 Switching Protocols") && s.Contains("s3pPLMBiTxaQ9kYGzzhZRbK+xOo=") && s.Contains("Sec-WebSocket-Protocol: io.sparx.chat"),"handshake");
        }
        public void Frame(int op, byte[] data) {
            var h=new List<byte>(); h.Add((byte)(128|op)); if(data.Length<126)h.Add((byte)(128|data.Length)); else {h.Add(254);h.Add((byte)(data.Length>>8));h.Add((byte)data.Length);} byte[] mask={1,2,3,4};h.AddRange(mask); for(int i=0;i<data.Length;i++)h.Add((byte)(data[i]^mask[i%4])); byte[] b=h.ToArray();stream.Write(b,0,b.Length);
        }
        public void Send(object v) {Frame(1,Encoding.UTF8.GetBytes(JsonLite.Write(v,false)));}
        byte[] Read(int n) {var b=new byte[n];int p=0;while(p<n){int k=stream.Read(b,p,n-p);if(k==0)throw new EndOfStreamException();p+=k;}return b;}
        public byte[] FrameRead(out int op) {byte[] h=Read(2);op=h[0]&15;int n=h[1]&127;if(n==126){var x=Read(2);n=x[0]*256+x[1];}return Read(n);}
        public List<object> Receive() {int op;var data=FrameRead(out op);if(op!=1)throw new Exception("expected text");return (List<object>)JsonLite.Parse(Encoding.UTF8.GetString(data));}
        public void Garbage() { byte[] b={0x81,0};stream.Write(b,0,b.Length); Check(stream.ReadByte()==-1,"garbage closes client"); }
        public void Dispose(){client.Close();}
    }
    static JObj Push(Peer p,string text) {var a=p.Receive();Check(Convert.ToInt32(a[0])==0 && (string)a[2]=="global","push frame");var item=(JObj)((List<object>)a[3])[0];Check((string)item["text"]==text,"push text");Check((string)item["filtered"]==text,"push filtered");return item;}
    static void Join(Peer p) {p.Send(A(0,1,"join",A("global",O("history",true,"limit",100))));var a=p.Receive();Check(a[3] is List<object>,"join array");}
    static void Records(string root)
    {
        Directory.CreateDirectory(root);
        using (var key = new TftfRaidNet.Identity(Path.Combine(root,"record-key")))
        using (var other = new TftfRaidNet.Identity(Path.Combine(root,"other-key"))) {
            long now = TftfRaidNet.Now();
            var item = O("id","1700000000000-000000000001","name","Tester","text","hello", "ts",now,"attributes",O("uid","local","name","Tester"));
            var r = TftfChatMesh.Record.Create(key,"global",item); var rebuilt = r.Item();
            Check(r != null && (string)rebuilt["uid"] == key.Uid && (string)rebuilt["name"] == "Tester" && (string)rebuilt["text"] == "hello", "signed record round trip");
            Check(TftfChatMesh.Record.Parse(r.Wire.Replace("hello","hallo"),now)==null,"tampered text rejected");
            Check(TftfChatMesh.Record.Parse(r.Wire.Replace(key.Public,other.Public),now)==null,"wrong key rejected");
            Check(TftfChatMesh.Record.Parse(r.Wire,now+604801)==null,"expired rejected");
            item["text"] = new string('界',500); r = TftfChatMesh.Record.Create(key,"global",item);
            Check(r != null && r.Wire.Length <= 1050 && r.Text.Length > 0,"multibyte shrink");
            Check(TftfChatMesh.Record.Create(key,"bad room",item)==null,"non-token room rejected");
            Check(!TftfChatMesh.Shared("2000000000001"),"offline alliance remains local");
        }
    }
    static int Node(string[] args)
    {
        string root=args[2]; Directory.CreateDirectory(root);
        TftfMesh.TestId=args[3]; TftfMesh.CachePath=Path.Combine(root,"mesh-cache");
        TftfSocialNet.Port=int.Parse(args[4]); TftfSocialNet.Start(root);
        TftfChatMesh.RoomMembers = room => { string p=Path.Combine(root,"members"); return room == "777000000001" && File.Exists(p) ? File.ReadAllText(p).Trim().Split(',') : new string[0]; };
        string error=TftfMesh.Join(args[1]); if(error!=null) throw new Exception(error);
        TftfChatMesh.Start(root); File.WriteAllText(Path.Combine(root,"uid"),TftfChatMesh.Uid);
        while (!File.Exists(Path.Combine(root,"stop"))) System.Threading.Thread.Sleep(200);
        TftfChatMesh.Stop(); TftfSocialNet.Stop(); TftfMesh.Stop(); return 0;
    }
    static string MeshAid() { string aid=TftfAllianceMesh.CurrentAid; return aid=="offline" || aid=="none" || aid=="2000000000001" ? "" : aid; }
    static IEnumerable<string> Rooms() { string a=MeshAid(); return string.IsNullOrEmpty(a) ? new string[0] : new [] { a,a+"a",a+"_bg0",a+"_bg1",a+"_bg2",a+"o" }; }
    static string[] RoomMembers(string room) { string a=MeshAid(); if(string.IsNullOrEmpty(a))return new string[0]; if(room==a+"o")return TftfAllianceMesh.Officers(a); if(room==a || room==a+"a" || room==a+"_bg0" || room==a+"_bg1" || room==a+"_bg2")return TftfAllianceMesh.Members(a); return new string[0]; }
    static int AllianceNode(string[] args)
    {
        string root=args[3]; Directory.CreateDirectory(root);
        TftfMesh.TestId=args[4]; TftfMesh.CachePath=Path.Combine(root,"mesh-cache");
        if(args[0]=="full") { TftfSocialNet.Port=int.Parse(args[6]); TftfSocialNet.Start(root); TftfChatMesh.Rooms=Rooms; TftfChatMesh.RoomMembers=RoomMembers; }
        string error=TftfMesh.Join(args[1]); if(error!=null) throw new Exception(error);
        TftfAllianceMesh.DisplayName=args[4]; TftfAllianceMesh.Start(root,args[2]);
        if(args[0]=="ave" || args[0]=="full") { TftfAveMesh.DisplayName=args[4]; TftfAveMesh.Start(root,args[2]); }
        if(args[0]=="full") TftfChatMesh.Start(root);
        File.WriteAllText(Path.Combine(root,"uid"),TftfAllianceMesh.Uid);
        if(args[0]=="full") File.WriteAllText(Path.Combine(root,"chatuid"),TftfChatMesh.Uid);
        long end=TftfRaidNet.Now()+int.Parse(args[5]);
        while(TftfRaidNet.Now()<end && !File.Exists(Path.Combine(root,"stop"))) System.Threading.Thread.Sleep(200);
        if(args[0]=="full") TftfChatMesh.Stop(); if(args[0]=="ave" || args[0]=="full") TftfAveMesh.Stop(); TftfAllianceMesh.Stop(); if(args[0]=="full") TftfSocialNet.Stop(); TftfMesh.Stop(); return 0;
    }
    static int Main(string[] args)
    {
        try {
            if (args[0] == "node") return Node(args);
            if (args[0] == "alliance" || args[0] == "ave" || args[0] == "full") return AllianceNode(args);
            Records(args[0]);
            int sent=0;TftfSocialNet.LocalSent += (room,item) => { if(room=="global")sent++; };
            TftfSocialNet.Start(args[0]);Check(TftfSocialNet.Running,"start");
            using(var a=new Peer()) using(var b=new Peer()) {
                Join(a);Join(b);
                a.Send(A(0,2,"send",A("global","hello",O("uid","1000000000001","name","Tester","ctrt",new JObj()),new JObj())));
                var reply=a.Receive();Check(Convert.ToInt32(reply[0])==1 && reply[2]==null,"send reply");
                var item=Push(a,"hello");Push(b,"hello");Check((string)item["uid"]=="1000000000001" && (string)item["name"]=="Tester","sender attributes");
                a.Send(A(0,3,"history",A("global",O("limit",100))));Check(((List<object>)a.Receive()[3]).Count==1,"history");
                long now=(long)(DateTime.UtcNow-new DateTime(1970,1,1)).TotalSeconds;
                var remote=O("id","9999999999999-remote","uid","remote","name","Remote","text","delivered","attributes",new JObj(),"ts",now,"channel","global","lang","en","locale","en");
                Check(TftfSocialNet.Deliver("global",remote),"deliver");Push(a,"delivered");Push(b,"delivered");Check(!TftfSocialNet.Deliver("global",remote),"deduplicate");Check(sent==1,"local event");
                a.Frame(9,Encoding.UTF8.GetBytes("ping"));int op;Check(Encoding.UTF8.GetString(a.FrameRead(out op))=="ping" && op==10,"ping pong");
                b.Garbage();a.Send(A(0,4,"join",A("global",new JObj())));Check(a.Receive()[3] is List<object>,"other client survives");
            }
            TftfSocialNet.Stop();TftfSocialNet.Start(args[0]);using(var p=new Peer()) {p.Send(A(0,1,"join",A("global",new JObj())));var items=(List<object>)p.Receive()[3];Check(items.Count==2 && (string)((JObj)items[0])["text"]=="delivered" && (string)((JObj)items[1])["text"]=="hello","persistence newest first");Check((string)((JObj)items[0])["filtered"]==(string)((JObj)items[0])["text"] && (string)((JObj)items[1])["filtered"]==(string)((JObj)items[1])["text"],"history filtered");}
            TftfSocialNet.Stop();return 0;
        } catch(Exception e) {Console.Error.WriteLine(e);TftfSocialNet.Stop();return 1;}
    }
}
