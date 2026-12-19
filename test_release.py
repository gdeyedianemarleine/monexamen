from pathlib import Path
import os
import hashlib
import unittest
from unittest.mock import patch

from release_lessons import collection, manifest, load
from live_catalog import released, review_manifest


class ReleaseTests(unittest.TestCase):
    def test_documented_and_complete(self):
        items = collection()
        self.assertEqual(len(items),303)
        self.assertEqual(len({doc["subject"] for doc, _ in items.values()}),13)
        self.assertEqual(len({doc["title"] for doc, _ in items.values()}),303)
        self.assertEqual(manifest(),load("content/release.json"))
        self.assertEqual(len(manifest()),303)

    def test_opt_in_matches_only_reviewed_documents(self):
        expected = hashlib.sha256(Path("content/release.json").read_bytes()).hexdigest()
        docs = [{"content":d} for d, _ in collection().values()]
        with patch.dict(os.environ, MISSION_VISAS="{}", MISSION_REVIEW_SHA256=""):
            self.assertEqual(released(docs,"free"),[])
            os.environ["MISSION_REVIEW_SHA256"] = expected
            self.assertEqual(len(released(docs,"free")),303)
            self.assertEqual(released(docs,"pass"),[])
            docs[0]["content"]["title"]="Unreviewed"
            self.assertEqual(len(released(docs,"free")),302)
            self.assertRaises(ValueError,review_manifest,"0"*64)
