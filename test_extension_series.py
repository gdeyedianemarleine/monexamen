"""Check the three additional technical tracks independently of the live manifest."""

from collections import Counter
from unittest import TestCase
from urllib.parse import urlsplit

from content.extension_series import collection
from live_catalog import valid_scope
import paper_catalog
import study_api
from server import validate


class AdditionalTracks(TestCase):
    def test_selection_and_source(self):
        items = collection()
        self.assertEqual(
            Counter(r["series"][0] for r in items), {"F3": 12, "G1": 12, "G2": 12}
        )
        self.assertEqual(len({r["content"]["title"] for r in items}), 36)
        self.assertEqual(len({r["ref"]["urls"][0] for r in items}), 36)
        subjects = {"F3": "Électrotechnique", "G1": "Gestion", "G2": "Comptabilité"}
        for row in items:
            (track,) = row["series"]
            doc = row["content"]
            validate(doc)
            self.assertTrue(valid_scope(row))
            self.assertIn(track, study_api.SERIES)
            self.assertIn(track, paper_catalog.SERIES)
            self.assertEqual(doc["level"], "BAC")
            self.assertEqual(doc["subject"], subjects[track])
            self.assertEqual(row["ref"]["status"], "revision")
            (url,) = row["ref"]["urls"]
            self.assertEqual(urlsplit(url).scheme, "https")
            self.assertEqual(
                urlsplit(url).hostname,
                "ecampusontario.pressbooks.pub" if track == "G1" else "openstax.org",
            )

    def test_practice_answers(self):
        checks = {}
        for row in collection():
            data = {block["type"]: block["data"] for block in row["content"]["blocks"]}
            choice = data["choice"]
            self.assertEqual(len(set(choice["options"])), 3)
            self.assertEqual(
                choice["options"][choice["answer"]], data["card"]["answer"]
            )
            for key in ("choice", "gap"):
                self.assertTrue(data[key]["feedback"].strip())
            chapter = row["ref"]["urls"][0].split("/")[-1]
            checks[chapter[:5]] = data["gap"]["answer"]
        self.assertEqual(checks["23-12"], str(8 * 3**2))
        self.assertEqual(checks["10-2-"], str(6 * 100 + 2 * 150))
        self.assertEqual(checks["8-6-d"], str(540 + 80 - 30))
        self.assertEqual(checks["21-3-"], str(30 - 8 - 9))
