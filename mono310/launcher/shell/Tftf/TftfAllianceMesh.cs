using System;
using System.Collections.Generic;
using System.IO;
using System.Net;
using System.Text;
using System.Threading;
using Tftf.Odr;

public static class TftfAllianceMesh
{
    static readonly object Gate = new object();
    static readonly Dictionary<string, Record> Store = new Dictionary<string, Record>();
    static readonly Dictionary<string, string> Nodes = new Dictionary<string, string>();
    static readonly Dictionary<string, List<long>> Rates = new Dictionary<string, List<long>>();
    static readonly Dictionary<string, long> Seen = new Dictionary<string, long>();
    static readonly List<JObj> Records = new List<JObj>(), Joins = new List<JObj>(), Leaves = new List<JObj>();
    static readonly List<Op> Pending = new List<Op>();
    static Dictionary<string, string[]> members = new Dictionary<string, string[]>();
    static HashSet<string> links = new HashSet<string>();
    static TftfRaidNet.Identity key;
    static Thread worker;
    static bool running;
    static string path, url, current = "offline";
    static long digestAt;
    static int serverChanged = -1;
    public static volatile bool Paused;
    public static volatile string LastError = "", DisplayName = "";
    public static volatile int Changed;
    public static string Uid { get { lock (Gate) return key == null ? "" : key.Uid; } }
    public static string NodeOf(string uid) { lock (Gate) { string node; return Nodes.TryGetValue(uid ?? "", out node) ? node : ""; } }
    public static string CurrentAid { get { lock (Gate) return current; } }
    public static string[] Members(string aid) { lock (Gate) { string[] a; return members.TryGetValue(aid ?? "", out a) ? (string[])a.Clone() : new string[0]; } }
    public static string[] Officers(string aid) { lock (Gate) { Record r; var a = new List<string>(); if (Store.TryGetValue(aid ?? "", out r)) foreach (JObj m in List(r.Doc["members"])) if (S(m,"rank") != "member") a.Add(S(m,"uid")); return a.ToArray(); } }
    static string S(JObj o,string k) { return o == null || o[k] == null ? "" : Convert.ToString(o[k]); }
    static long N(object x) { try { return Convert.ToInt64(x); } catch { return 0; } }
    static bool Digits(string s) { if (string.IsNullOrEmpty(s) || s.Length > 20) return false; foreach (char c in s) if (c < '0' || c > '9') return false; return true; }
    static string Cut(string s,int n) { if (s.Length <= n) return s; s = s.Substring(0,n); return char.IsHighSurrogate(s[s.Length-1]) ? s.Substring(0,s.Length-1) : s; }
    static string Esc(string s) { return Uri.EscapeDataString(s); }
    static List<object> List(object o) { return o as List<object> ?? new List<object>(); }
    static JObj Obj(params object[] a) { var o = new JObj(); for (int i=0;i<a.Length;i+=2) o[(string)a[i]]=a[i+1]; return o; }
    sealed class Record { public string Wire, Aid, Leader, Signer; public long Ver; public JObj Doc; }
    sealed class Op { public string Aid, Leader, Kind; public long Created, Sent; public int Count; }
    static Record Parse(string wire) {
        try {
            if (wire.Length + 3 > 1100) return null;
            string[] f=wire.Split(' '); long ver, created;
            if (f.Length != 14 || f[0]!="1" || !Digits(f[1]) || !long.TryParse(f[2],out ver) || ver < 1 || !Digits(f[8]) || !long.TryParse(f[9],out created) || !Digits(f[11]) || (f[6]!="0" && f[6]!="1") || (f[7]!="0" && f[7]!="1")) return null;
            string body=string.Join(" ",f,0,12);
            if (!TftfRaidNet.Verify(f[11],f[12],body,f[13])) return null;
            string name=Uri.UnescapeDataString(f[3]), tag=Uri.UnescapeDataString(f[4]), msg=Uri.UnescapeDataString(f[5]);
            if (name.Length>12 || tag.Length>12 || msg.Length>60) return null;
            var roster=new List<object>(); var ids=new HashSet<string>();
            if (f[10].Length>0) foreach (string part in f[10].Split(',')) {
                string[] m=part.Split(':'); long joined;
                if (m.Length!=4 || !Digits(m[0]) || !ids.Add(m[0]) || !long.TryParse(m[3],out joined) || (m[1]!="l" && m[1]!="o" && m[1]!="m")) return null;
                string mn=Uri.UnescapeDataString(m[2]); if (mn.Length>12) return null;
                roster.Add(Obj("uid",m[0],"rank",m[1]=="l"?"leader":m[1]=="o"?"officer":"member","name",mn,"joined",joined));
            }
            return new Record { Wire=wire,Aid=f[1],Ver=ver,Leader=f[8],Signer=f[11],Doc=Obj("aid",f[1],"ver",ver,"name",name,"tag",tag,"msg",msg,"open",f[6]=="1","dissolved",f[7]=="1","leader",f[8],"created",created,"members",roster) };
        } catch { return null; }
    }
    static Record Create(JObj doc) {
        var roster=new List<string>(); foreach (object item in List(doc["members"])) { var m=item as JObj; if (m==null) return null; string rank=S(m,"rank"); roster.Add(S(m,"uid")+":"+(rank=="leader"?"l":rank=="officer"?"o":"m")+":"+Esc(Cut(S(m,"name"),12))+":"+N(m["joined"])); }
        string body="1 "+S(doc,"aid")+" "+N(doc["ver"])+" "+Esc(Cut(S(doc,"name"),12))+" "+Esc(Cut(S(doc,"tag"),12))+" "+Esc(Cut(S(doc,"msg"),60))+" "+(object.Equals(doc["open"],true)?"1":"0")+" "+(object.Equals(doc["dissolved"],true)?"1":"0")+" "+S(doc,"leader")+" "+N(doc["created"])+" "+string.Join(",",roster.ToArray())+" "+key.Uid;
        string wire=body+" "+key.Public+" "+key.Sign(body);
        if (wire.Length+3>1100) { LastError="Alliance record exceeds 1100 bytes"; return null; }
        return Parse(wire);
    }
    static bool Add(Record r, bool reload) {
        Record old; if (Store.TryGetValue(r.Aid,out old)) { if (r.Ver<=old.Ver || r.Signer!=old.Leader) return false; }
        else if (!reload && r.Signer!=r.Leader) return false;
        Store[r.Aid]=r; if (Store.Count>256) { Record oldest=null; foreach (Record v in Store.Values) if (oldest==null || v.Ver<oldest.Ver) oldest=v; Store.Remove(oldest.Aid); }
        return true;
    }
    static void Save() { var a=new List<string>(); foreach (Record r in Store.Values) a.Add(r.Wire); TftfRaidNet.Atomic(path,string.Join("\n",a.ToArray())); }
    public static void Start(string root,string serverUrl="http://127.0.0.1:8080") { lock(Gate) {
        if (running) return;
        try { Directory.CreateDirectory(root); path=Path.Combine(root,"tftf_alliance_mesh.txt"); url=serverUrl.TrimEnd('/'); key=new TftfRaidNet.Identity(Path.Combine(root,"tftf_raid_key.txt"));
            Store.Clear(); Nodes.Clear(); Rates.Clear(); Seen.Clear(); Records.Clear(); Joins.Clear(); Leaves.Clear(); Pending.Clear(); links.Clear(); members.Clear(); current="offline"; digestAt=0; serverChanged=-1;
            if (File.Exists(path)) foreach (string line in File.ReadAllLines(path)) { Record r=Parse(line); if (r!=null && Add(r,true)) Records.Add(r.Doc); }
            running=true; worker=new Thread(Work) { IsBackground=true, Name="TftfAllianceMesh" }; worker.Start();
        } catch(Exception e) { LastError=e.Message; if(key!=null) key.Dispose(); key=null; }
    } }
    public static void Stop() { Thread t; lock(Gate) { if(!running)return; running=false; t=worker; } if(t!=Thread.CurrentThread)t.Join(10000); lock(Gate) { if(key!=null)key.Dispose(); key=null; } }
    static JObj Sync(JObj body) {
        var req=(HttpWebRequest)WebRequest.Create(url+"/tftf/alliance/sync"); req.Timeout=4000; req.ReadWriteTimeout=4000; req.Proxy=null; req.Method="POST"; req.ContentType="application/json";
        byte[] bytes=Encoding.UTF8.GetBytes(JsonLite.Write(body,false)); req.ContentLength=bytes.Length; using(var s=req.GetRequestStream()) s.Write(bytes,0,bytes.Length);
        using(var response=req.GetResponse()) using(var reader=new StreamReader(response.GetResponseStream())) { var envelope=JsonLite.Parse(reader.ReadToEnd()) as JObj; if(envelope==null || envelope["error"]!=null || !(envelope["result"] is JObj)) throw new IOException("Alliance bridge rejected request"); return (JObj)envelope["result"]; }
    }
    static void Send(string uid,string body) { string node; if(Nodes.TryGetValue(uid,out node)) TftfMesh.SendService(node,body,4); TftfMesh.SendService("*",body,4); }
    static void Publish(Record r) { foreach(object item in List(r.Doc["members"])) { string uid=S(item as JObj,"uid"), node; if(uid!=key.Uid && Nodes.TryGetValue(uid,out node)) TftfMesh.SendService(node,"AS "+r.Wire,4); } TftfMesh.SendService("*","AS "+r.Wire,4); }
    static void Digest(string link) { var a=new List<Record>(Store.Values); a.Sort((x,y)=>y.Ver.CompareTo(x.Ver)); var entries=new List<string>(); foreach(var r in a) { if(entries.Count>=64)break; string e=r.Aid+":"+r.Ver; if(string.Join(",",entries.ToArray()).Length+e.Length+4>1100)break; entries.Add(e); } TftfMesh.ToNeighbour(link,"AD "+string.Join(",",entries.ToArray())); }
    static void Handle(TftfMesh.ServicePacket p,long now) {
        List<long> times; if(!Rates.TryGetValue(p.Source,out times)) Rates[p.Source]=times=new List<long>(); times.RemoveAll(x=>x<=now-10); if(times.Count>=20)return; times.Add(now);
        int i=p.Body.IndexOf(' '); if(i<0)return; string cmd=p.Body.Substring(0,i), rest=p.Body.Substring(i+1);
        if(cmd=="AS") { var r=Parse(rest); if(r==null)return; Nodes[r.Signer]=p.Source; if(Add(r,false)) { Records.Add(r.Doc); Save(); } return; }
        if(cmd=="AD") { foreach(string entry in rest.Split(',')) { string[] f=entry.Split(':'); long v; Record r; if(f.Length==2 && Digits(f[0]) && long.TryParse(f[1],out v) && (!Store.TryGetValue(f[0],out r) || r.Ver<v)) TftfMesh.SendService(p.Source,"AG "+f[0],4); } return; }
        if(cmd=="AG") { Record r; if(Store.TryGetValue(rest,out r)) TftfMesh.SendService(p.Source,"AS "+r.Wire,4); return; }
        if(cmd!="AJ" && cmd!="AL")return;
        string[] fields=rest.Split(' '); bool join=cmd=="AJ"; if(fields.Length!=(join?6:5))return;
        int ti=join?3:2; long ts; Record record;
        if(!Digits(fields[0]) || !Digits(fields[1]) || !long.TryParse(fields[ti],out ts) || Math.Abs(now-ts)>600 || !Store.TryGetValue(fields[0],out record) || record.Leader!=key.Uid) return;
        string body=string.Join(" ",fields,0,ti+1); if(!TftfRaidNet.Verify(fields[1],fields[ti+1],body,fields[ti+2]))return;
        string name=join?Uri.UnescapeDataString(fields[2]):""; if(name.Length>12)return;
        Nodes[fields[1]]=p.Source; string id=cmd+" "+rest; if(Seen.ContainsKey(id))return; Seen[id]=now;
        if(join) Joins.Add(Obj("aid",fields[0],"uid",fields[1],"name",name)); else Leaves.Add(Obj("aid",fields[0],"uid",fields[1]));
    }
    static void Tick(long now) {
        if(TftfMesh.Running) foreach(var p in TftfMesh.DrainServices("A")) Handle(p,now);
        var result=Sync(Obj("uid",key.Uid,"name",DisplayName ?? "","records",new List<object>(Records.ToArray()),"joins",new List<object>(Joins.ToArray()),"leaves",new List<object>(Leaves.ToArray()))); Records.Clear(); Joins.Clear(); Leaves.Clear();
        foreach(object item in List(result["own"])) { var doc=item as JObj; if(doc==null)continue; Record old; if(Store.TryGetValue(S(doc,"aid"),out old) && old.Ver>=N(doc["ver"]))continue; var r=Create(doc); if(r!=null && Add(r,false)) { Save(); Publish(r); } }
        foreach(object item in List(result["outbox"])) { var o=item as JObj; if(o==null)continue; string aid=S(o,"aid"), kind=S(o,"op"); Pending.RemoveAll(x=>x.Aid==aid); if(Digits(aid) && (kind=="join" || kind=="leave")) Pending.Add(new Op { Aid=aid,Leader=S(o,"leader"),Kind=kind,Created=now }); }
        current=S(result,"current"); var next=new Dictionary<string,string[]>(); var map=result["members"] as JObj; if(map!=null) foreach(var entry in map.Items) { var list=new List<string>(); foreach(object x in List(entry.Value)) list.Add(Convert.ToString(x)); next[entry.Key]=list.ToArray(); } members=next;
        int changed=(int)N(result["changed"]); if(changed!=serverChanged) { serverChanged=changed; Changed++; }
        foreach(var op in Pending.ToArray()) { string[] roster; bool confirmed=members.TryGetValue(op.Aid,out roster) && Array.IndexOf(roster,key.Uid)>=0; if((op.Kind=="join" && (confirmed || now-op.Created>=600)) || (op.Kind=="leave" && op.Count>=3 && now-op.Sent>=30)) { Pending.Remove(op); continue; } if(op.Count==0 || now-op.Sent>=30) { string body=op.Aid+" "+key.Uid+" "+(op.Kind=="join"?Esc(Cut(DisplayName ?? "",12))+" ":"")+now; Send(op.Leader,(op.Kind=="join"?"AJ ":"AL ")+body+" "+key.Public+" "+key.Sign(body)); op.Sent=now; op.Count++; } }
        if(TftfMesh.Running) { var curr=new HashSet<string>(TftfMesh.LinkIds()); foreach(string link in curr) if(!links.Contains(link) || now-digestAt>=30) Digest(link); if(now-digestAt>=30)digestAt=now; links=curr; } else links.Clear();
        var expired=new List<string>(); foreach(var pair in Seen) if(pair.Value<now-600)expired.Add(pair.Key); foreach(string id in expired)Seen.Remove(id);
    }
    static void Work() { while(true) { try { lock(Gate) { if(!running)break; if(!Paused)Tick(TftfRaidNet.Now()); } } catch(Exception e) { LastError=e.Message; UnityEngine.Debug.Log("[ALLIANCEMESH] "+e.Message); } Thread.Sleep(3000); } }
}
