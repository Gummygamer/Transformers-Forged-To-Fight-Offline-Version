using System;
using System.Collections.Generic;
using System.IO;
using System.Net;
using System.Text;
using System.Threading;
using Tftf.Odr;

public static class TftfAveMesh
{
    static readonly object Gate = new object();
    static readonly Dictionary<string, Record> Store = new Dictionary<string, Record>();
    static readonly Dictionary<string, string> Nodes = new Dictionary<string, string>();
    static readonly Dictionary<string, List<long>> Rates = new Dictionary<string, List<long>>();
    static readonly Dictionary<string, JObj> Queue = new Dictionary<string, JObj>();
    static readonly Dictionary<string, long> Sent = new Dictionary<string, long>();
    static TftfRaidNet.Identity key;
    static Thread worker;
    static bool running;
    static string path, url;
    static long digestAt;
    public static volatile bool Paused;
    public static volatile string LastError = "", DisplayName = "";
    public static volatile int Changed;
    public static string Uid { get { lock (Gate) return key == null ? "" : key.Uid; } }
    static string S(JObj o, string k) { return o == null || o[k] == null ? "" : Convert.ToString(o[k]); }
    static long N(object v) { try { return Convert.ToInt64(v); } catch { return 0; } }
    static bool Digits(string s) { if (string.IsNullOrEmpty(s) || s.Length > 20) return false; foreach (char c in s) if (c < '0' || c > '9') return false; return true; }
    static string Cut(string s) { if (s.Length <= 12) return s; s=s.Substring(0,12); return char.IsHighSurrogate(s[11]) ? s.Substring(0,11) : s; }
    static string E(string s) { return Uri.EscapeDataString(s); }
    static JObj Obj(params object[] a) { var o=new JObj(); for(int i=0;i<a.Length;i+=2)o[(string)a[i]]=a[i+1]; return o; }
    static List<object> List(object o) { return o as List<object> ?? new List<object>(); }
    sealed class Record { public string Wire, Aid, Quest, Uid, Content; public long Ts; public JObj Doc; public string Id { get { return Aid+"|"+Quest+"|"+Uid; } } }
    static Record Parse(string wire, long now) {
        try {
            if (Encoding.ASCII.GetByteCount(wire)+3>1100) return null;
            string[] f=wire.Split(' '); long bg,x,y,cleared,points,ts;
            if(f.Length!=16 || f[0]!="1" || !Digits(f[1]) || !Digits(f[4]) || !long.TryParse(f[6],out bg) || !long.TryParse(f[7],out x) || !long.TryParse(f[8],out y) || !long.TryParse(f[9],out cleared) || !long.TryParse(f[10],out points) || (f[11]!="0" && f[11]!="1") || !long.TryParse(f[13],out ts) || ts<now-604800 || ts>now+600) return null;
            string body=string.Join(" ",f,0,14); if(!TftfRaidNet.Verify(f[4],f[14],body,f[15])) return null;
            string ev=Uri.UnescapeDataString(f[2]), quest=Uri.UnescapeDataString(f[3]), name=Uri.UnescapeDataString(f[5]), hero=Uri.UnescapeDataString(f[12]);
            if(name.Length>12 || ev.Length==0 || quest.Length==0) return null;
            return new Record { Wire=wire,Aid=f[1],Quest=quest,Uid=f[4],Ts=ts,Content=string.Join(" ",f,0,13),Doc=Obj("aid",f[1],"event",ev,"quest",quest,"uid",f[4],"name",name,"bg",bg,"x",x,"y",y,"cleared",cleared,"points",points,"completed",f[11]=="1","hero",hero,"ts",ts) };
        } catch { return null; }
    }
    static Record Create(JObj d, Record old, long now) {
        string content="1 "+S(d,"aid")+" "+E(S(d,"event"))+" "+E(S(d,"quest"))+" "+key.Uid+" "+E(Cut(S(d,"name")))+" "+N(d["bg"])+" "+N(d["x"])+" "+N(d["y"])+" "+N(d["cleared"])+" "+N(d["points"])+" "+(object.Equals(d["completed"],true)?"1":"0")+" "+E(S(d,"hero"));
        long ts=N(d["ts"]); if(old!=null && old.Content!=content) ts=Math.Max(ts,old.Ts+1);
        string body=content+" "+ts, wire=body+" "+key.Public+" "+key.Sign(body);
        if(Encoding.ASCII.GetByteCount(wire)+3>1100) { LastError="AvE record exceeds 1100 bytes"; return null; }
        return Parse(wire,now);
    }
    static bool Add(Record r) {
        Record old; if(Store.TryGetValue(r.Id,out old) && old.Ts>=r.Ts)return false;
        Store[r.Id]=r;
        if(Store.Count>256) { Record oldest=null; foreach(var v in Store.Values) if(oldest==null || v.Ts<oldest.Ts) oldest=v; Store.Remove(oldest.Id); Queue.Remove(oldest.Id); }
        return true;
    }
    static void Save() { var lines=new List<string>(); foreach(var r in Store.Values)lines.Add(r.Wire); TftfRaidNet.Atomic(path,string.Join("\n",lines.ToArray())); }
    public static void Start(string root,string serverUrl="http://127.0.0.1:8080") { lock(Gate) {
        if(running)return;
        try { Directory.CreateDirectory(root); path=Path.Combine(root,"tftf_ave_mesh.txt"); url=serverUrl.TrimEnd('/'); key=new TftfRaidNet.Identity(Path.Combine(root,"tftf_raid_key.txt"));
            Store.Clear(); Nodes.Clear(); Rates.Clear(); Queue.Clear(); Sent.Clear(); digestAt=0;
            if(File.Exists(path)) foreach(string line in File.ReadAllLines(path)) { var r=Parse(line,TftfRaidNet.Now()); if(r!=null && Add(r))Queue[r.Id]=r.Doc; }
            running=true; worker=new Thread(Work) { IsBackground=true, Name="TftfAveMesh" }; worker.Start();
        } catch(Exception e) { LastError=e.Message; if(key!=null)key.Dispose(); key=null; }
    } }
    public static void Stop() { Thread t; lock(Gate) { if(!running)return; running=false; t=worker; } if(t!=Thread.CurrentThread)t.Join(10000); lock(Gate) { if(key!=null)key.Dispose(); key=null; } }
    static JObj Sync() {
        var req=(HttpWebRequest)WebRequest.Create(url+"/tftf/ave/sync"); req.Timeout=4000; req.ReadWriteTimeout=4000; req.Proxy=null; req.Method="POST"; req.ContentType="application/json";
        byte[] bytes=Encoding.UTF8.GetBytes(JsonLite.Write(Obj("uid",key.Uid,"name",DisplayName ?? "","records",new List<object>(Queue.Values)),false)); req.ContentLength=bytes.Length; using(var s=req.GetRequestStream())s.Write(bytes,0,bytes.Length);
        using(var response=req.GetResponse()) using(var reader=new StreamReader(response.GetResponseStream())) { var e=JsonLite.Parse(reader.ReadToEnd()) as JObj; if(e==null || e["error"]!=null || !(e["result"] is JObj))throw new IOException("AvE bridge rejected request"); return (JObj)e["result"]; }
    }
    static void Publish(Record r) { foreach(string uid in TftfAllianceMesh.Members(r.Aid)) { if(uid==key.Uid)continue; string node; if(!Nodes.TryGetValue(uid,out node))node=TftfAllianceMesh.NodeOf(uid); if(!string.IsNullOrEmpty(node))TftfMesh.SendService(node,"VP "+r.Wire,4); } TftfMesh.SendService("*","VP "+r.Wire,4); }
    static void Handle(TftfMesh.ServicePacket p,long now) {
        List<long> times; if(!Rates.TryGetValue(p.Source,out times))Rates[p.Source]=times=new List<long>(); times.RemoveAll(x=>x<=now-10); if(times.Count>=20)return; times.Add(now);
        if(p.Body.StartsWith("VP ")) { var r=Parse(p.Body.Substring(3),now); if(r==null || r.Uid==key.Uid)return; Nodes[r.Uid]=p.Source; if(Add(r)) { Queue[r.Id]=r.Doc; Save(); Changed++; } return; }
        if(!p.Body.StartsWith("VD "))return; string[] parts=p.Body.Substring(3).Split(' '); if(parts.Length!=2 || !Digits(parts[0]))return;
        var versions=new Dictionary<string,long>(); foreach(string entry in parts[1].Split(',')) { string[] f=entry.Split(':'); long ts; if(f.Length==2 && Digits(f[0]) && long.TryParse(f[1],out ts))versions[f[0]]=ts; }
        int count=0; foreach(var r in Store.Values) { long ts; if(r.Aid==parts[0] && (!versions.TryGetValue(r.Uid,out ts) || ts<r.Ts)) { TftfMesh.SendService(p.Source,"VP "+r.Wire,4); if(++count>=20)break; } }
    }
    static void Digest(string aid) { if(!Digits(aid))return; var entries=new List<string>(); foreach(var r in Store.Values) { if(r.Aid!=aid)continue; string entry=r.Uid+":"+r.Ts; if(entries.Count>=40 || ("VD "+aid+" "+string.Join(",",entries.ToArray())+","+entry).Length>1100)break; entries.Add(entry); } string body="VD "+aid+" "+string.Join(",",entries.ToArray()); foreach(string link in TftfMesh.LinkIds())TftfMesh.ToNeighbour(link,body); }
    static void Tick(long now) {
        if(TftfMesh.Running)foreach(var p in TftfMesh.DrainServices("V"))Handle(p,now);
        var result=Sync(); Queue.Clear();
        foreach(object item in List(result["own"])) { var d=item as JObj; if(d==null)continue; string id=S(d,"aid")+"|"+S(d,"quest")+"|"+key.Uid; Record old; Store.TryGetValue(id,out old); var r=Create(d,old,now); if(r==null)continue; long sent; Sent.TryGetValue(id,out sent); bool changed=old==null || old.Content!=r.Content;
            if(changed || now-sent>=60) { if(!changed && old!=null)r=old; if(changed) Add(r); Save(); Publish(r); Sent[id]=now; }
        }
        if(TftfMesh.Running && now-digestAt>=30) { Digest(S(result,"aid")); digestAt=now; }
    }
    static void Work() { while(true) { try { lock(Gate) { if(!running)break; if(!Paused)Tick(TftfRaidNet.Now()); } } catch(Exception e) { LastError=e.Message; UnityEngine.Debug.Log("[AVEMESH] "+e.Message); } Thread.Sleep(3000); } }
}
