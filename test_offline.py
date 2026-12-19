from collections import Counter
import base64
import hashlib
import unittest
import xml.etree.ElementTree as ET
from offline import build


class OfflineTest(unittest.TestCase):
    def test_content(self):
        docs = build.catalogue()
        self.assertEqual([d['n'] for d in docs], list(range(1, 600)))
        self.assertEqual(Counter(d['level'] for d in docs), {'BEPC': 204, 'BAC': 395})
        self.assertTrue(all(any(b['type'] == 'choice' for b in d['blocks']) for d in docs))
        self.assertEqual(sum(b['type'] in ('choice', 'gap') for d in docs for b in d['blocks']), 1101)

    def test_script_and_permissions(self):
        html = build.render()
        self.assertIn("connect-src 'none'", html)
        self.assertEqual(html.count('</script>'), 1)
        script = html.split('<script>')[1].split('</script>')[0]
        signature = base64.b64encode(hashlib.sha256(script.encode()).digest()).decode()
        self.assertIn(f"script-src 'sha256-{signature}'", html)
        root = ET.parse(build.HERE / 'AndroidManifest.xml').getroot()
        self.assertFalse(any(e.tag.startswith('uses-permission') for e in root))
        self.assertEqual(root.attrib['package'], 'ci.missionbepcbac.offline')
