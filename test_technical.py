import hashlib
import json
import os
import unittest
from collections import Counter
from pathlib import Path
from unittest.mock import patch
import tech_lessons
from live_catalog import released


class Technical(unittest.TestCase):
    def test_register(self):
        raw=Path("content/technical.json").read_bytes()
        self.assertEqual(tech_lessons.manifest(),json.loads(raw))
        items=tech_lessons.collection()
        self.assertEqual(len({r["content"]["title"] for r in items}),72)
        rows=[{"content":r["content"]} for r in items]
        with patch.dict(os.environ, MISSION_TECH_SHA256=hashlib.sha256(raw).hexdigest(),MISSION_VISAS="{}"):
            visible=released(rows,"free")
            self.assertEqual(Counter(i["series"][0] for i in visible),{s:12 for s in tech_lessons.INITIAL_TRACKS})
            self.assertEqual(released(rows,"pass"),[])
            rows[0]["content"]={**rows[0]["content"],"title":"Test de modification"}
            self.assertEqual(len(released(rows,"free")),71)
            os.environ["MISSION_TECH_SHA256"]=""
            self.assertEqual(released(rows,"free"),[])
