#!/usr/bin/env python3
"""Temporary, token-protected LAN transfer. HTTP only; trusted networks only."""
import argparse, html, http.server, ipaddress, json, os, pathlib, secrets, shutil, socket, tempfile, threading, time, uuid
from urllib.parse import urlsplit, parse_qs, quote

MAX_FILE = 20 * 1024**3
CHUNK = 1024 * 1024
PAGE = '''<!doctype html><html><head><meta name="viewport" content="width=device-width, initial-scale=1"><title>Android Connect</title><style>:root{color-scheme:light dark;--bg:#f2f5f7;--card:#fff;--text:#142633;--muted:#506676;--accent:#087e89;--border:#dce4e9}@media(prefers-color-scheme:dark){:root{--bg:#101b25;--card:#1b2d39;--text:#eaf4f7;--muted:#b9cdd5;--border:#314955}}*{box-sizing:border-box}body{font:16px system-ui,sans-serif;background:var(--bg);color:var(--text);margin:auto;padding:24px 18px;max-width:680px}header{display:flex;align-items:center;gap:12px;margin:5px 0 22px}.mark{display:grid;place-items:center;width:50px;height:50px;border-radius:14px;background:var(--accent);color:white;font-size:26px;font-weight:700}h1{font-size:26px;margin:0 0 4px}h2{font-size:19px;margin:0 0 12px}section{background:var(--card);border:1px solid var(--border);padding:20px;border-radius:18px;margin:14px 0}a,button{color:white;background:var(--accent);border:0;border-radius:10px;padding:13px 16px;display:inline-block;text-decoration:none;overflow-wrap:anywhere;font:inherit;cursor:pointer}button{width:100%;font-weight:600}button:disabled{opacity:.55}input{width:100%;font:inherit;padding:12px;border:1px dashed var(--border);border-radius:10px}small,p{color:var(--muted)}progress{width:100%;height:12px;accent-color:var(--accent)}ul{padding:0;list-style:none}li{margin:8px 0;overflow-wrap:anywhere}li a{width:100%}footer{font-size:13px;line-height:1.5;color:var(--muted)}</style></head><body><header><div class="mark" aria-hidden="true">⇄</div><div><h1>Android Connect</h1><small>SARVS Technologies · Direct Wi-Fi</small></div></header><section><h2>Receive on Android</h2><p>Tap a file to save it to your phone.</p>__FILES__</section><section><h2>Send to Mac</h2><p>Select one or more files to upload.</p><input type="file" id="files" multiple><p><button id="send">Send to Mac</button></p><progress id="bar" max="100" value="0"></progress><p id="status" aria-live="polite"></p></section><footer>Keep Android Connect open. Use only on a trusted private network. This session is not encrypted.</footer><script>const status=document.getElementById('status'),bar=document.getElementById('bar'),button=document.getElementById('send');function upload(f){return new Promise((resolve,reject)=>{const x=new XMLHttpRequest();x.open('POST',location.pathname+'upload?name='+encodeURIComponent(f.name));x.setRequestHeader('Content-Type','application/octet-stream');x.upload.onprogress=e=>{if(e.lengthComputable)bar.value=100*e.loaded/e.total};x.onload=()=>x.status===201?resolve(x.responseText):reject(new Error(x.responseText||'HTTP '+x.status));x.onerror=()=>reject(new Error('Network interrupted'));x.onabort=()=>reject(new Error('Cancelled'));x.send(f);});}button.onclick=async()=>{const files=Array.from(document.getElementById('files').files);if(!files.length)return;button.disabled=true;let n=0;try{for(const f of files){bar.value=0;status.textContent='Sending '+f.name+'…';await upload(f);n++;}status.textContent=n+' file(s) saved on Mac.';bar.value=100;}catch(e){status.textContent=n+' saved; '+e.message;}finally{button.disabled=false;}};</script></body></html>'''

def choose_ip():
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
        s.connect(('192.0.2.1', 9)) # route lookup only, no packets sent
        return s.getsockname()[0]

