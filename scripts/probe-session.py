#!/usr/bin/env python3
"""Read-only test: open once, list root twice and one subfolder."""
import json, subprocess, sys
with subprocess.Popen([sys.argv[1], 'serve'], stdin=subprocess.PIPE, stdout=subprocess.PIPE) as p:
    def ask(*args):
        p.stdin.write(('\t'.join(str(arg).encode().hex() for arg in args)+'\n').encode())
        p.stdin.flush()
        line = p.stdout.readline()
        if not line:
            raise RuntimeError('MTP helper closed; inspect the diagnostic output above.')
        return json.loads(line)
    try:
        phone = ask('info')
        print('Storage count:', len(phone['stores']), flush=True)
        if not phone['stores']:
            raise RuntimeError('No accessible storage')
        sid = phone['stores'][0]['id']
        for i in range(2):
            entries = ask('list', sid, 4294967295)
            print('Root listing', i+1, ':', len(entries), 'entries', flush=True)
        folder = next((f for f in entries if f['folder'] and f['name'] in ('Download', 'Documents', 'Music')), None)
        if folder:
            print('Subfolder listing:', len(ask('list', sid, folder['id'])), 'entries', flush=True)
        else:
            print('No standard test folder found; skipped subfolder test.', flush=True)
    finally:
        p.stdin.close()
    if p.wait() != 0:
        raise RuntimeError('MTP helper exited with error')
print('Persistent session probe passed.')
