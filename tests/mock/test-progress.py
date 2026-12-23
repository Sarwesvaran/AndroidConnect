#!/usr/bin/env python3
"""Exercise framed byte telemetry, negotiated speed matching, and subsequent commands."""
import json, os, pathlib, subprocess, sys, tempfile
helper=sys.argv[1]
def session(speed=None, mismatch=False):
    env=os.environ.copy()
    if speed is not None: env['MOCK_USB_SPEED']=str(speed)
    if mismatch: env['MOCK_USB_MISMATCH']='1'
    return subprocess.Popen([helper,'serve'],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE,env=env)
def ask(p,*args):
    p.stdin.write(('\t'.join(str(arg).encode().hex() for arg in args)+'\n').encode());p.stdin.flush()
    frames=[]
    while True:
        line=p.stdout.readline()
        assert line, 'Helper closed unexpectedly'
        obj=json.loads(line)
        if not isinstance(obj,dict) or not obj.get('progress'):return obj,frames
        frames.append((obj['sent'],obj['total']))
def close(p):
    p.stdin.close()
    assert p.wait(timeout=5)==0,p.stderr.read().decode()
    p.stdout.close();p.stderr.close()
with tempfile.TemporaryDirectory() as d:
    p=session()
    try:
        phone,_=ask(p,'info'); assert phone['usbSpeed']==3
        dst=pathlib.Path(d)/'hello.txt'
        result,events=ask(p,'get',4,'hello.txt',65537,dst)
        assert result=={} and events==[(2,5),(5,5)],events
        assert dst.read_bytes()==b'hello'
        result,events=ask(p,'put',65537,5,dst,'copy.txt')
        assert result=={} and events==[(2,5),(5,5)],events
        entries,events=ask(p,'list',65537,5)
        assert not events and entries[0]['name']=='copy.txt'
    finally: close(p)
for speed,mismatch,expected in [(4,False,4),(5,False,5),(6,False,6),(0,False,0),(4,True,0)]:
    p=session(speed,mismatch)
    try: assert ask(p,'info')[0]['usbSpeed']==expected
    finally: close(p)
print('PASS: exact USB identity, reported link speeds, unknown fallback, progress framing, upload/download contents, persistent session.')
