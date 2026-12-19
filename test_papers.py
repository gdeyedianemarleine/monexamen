import csv
import io
import json
from pathlib import Path
import threading
import unittest
from urllib.request import urlopen

import paper_catalog
import server


class Papers(unittest.TestCase):
    def setUp(self):
        self.data = paper_catalog.read()
        self.papers = json.loads(self.data)

    def test_catalogue(self):
        self.assertEqual(self.data, Path("mobile/assets/epreuves.json").read_bytes())
        self.assertTrue(self.papers)
        self.assertEqual(paper_catalog.validate(self.papers), self.papers)

    def test_current_coverage(self):
        out = io.StringIO()
        paper_catalog.coverage(self.papers, out)
        self.assertEqual(out.getvalue(), Path("content/dpfc/couverture_epreuves.csv").read_text())

    def test_missing_register(self):
        output = io.StringIO()
        paper_catalog.missing(self.papers, output)
        self.assertEqual(output.getvalue(), Path("content/dpfc/manquants.csv").read_text())

    def test_all_series_and_no_cross_counting(self):
        sample = dict(
            self.papers[0],
            exam="BAC",
            series="F1",
            year="2024",
            kind="annale",
            session="test",
            evidence="test",
            corrections=[],
        )
        output = io.StringIO()
        paper_catalog.coverage(paper_catalog.validate([sample]), output)
        table = {
            r[1]: r[2:] for r in list(csv.reader(io.StringIO(output.getvalue())))[1:]
        }
        self.assertEqual(
            set(table),
            set("3e A A1 A2 B C D E F F1 F2 F3 F4 G1 G2 GC2".split()) | {"Non précisée"},
        )
        self.assertEqual(table["F1"], ["1", "0", "0", "0"])
        self.assertEqual(table["F"], ["0"] * 4)

    def test_no_implicit_annale(self):
        row = next(p for p in self.papers if p["exam"] == "BEPC" and p["kind"] == "exemple")
        for extra in (
            {"kind": "annale"},
            {"series": "D"},
            {"page": True},
            {"url": "https://dpfc-ci.net.invalid/test.pdf"},
            {
                "corrections": [
                    dict(url=row["url"], kind="corrigé", page=8, end=7, note="test")
                ]
            },
        ):
            with self.subTest(extra=extra), self.assertRaises(ValueError):
                paper_catalog.validate([dict(row, **extra)])
        self.assertRaises(ValueError, paper_catalog.validate, [row, row])

    def test_session_correction_requires_its_own_evidence(self):
        paper = next(p for p in self.papers if p["kind"] == "annale" and p.get("corrections"))
        item = dict(paper["corrections"][0])
        item.pop("evidence")
        with self.assertRaisesRegex(ValueError, "evidence"):
            paper_catalog.validate([dict(paper, corrections=[item])])

    def test_live_feed(self):
        with server.ThreadingHTTPServer(("127.0.0.1", 0), server.Handler) as service:
            threading.Thread(target=service.serve_forever, daemon=True).start()
            try:
                url = f"http://127.0.0.1:{service.server_port}/api/epreuves"
                with urlopen(url, timeout=5) as reply:
                    self.assertEqual(reply.headers["Cache-Control"], "no-store")
                    self.assertEqual(reply.read(), self.data)
            finally:
                service.shutdown()
