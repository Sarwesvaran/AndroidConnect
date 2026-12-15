import base64, importlib.util, plistlib, tempfile, unittest, zipfile
from pathlib import Path
import xml.etree.ElementTree as ET
ROOT=Path(__file__).resolve().parents[1]
def load(name,path):
    spec=importlib.util.spec_from_file_location(name,ROOT/path); mod=importlib.util.module_from_spec(spec); spec.loader.exec_module(mod); return mod
release=load('release','scripts/create-appcast.py'); discovery=load('discovery','Resources/localsend-discover.py')
class Tests(unittest.TestCase):
    def test_feed(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'AndroidConnect-0.1.9-arm64.zip'; output=Path(d)/'appcast.xml'
            info={'CFBundleShortVersionString':'0.1.9','CFBundleVersion':'10','CFBundleIdentifier':'com.sarvstechnologies.androidconnect','LSMinimumSystemVersion':'13.0','SUFeedURL':'https://github.com/example/AndroidConnect/releases/latest/download/appcast.xml','SUPublicEDKey':base64.b64encode(bytes(32)).decode()}
            with zipfile.ZipFile(p,'w') as z: z.writestr('Android Connect.app/Contents/Info.plist',plistlib.dumps(info))
            sig=f'sparkle:edSignature="{base64.b64encode(bytes(64)).decode()}" length="{p.stat().st_size}"'
            release.generate('example/AndroidConnect',p,sig,'A & B',output)
            item=ET.parse(output).find('./channel/item'); self.assertEqual(item.find('{'+release.NS+'}version').text,'10'); self.assertIn('<p>A &amp; B</p>',item.find('description').text); self.assertIn('Installation',item.find('description').text); self.assertEqual(item.find('enclosure').get('length'),str(p.stat().st_size))
            with self.assertRaises(ValueError): release.generate('wrong/Repo',p,sig,'',output)
            with self.assertRaises(ValueError): release.generate('example/AndroidConnect',p,sig.replace(f'length="{p.stat().st_size}"','length="1"'),'',output)
    def test_notes_escaped(self):
        rendered=release.render_notes('# New version\n- A <script> & B\n- New icon')
        self.assertIn('<h2>New version</h2>',rendered)
        self.assertIn('<li>A &lt;script&gt; &amp; B</li>',rendered)
        self.assertNotIn('<script>',rendered)
    def test_peer(self):
        import json
        obj={'alias':'Phone','fingerprint':'abc','version':'2.1','protocol':'https','port':53317,'deviceModel':'Pixel'}
        self.assertEqual(discovery.parse(json.dumps(obj),'192.168.1.4')['ip'],'192.168.1.4')
        self.assertIsNone(discovery.parse(b'[]','192.168.1.4')); self.assertIsNone(discovery.parse(b'{','192.168.1.4'))
        self.assertIsNone(discovery.parse(json.dumps(obj),'127.0.0.1')); obj['protocol']='http'; self.assertIsNone(discovery.parse(json.dumps(obj),'192.168.1.4'))
if __name__=='__main__': unittest.main()
