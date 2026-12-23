#!/usr/bin/env python3
"""Check Wi-Fi progress for concurrent files, interrupted upload, and zero-byte file."""
import collections, concurrent.futures, http.client, json, os, pathlib, socket, subprocess, sys, tempfile, threading, time, urllib.parse
ROOT=pathlib.Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as d:
    root=pathlib.Path(d); source=root/'Mac ü.bin'; payload=os.urandom(3*1024*1024+11)
    source.write_bytes(payload); dest=root/'received'
    p=subprocess.Popen([sys.executable,'-u',str(ROOT/'Resources/wifi-transfer.py'),'--ip','127.0.0.1','--receive',str(dest),'--',str(source)],stdout=subprocess.PIPE,text=True)
    records=collections.defaultdict(list); lock=threading.Lock()
    url=urllib.parse.urlsplit(p.stdout.readline().strip())
    def drain():
        for line in p.stdout:
            event=json.loads(line)
            with lock: records[event['id']].append(event)
    thread=threading.Thread(target=drain,daemon=True);thread.start()
    headers={'Origin':f'http://{url.netloc}','Content-Type':'application/octet-stream'}
    def request(method,path,body=None):
        conn=http.client.HTTPConnection(url.hostname,url.port,timeout=10)
        try:
            conn.request(method,path,body=body,headers=headers if method=='POST' else {})
            resp=conn.getresponse();return resp.status,resp.read()
        finally: conn.close()
    try:
        with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
            sending=pool.submit(request,'GET',url.path+'file/0')
            receiving=pool.submit(request,'POST',url.path+'upload?name=Android.bin',payload)
            assert sending.result()==(200,payload)
            assert receiving.result()[0]==201
        assert (dest/'Android.bin').read_bytes()==payload
        assert request('POST',url.path+'upload?name=empty.bin',b'')[0]==201
        # Explicitly send fewer bytes than promised and close the socket.
        with socket.create_connection((url.hostname,url.port),timeout=10) as raw:
            raw.sendall((f'POST {url.path}upload?name=interrupted.bin HTTP/1.1\r\nHost: {url.netloc}\r\nOrigin: http://{url.netloc}\r\nContent-Type: application/octet-stream\r\nContent-Length: 1048577\r\n\r\n').encode()+b'x'*1024)
            raw.shutdown(socket.SHUT_WR)
            while raw.recv(1024): pass
        deadline=time.monotonic()+5
        while time.monotonic()<deadline:
            with lock:
                done=[v for v in records.values() if v[-1]['state'] in ('completed','failed')]
                if len(done)==4: break
            time.sleep(.02)
        assert len(done)==4,records
        byname={v[0]['name']:v for v in done}
        for name,size in [('Mac ü.bin',len(payload)),('Android.bin',len(payload)),('empty.bin',0)]:
            events=byname[name]
            assert events[0]['state']=='start' and events[0]['bytes']==0
            assert events[-1]['state']=='completed' and events[-1]['bytes']==size
            assert all(e['total']==size for e in events)
            assert [e['bytes'] for e in events]==sorted(e['bytes'] for e in events)
            if size: assert any(e['state']=='progress' for e in events)
        assert byname['interrupted.bin'][-1]['state']=='failed'
        assert not (dest/'interrupted.bin').exists()
        assert not list(dest.glob('.android-connect-*'))
        print('PASS: concurrent Wi-Fi progress IDs, real byte counts, zero-byte success, failed interrupted transfer, partial cleanup.')
    finally:
        p.terminate();p.wait(timeout=5);thread.join(timeout=5)
