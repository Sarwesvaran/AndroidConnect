#!/usr/bin/env python3
"""Build a Sparkle appcast from the exact signed ZIP and its bundled Info.plist."""
import argparse, base64, datetime, email.utils, html, plistlib, re, zipfile
from pathlib import Path
import xml.etree.ElementTree as ET
NS='http://www.andymatuschak.org/xml-namespaces/sparkle'
ET.register_namespace('sparkle',NS)
def render_notes(notes):
    # Small deliberately limited Markdown subset; treat all author text as text.
    result=[]; bullets=[]
    def flush():
        if bullets:
            result.append('<ul>'+''.join('<li>'+html.escape(b)+'</li>' for b in bullets)+'</ul>')
            bullets.clear()
    for line in notes.splitlines():
        line=line.strip()
        if line.startswith('- '):
            bullets.append(line[2:]); continue
        flush()
        if not line: continue
        if line.startswith('# '): result.append('<h2>'+html.escape(line[2:])+'</h2>')
        elif line.startswith('## '): result.append('<h3>'+html.escape(line[3:])+'</h3>')
        else: result.append('<p>'+html.escape(line)+'</p>')
    flush()
    result.append('<h3>Installation</h3><p>Finish active USB and wireless transfers and stop sharing before installing. Choose Install Update, follow the prompts, and relaunch when requested. Check About for the new version.</p>')
    return ''.join(result)

def generate(repo, archive, signature_output, notes, output):
    if not re.fullmatch(r'[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+',repo): raise ValueError('Invalid repository')
    with zipfile.ZipFile(archive) as z:
        info=plistlib.loads(z.read('Android Connect.app/Contents/Info.plist'))
    version=info['CFBundleShortVersionString']; build=info['CFBundleVersion']
    if not re.fullmatch(r'\d+\.\d+\.\d+',version) or not re.fullmatch(r'\d+',build): raise ValueError('Invalid bundle version')
    if info['CFBundleIdentifier']!='com.sarvstechnologies.androidconnect': raise ValueError('Unexpected bundle identifier')
    if info.get('SUFeedURL')!=f'https://github.com/{repo}/releases/latest/download/appcast.xml' or len(base64.b64decode(info.get('SUPublicEDKey',''),validate=True))!=32: raise ValueError('Archive not configured for this repository')
    sig=re.search(r'sparkle:edSignature="([A-Za-z0-9+/=]+)"',signature_output)
    size=re.search(r'\blength="(\d+)"',signature_output)
    if not sig or len(base64.b64decode(sig[1],validate=True))!=64 or not size or int(size[1])!=archive.stat().st_size: raise ValueError('Invalid signature output or archive size mismatch')
    expected=f'AndroidConnect-{version}-arm64.zip'
    if archive.name!=expected: raise ValueError('Archive filename must be '+expected)
    root=ET.Element('rss',version='2.0'); channel=ET.SubElement(root,'channel'); ET.SubElement(channel,'title').text='Android Connect updates'
    item=ET.SubElement(channel,'item'); ET.SubElement(item,'title').text='Android Connect '+version
    ET.SubElement(item,'link').text=f'https://github.com/{repo}/releases/tag/v{version}'
    for k,v in [('version',build),('shortVersionString',version),('minimumSystemVersion',info['LSMinimumSystemVersion'])]: ET.SubElement(item,f'{{{NS}}}{k}').text=v
    ET.SubElement(item,'description').text=render_notes(notes)
    ET.SubElement(item,'pubDate').text=email.utils.format_datetime(datetime.datetime.now(datetime.timezone.utc))
    ET.SubElement(item,'enclosure',{'url':f'https://github.com/{repo}/releases/download/v{version}/{expected}',f'{{{NS}}}edSignature':sig[1],'length':size[1],'type':'application/octet-stream'})
    ET.indent(root); ET.ElementTree(root).write(output,encoding='utf-8',xml_declaration=True)
if __name__=='__main__':
    p=argparse.ArgumentParser(); p.add_argument('repo'); p.add_argument('archive',type=Path); p.add_argument('signature',type=Path); p.add_argument('notes',type=Path); p.add_argument('output',type=Path); a=p.parse_args()
    generate(a.repo,a.archive,a.signature.read_text(),a.notes.read_text(),a.output)