def main():
    p=argparse.ArgumentParser(); p.add_argument('--ip'); p.add_argument('--receive',required=True); p.add_argument('--parent',type=int); p.add_argument('files',nargs='*'); a=p.parse_args()
    ip=str(ipaddress.IPv4Address(a.ip or choose_ip()))
    if ip in ('0.0.0.0','255.255.255.255') or ipaddress.ip_address(ip).is_multicast: raise ValueError('Choose a specific local IPv4 address')
    dest=pathlib.Path(a.receive).expanduser().resolve(); dest.mkdir(parents=True,exist_ok=True)
    files=[pathlib.Path(f).resolve(strict=True) for f in a.files]; files=[f for f in files if f.is_file()]
    token=secrets.token_urlsafe(24); prefix='/'+token+'/'; slots=threading.BoundedSemaphore(3)
    # Only transfer telemetry and the initial session URL go to stdout.
    output_lock=threading.Lock()
    class Transfer:
        def __init__(self,name,label,total):
            self.id=uuid.uuid4().hex; self.name=name; self.label=label
            self.total=total; self.bytes=0; self.last=0
            self.emit('start')
        def emit(self,state):
            now=time.monotonic()
            if state=='progress' and now-self.last<0.25 and self.bytes<self.total: return
            self.last=now
            event={'id':self.id,'name':self.name,'label':self.label,'bytes':self.bytes,'total':self.total,'state':state}
            with output_lock: print(json.dumps(event,ensure_ascii=True),flush=True)
        def advance(self,count):
            self.bytes+=count; self.emit('progress')

    class Handler(http.server.BaseHTTPRequestHandler):
        def setup(self):
            super().setup(); self.connection.settimeout(60)
        def log_message(self,*args): pass
        def valid(self):
            return self.headers.get('Host') == f'{ip}:{self.server.server_port}'
        def headers_common(self):
            self.send_header('Cache-Control','no-store'); self.send_header('Referrer-Policy','no-referrer'); self.send_header('X-Content-Type-Options','nosniff'); self.send_header('X-Frame-Options','DENY'); self.send_header('Content-Security-Policy',"default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'self'; form-action 'none'; frame-ancestors 'none'")
        def reply(self,code,body,kind='text/plain; charset=utf-8'):
            data=body.encode(); self.send_response(code); self.headers_common(); self.send_header('Content-Type',kind); self.send_header('Content-Length',str(len(data))); self.end_headers(); self.wfile.write(data)
        def do_GET(self):
            if not self.valid(): return self.reply(403,'Invalid host')
            path=urlsplit(self.path).path
            if path==prefix:
                links=''.join(f'<li><a href="{prefix}file/{i}" download>{html.escape(f.name)}</a></li>' for i,f in enumerate(files))
                return self.reply(200,PAGE.replace('__FILES__','<ul>'+links+'</ul>' if links else '<p>No Mac files selected for this session.</p>'),'text/html; charset=utf-8')
            if not path.startswith(prefix+'file/'): return self.reply(404,'Not found')
            idx=path[len(prefix+'file/'):]
            if not idx.isascii() or not idx.isdecimal() or len(idx)>8 or int(idx)>=len(files): return self.reply(404,'Not found')
            if not slots.acquire(False): return self.reply(503,'Transfer busy; retry')
            transfer=None
            try:
                f=files[int(idx)]
                with f.open('rb') as src:
                    size=os.fstat(src.fileno()).st_size
                    transfer=Transfer(f.name,'Sending to Android · Direct Wi-Fi / HTTP',size)
                    self.send_response(200); self.headers_common(); self.send_header('Content-Type','application/octet-stream'); self.send_header('Content-Disposition',"attachment; filename*=UTF-8''"+quote(f.name,safe='')); self.send_header('Content-Length',str(size)); self.end_headers()
                    while transfer.bytes<size:
                        data=src.read(min(CHUNK,size-transfer.bytes))
                        if not data: raise OSError('Source file changed')
                        self.wfile.write(data); transfer.advance(len(data))
                    self.wfile.flush()
                transfer.emit('completed')
            except (OSError,ValueError):
                if transfer is not None: transfer.emit('failed')
                self.close_connection=True
            finally: slots.release()
        def do_POST(self):
            path=urlsplit(self.path)
            if not self.valid() or path.path!=prefix+'upload': return self.reply(404,'Not found')
            if self.headers.get('Origin') != f'http://{ip}:{self.server.server_port}' or self.headers.get('Content-Type')!='application/octet-stream': return self.reply(403,'Invalid upload origin or type')
            names=parse_qs(path.query).get('name',[]); name=names[0] if len(names)==1 else ''
            if not name or name in ('.','..') or '/' in name or '\\' in name or any(ord(c)<32 for c in name) or len(name.encode('utf-8'))>240: return self.reply(400,'Invalid filename')
            try: size=int(self.headers.get('Content-Length','-1'))
            except ValueError: size=-1
            if self.headers.get('Transfer-Encoding') or not 0<=size<=MAX_FILE: return self.reply(413,'Invalid size; maximum 20 GiB per file')
            if not slots.acquire(False): return self.reply(503,'Transfer busy; retry')
            tmp=None; transfer=None; saved=False
            try:
                if shutil.disk_usage(dest).free<size: return self.reply(507,'Insufficient free space')
                transfer=Transfer(name,'Receiving from Android · Direct Wi-Fi / HTTP',size)
                with tempfile.NamedTemporaryFile(dir=dest,prefix='.android-connect-',delete=False) as out:
                    tmp=pathlib.Path(out.name); left=size
                    while left:
                        data=self.rfile.read(min(CHUNK,left))
                        if not data: raise OSError('Incomplete upload')
                        out.write(data); left-=len(data); transfer.advance(len(data))
                stem,suffix=os.path.splitext(name)
                for i in range(10000):
                    target=dest/(name if i==0 else f'{stem} ({i}){suffix}')
                    try: os.link(tmp,target); break
                    except FileExistsError: continue
                else: raise OSError('Too many duplicate names')
                saved=True; transfer.emit('completed')
                self.reply(201,'Saved '+target.name)
            except OSError:
                if transfer is not None and not saved: transfer.emit('failed')
                self.close_connection=True
                try: self.reply(500,'Upload failed; check free space and connection')
                except OSError: pass
            finally:
                if tmp is not None: tmp.unlink(missing_ok=True)
                slots.release()
    server=http.server.ThreadingHTTPServer((ip,0),Handler)
    if a.parent:
        def monitor():
            while os.getppid()==a.parent: time.sleep(1)
            server.shutdown()
        threading.Thread(target=monitor,daemon=True).start()
    print(f'http://{ip}:{server.server_port}{prefix}',flush=True)
    try: server.serve_forever()
    finally: server.server_close()

if __name__=='__main__': main()
