import json
import unittest
from pathlib import Path
from urllib.parse import urlsplit


class Papers(unittest.TestCase):
    def test_catalogue(self):
        data = Path("content/dpfc/epreuves.json").read_bytes()
        self.assertEqual(data, Path("mobile/assets/epreuves.json").read_bytes())
        papers = json.loads(data)
        self.assertTrue(papers)
        seen = set()
        for row in papers:
            link = urlsplit(row["url"])
            self.assertEqual(link.scheme, "https")
            self.assertEqual(link.netloc, "dpfc-ci.net")
            self.assertIn(row["exam"], ("BEPC", "BAC"))
            self.assertEqual(row["exam"] == "BEPC", row["series"] == "3e")
            self.assertIn(row["kind"], ("exemple", "format", "annale"))
            self.assertGreater(row["page"], 0)
            self.assertTrue(all(row.get(k) for k in ("subject", "year", "title", "series")))
            key = (row["series"], row["title"], row["url"], row["page"])
            self.assertNotIn(key, seen)
            seen.add(key)
