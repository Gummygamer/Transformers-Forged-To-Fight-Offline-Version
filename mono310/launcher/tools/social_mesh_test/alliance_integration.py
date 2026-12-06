#!/usr/bin/env python3
"""Exercise alliance replication using isolated servers and a local bootstrap."""
import json, os, pathlib, socket, subprocess, tempfile, time, urllib.request
HERE = pathlib.Path(__file__).resolve().parent
REPO = HERE.parents[3]
MONO = pathlib.Path(os.environ['UNITY_2020_ROOT']) / 'Editor/Data/MonoBleedingEdge/bin'

def port():
    with socket.socket() as s:
        s.bind(('127.0.0.1', 0)); return s.getsockname()[1]

def wait(fn, label, timeout=100):
    end = time.time() + timeout
    while time.time() < end:
        try:
            result = fn()
            if result:
                print('ok', label, flush=True); return result
        except (OSError, ValueError, KeyError, TypeError): pass
        time.sleep(.5)
    raise AssertionError('timed out: ' + label)

def run():
    root=pathlib.Path(tempfile.mkdtemp(prefix='tftf-alliance-integration-')); print('logs:',root,flush=True)
    children=[]; handles=[]; ports=[port() for _ in range(4)]
    def start(args,log,env=None):
        f=open(root/log,'w'); handles.append(f)
        p=subprocess.Popen(list(map(str,args)),cwd=REPO,env=env,stdout=f,stderr=subprocess.STDOUT); children.append(p); return p
    def request(i,path,body=None):
        data=json.dumps(body if body is not None else {}).encode()
        req=urllib.request.Request('http://127.0.0.1:'+str(ports[i])+path,data=data,headers={'Content-Type':'application/json'})
        with urllib.request.urlopen(req,timeout=5) as r: envelope=json.load(r)
        assert envelope.get('error') is None, envelope
        return envelope['result']
    def doc(i,aid):
        state=json.loads((root/(chr(65+i)+'-server')/'.fakeserver-alliance.json').read_text())
        return state.get('records',{}).get(aid)
    try:
        sources=[HERE/'Harness.cs',HERE.parent/'net_lockstep_test/UnityStub.cs']
        sources += [REPO/'mono310/launcher/shell/Tftf'/x for x in ['TftfSocialNet.cs','TftfNet.cs','TftfBuildConfig.cs','TftfMesh.cs','TftfRaidNet.cs','TftfChatMesh.cs','TftfAllianceMesh.cs','TftfAveMesh.cs','Odr/JsonLite.cs']]
        subprocess.run([str(MONO/'mcs'),'-out:'+str(root/'social.exe'),*map(str,sources)],check=True)
        for i in range(3):
            name=chr(65+i); state=root/(name+'-server'); state.mkdir(); (state/'.fakeserver-xp').write_text('100')
            env=dict(os.environ,HTTP_PORT=str(ports[i]),TFTF_LOG_DIR=str(state),TFTF_TUTORIAL_BLOCKLIST='')
            start(['legible','run','Server/run_local.lbl'],name+'-server.log',env)
            wait(lambda i=i: request(i,'/alliances/refresh'),'server '+name+' ready')
        assert str(request(2,'/alliances/refresh')['alliance']['uid'])=='2000000000001'
        print('ok fresh offline alliance',flush=True)
        start(['python3','Server/p2p_bootstrap/bootstrap.py','--host','127.0.0.1','--port',ports[3]],'bootstrap.log')
        for i in range(2):
            name=chr(65+i); folder=root/name; folder.mkdir()
            start([MONO/'mono',root/'social.exe','alliance','127.0.0.1:'+str(ports[3]),'http://127.0.0.1:'+str(ports[i]),folder,name,'600'],name+'-node.log')
        uids=[wait(lambda i=i: (root/chr(65+i)/'uid').read_text(),'node identity') for i in range(2)]
        wait(lambda: json.loads((root/'A-server/.fakeserver-alliance.json').read_text()).get('mesh_uid')==uids[0], 'A bridge synced')
        created=request(0,'/alliances/create',{'name':'Vanguard','tag':'VGD','pubType':'open'})
        aid=str(created['alliance']['uid']); refresh=request(0,'/alliances/refresh')
        assert str(refresh['alliance']['uid'])==aid and refresh['members'][0]['rank']=='leader'
        print('ok creation and leader',flush=True)
        wait(lambda: any(str(a['uid'])==aid for a in request(1,'/alliances/find',{'query':''})['alliances']), 'discovery')
        request(1,'/alliances/join',{'aid':aid})
        def joined():
            a=request(0,'/alliances/refresh'); b=request(1,'/alliances/refresh'); da=doc(0,aid); db=doc(1,aid)
            return da and db and da['ver']==db['ver'] and len(da['members'])==2 and len(a['members'])==2 and len(b['members'])==2 and da['members'][0]['rank']=='leader' and da['members'][1]['rank']=='member' and da['members'][1]['uid']==uids[1]
        wait(joined,'join converged')
        request(1,'/alliances/leave',{'aid':aid})
        def left():
            a=request(0,'/alliances/refresh'); b=request(1,'/alliances/refresh'); da=doc(0,aid); db=doc(1,aid)
            return da and db and da['ver']==db['ver'] and len(da['members'])==1 and len(a['members'])==1 and 'alliance' not in b
        wait(left,'leave converged')
    finally:
        for p in children:
            if p.poll() is None: p.terminate()
        for p in children:
            try: p.wait(timeout=6)
            except subprocess.TimeoutExpired: p.kill(); p.wait()
        for f in handles: f.close()

if __name__=='__main__': run()
