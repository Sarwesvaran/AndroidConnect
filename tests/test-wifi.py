#!/usr/bin/env python3
import http.client, pathlib, subprocess, sys, tempfile, urllib.parse, os
root=pathlib.Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as tmp:
    base=pathlib.Path(tmp); src=base/'Mac photo ü.bin'; data=os.urandom(2*1024*1024+17); src.write_bytes(data); dest=base/'received'
    p=subprocess.Popen([sys.executable,str(root/'Resources/wifi-transfer.py'),'--ip','127.0.0.1','--receive',str(dest),'--',str(src)],stdout=subprocess.PIPE,text=True)
    try:
        link=p.stdout.readline().strip(); url=urllib.parse.urlsplit(link); assert url.port
        def request(method,path,body=None,headers=None):
            c=http.client.HTTPConnection(url.hostname,url.port,timeout=10); c.request(method,path,body=body,headers=headers or {}); r=c.getresponse(); result=(r.status,r.read()); c.close(); return result
        status,page=request('GET',url.path); assert status==200 and b'Mac photo' in page
        assert request('GET',url.path+'file/0')==(200,data)
        assert request('GET','/invalid/file/0')[0]==404
        headers={'Origin':f'http://{url.netloc}','Content-Type':'application/octet-stream'}; target=url.path+'upload?name='+urllib.parse.quote('Android photo ü.bin')
        assert request('POST',target,data,headers)[0]==201
        assert (dest/'Android photo ü.bin').read_bytes()==data
        assert request('POST',target,b'duplicate',headers)[0]==201
        assert (dest/'Android photo ü (1).bin').read_bytes()==b'duplicate'
        assert (dest/'Android photo ü.bin').read_bytes()==data
        assert request('POST',url.path+'upload?name=..%2Fescape',b'bad',headers)[0]==400
        assert request('POST',target,b'bad',{'Content-Type':'application/octet-stream'})[0]==403
        assert request('POST','/invalid/upload?name=no',b'bad',headers)[0]==404
        assert request('POST',url.path+'upload?name=empty.txt',b'',headers)[0]==201
        assert (dest/'empty.txt').read_bytes()==b''
        print('PASS: browser page, binary download, binary upload, duplicate preservation, invalid token, traversal rejection, origin validation, empty file.')
    finally:
        p.terminate(); p.wait(timeout=5)
