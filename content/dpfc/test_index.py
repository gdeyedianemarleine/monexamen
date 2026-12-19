import json
import unittest
from .export_csv import ROOT, NAMES, read, spreadsheet


class TestIndex(unittest.TestCase):
    def test_sources_and_pages(self):
        sources = {d["id"]: d for d in read("sources")}
        self.assertEqual(len(sources), 19)
        for src in sources.values():
            self.assertRegex(src["sha256"], r"^[0-9a-f]{64}$")
            self.assertEqual(src["edition"], "2026-2027")
            self.assertTrue(src["url"].startswith("https://dpfc-ci.net/"))
        rows = read("progression")
        self.assertEqual(len(set(r["id"] for r in rows)), len(rows))
        self.assertEqual(len(set(r["subject"] for r in rows)), 13)
        for row in rows:
            src = sources[row["source"]]
            self.assertEqual(src["subject"], row["subject"])
            self.assertTrue(1 <= row["page"] <= src["pages"])
            self.assertEqual(row["url"], src["url"] + f"#page={row['page']}")
            self.assertEqual(row["level"], "BEPC" if row["scope"] == "3e" else "BAC")
            self.assertTrue(row["topics"] and all(row["topics"]))

    def test_alignment(self):
        all_lessons = json.loads(
            (ROOT.parent / "lessons.json").read_text(encoding="utf-8")
        )
        lessons = {l["title"]: l for l in all_lessons}
        alignment = read("alignment")
        self.assertEqual(len(alignment), 52)
        self.assertEqual(len({r["title"] for r in alignment}), len(alignment))
        rows = {r["id"]: r for r in read("progression")}
        for item in alignment:
            lesson = lessons[item["title"]]
            self.assertIn(item["status"], {"direct", "appui", "non_repere"})
            self.assertEqual(item["references"] == [], item["status"] == "non_repere")
            self.assertTrue(item["urls"])
            for k in ("level", "subject"):
                self.assertEqual(lesson[k], item[k])
                for key in item["references"]:
                    self.assertEqual(item[k], rows[key][k])
            pages = {
                r["url"]
                for r in rows.values()
                if (r["subject"], r["level"]) == (item["subject"], item["level"])
                and (not item["references"] or r["id"] in item["references"])
            }
            self.assertEqual(set(item["urls"]), pages)

    def test_csv(self):
        for name in NAMES:
            self.assertEqual((ROOT / f"{name}.csv").read_bytes(), spreadsheet(name))
