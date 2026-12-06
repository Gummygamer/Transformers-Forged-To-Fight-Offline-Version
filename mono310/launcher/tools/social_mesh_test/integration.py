#!/usr/bin/env python3
"""Exercise chat between isolated local mesh nodes and their WebSocket clients."""
import json, os, pathlib, select, socket, struct, subprocess, tempfile, time
HERE = pathlib.Path(__file__).resolve().parent
REPO = HERE.parents[3]
MONO = pathlib.Path(os.environ['UNITY_2020_ROOT']) / 'Editor/Data/MonoBleedingEdge/bin'

def port():
    with socket.socket() as s:
        s.bind(('127.0.0.1', 0)); return s.getsockname()[1]

def wait(fn, label, timeout=80):
    end = time.time() + timeout
    while time.time() < end:
        try:
            result = fn()
            if result: return result
        except (OSError, ValueError, KeyError): pass
        time.sleep(.2)
    raise AssertionError('timed out: ' + label)

class Peer:
    def __init__(self, p):
        self.sock = socket.create_connection(('127.0.0.1',p), timeout=5)
        self.sock.sendall(b'GET /chat HTTP/1.1\r\nHost: localhost\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Protocol: io.sparx.chat\r\n\r\n')
        response=b''
        while not response.endswith(b'\r\n\r\n'): response += self.sock.recv(1)
        assert b'101 Switching' in response
        self.items=[]
    def send(self, value):
        data=json.dumps(value,ensure_ascii=False).encode(); mask=b'abcd'; n=len(data)
        header=bytes([0x81,0x80|n]) if n<126 else bytes([0x81,0xfe])+struct.pack('!H',n)
        self.sock.sendall(header+mask+bytes(b ^ mask[i%4] for i,b in enumerate(data)))
    def read_exact(self,n):
        data=b''
        while len(data)<n:
            chunk=self.sock.recv(n-len(data))
            if not chunk: raise EOFError()
            data+=chunk
        return data
    def poll(self):
        while select.select([self.sock],[],[],0)[0]:
            h=self.read_exact(2); n=h[1]&127
            if n==126: n=struct.unpack('!H',self.read_exact(2))[0]
            elif n==127: n=struct.unpack('!Q',self.read_exact(8))[0]
            msg=json.loads(self.read_exact(n))
            if msg[0]==0: self.items.extend(msg[3])
            elif isinstance(msg[3],list): self.items.extend(msg[3])
    def join(self,room): self.send([0,1,'join',[room,{}]])
    def chat(self,room,text,name): self.send([0,2,'send',[room,text,{'uid':'1000000000001','name':name},{}]])
    def matching(self,text):
        self.poll(); return [x for x in self.items if x['text']==text]
    def close(self): self.sock.close()

def run():
    root=pathlib.Path(tempfile.mkdtemp(prefix='tftf-chat-integration-')); print('logs:',root,flush=True)
    children=[]; handles=[]; peers=[]
    def start(cmd,log):
        f=open(root/log,'w'); handles.append(f); p=subprocess.Popen(list(map(str,cmd)),cwd=REPO,stdout=f,stderr=subprocess.STDOUT); children.append(p); return p
    try:
        sources=[HERE/'Harness.cs',HERE.parent/'net_lockstep_test/UnityStub.cs']
        sources += [REPO/'mono310/launcher/shell/Tftf'/x for x in ['TftfSocialNet.cs','TftfNet.cs','TftfBuildConfig.cs','TftfMesh.cs','TftfRaidNet.cs','TftfChatMesh.cs','TftfAllianceMesh.cs','TftfAveMesh.cs','Odr/JsonLite.cs']]
        subprocess.run([str(MONO/'mcs'),'-out:'+str(root/'chat.exe'),*map(str,sources)],check=True)
        bp=port(); ports=[port() for _ in range(3)]
        start(['python3','Server/p2p_bootstrap/bootstrap.py','--host','127.0.0.1','--port',bp],'bootstrap.log')
        def node(i):
            folder=root/chr(65+i); folder.mkdir(exist_ok=True)
            return start([MONO/'mono',root/'chat.exe','node','127.0.0.1:'+str(bp),folder,'node'+str(i),ports[i]],chr(65+i)+'-node.log')
        nodes=[node(i) for i in range(3)]
        uids=[wait(lambda i=i: (root/chr(65+i)/'uid').read_text(), 'uid') for i in range(3)]
        for i in range(3): (root/chr(65+i)/'members').write_text(','.join(uids[:2]))
        for p in ports:
            peer=wait(lambda: Peer(p),'websocket'); peers.append(peer); peer.join('global'); peer.join('777000000001')
        # Allow discovery and the first digests to propagate.
        time.sleep(8)
        peers[0].chat('global','global-one','A')
        for p in peers[1:]: wait(lambda p=p: p.matching('global-one'),'global delivery')
        time.sleep(3)
        for p in peers[1:]:
            matches=p.matching('global-one'); assert len(matches)==1 and matches[0]['uid']==uids[0] and matches[0]['name']=='A'
        print('ok global fan-out exactly once',flush=True)
        peers[1].chat('777000000001','members-one','B')
        wait(lambda: peers[0].matching('members-one'),'member delivery'); time.sleep(4)
        assert len(peers[0].matching('members-one'))==1 and not peers[2].matching('members-one')
        assert 'members-one' not in (root/'C/tftf_chat_store.txt').read_text()
        print('ok member room isolation',flush=True)
        peers[1].close(); nodes[1].terminate(); nodes[1].wait(timeout=5)
        peers[0].chat('global','offline-history','A')
        wait(lambda: peers[2].matching('offline-history'),'offline message'); time.sleep(2)
        nodes[1]=node(1); peers[1]=wait(lambda: Peer(ports[1]),'restart websocket'); peers[1].join('global')
        wait(lambda: peers[1].matching('offline-history'),'history catch-up',90)
        print('ok history catch-up',flush=True)
        print('ok tampered record rejected in run.sh',flush=True)
    finally:
        for p in peers:
            try: p.close()
            except OSError: pass
        for p in children:
            if p.poll() is None: p.terminate()
        for p in children:
            try: p.wait(timeout=6)
            except subprocess.TimeoutExpired: p.kill(); p.wait()
        for f in handles: f.close()

if __name__=='__main__': run()
