import json
from unittest import TestCase
from ops import offline_lessons, offline_scans


class IntegraleTest(TestCase):
    def test_versions(self):
        assets = offline_lessons.ROOT / 'mobile/assets'
        self.assertEqual((assets/'offline.json').read_text(encoding='utf8'), offline_lessons.export())
        shelf = json.loads((offline_lessons.ROOT/'offline/scans_catalog.json').read_bytes())
        self.assertEqual(len(shelf), 338)
        self.assertEqual(len({item['id'] for item in shelf}), 338)
        names = offline_scans.paths({}, shelf)
        self.assertEqual(names, list(json.loads(offline_scans.INVENTORY.read_bytes())))
        self.assertEqual(len(names)-2, 10126)
