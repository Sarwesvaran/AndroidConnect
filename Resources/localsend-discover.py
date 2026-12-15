#!/usr/bin/env python3
"""Passive LocalSend v2 LAN announcement listener. No port scans or transfer acceptance."""
import argparse, ipaddress, json, socket, time
GROUP='224.0.0.167'; PORT=53317

def parse(data, addr):
    try:
        obj=json.loads(data)
        if not isinstance(obj,dict): return None
        alias=obj.get('alias'); fp=obj.get('fingerprint'); version=obj.get('version'); protocol=obj.get('protocol'); port=obj.get('port')
        ip=ipaddress.IPv4Address(addr)
        if ip.is_loopback or ip.is_multicast or ip.is_unspecified: return None
        if not isinstance(alias,str) or not alias.strip() or len(alias)>160 or any(ord(c)<32 for c in alias): return None
        if not isinstance(fp,str) or not fp or len(fp)>256: return None
        if not isinstance(version,str) or not version.startswith('2.'): return None
        # Official CLI direct IP targets are probed via HTTPS on the default port.
        if protocol!='https' or port!=PORT: return None
        model=obj.get('deviceModel')
        return {'id':str(ip), 'alias':alias, 'ip':str(ip), 'model':model[:100] if isinstance(model,str) else ''}
    except (ValueError,TypeError,UnicodeError): return None

def discover(seconds):
    devices={}
    with socket.socket(socket.AF_INET,socket.SOCK_DGRAM,socket.IPPROTO_UDP) as s:
        s.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1)
        if hasattr(socket,'SO_REUSEPORT'): s.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEPORT,1)
        s.bind(('',PORT))
        s.setsockopt(socket.IPPROTO_IP,socket.IP_ADD_MEMBERSHIP,socket.inet_aton(GROUP)+socket.inet_aton('0.0.0.0'))
        deadline=time.monotonic()+seconds
        while time.monotonic()<deadline:
            s.settimeout(max(.01,deadline-time.monotonic()))
            try: data,addr=s.recvfrom(8192)
            except socket.timeout: break
            device=parse(data,addr[0])
            if device and (len(devices)<64 or device['id'] in devices): devices[device['id']]=device
    return sorted(devices.values(),key=lambda x:(x['alias'].lower(),x['ip']))
if __name__=='__main__':
    p=argparse.ArgumentParser(); p.add_argument('--seconds',type=float,default=10); a=p.parse_args()
    print(json.dumps(discover(min(15,max(1,a.seconds)))))
