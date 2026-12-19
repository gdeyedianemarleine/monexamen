import io
import json
import os
import unittest
from pathlib import Path
from contextlib import closing
from unittest.mock import patch

import approvals
import server
import test_hardening


class Publication(unittest.TestCase):
    setUp = test_hardening.HardeningTests.setUp
    request = test_hardening.HardeningTests.request

    def test_review_is_specific_to_published_content(self):
        path = Path(server.DB).with_name("decisions.csv")
        self.enterContext(patch.dict(os.environ, MISSION_APPROVALS=""))
        doc = json.loads((server.WEB / "example.json").read_text())
        req = dict(id="", revision=0, note="", content=doc)

        def publish():
            for action, role in (("submit", "author"), ("publish", "reviewer")):
                with closing(server.connect()) as db, db:
                    row = server.change(db, role, dict(req, action=action))
                req.update(id=row["id"], revision=row["revision"])

        publish()
        self.request("/samples.json", expect=404)
        self.request("/app/assets/assets/lessons.json", expect=404)
        self.assertEqual(self.request("/api/lessons")["lessons"], [])
        os.environ["MISSION_APPROVALS"] = str(path)
        output = io.StringIO()
        approvals.template([doc], output)
        path.write_text(output.getvalue())
        self.assertEqual(self.request("/api/lessons")["lessons"], [])
        accepted = output.getvalue().replace("A_RELIRE,,", "APPROUVE,TEST,2025-01-02")
        path.write_text(accepted)
        self.assertEqual(self.request("/api/lessons")["lessons"][0]["content"], doc)
        doc["title"] += " 2"
        publish()
        self.assertEqual(self.request("/api/lessons")["lessons"], [])
        path.write_text(accepted.replace("TEST", ""))
        self.request("/api/lessons", expect=503)
