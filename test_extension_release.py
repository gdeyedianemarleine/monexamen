import hashlib
import json
import os
from pathlib import Path
from unittest import TestCase
from unittest.mock import patch

from extension_lessons import collection, manifest
from live_catalog import released


class ExtensionRelease(TestCase):
    def test_visibility(self):
        raw=Path('content/extension.json').read_bytes()
        docs=collection()
        self.assertEqual(manifest(),json.loads(raw))
        self.assertEqual(len(docs),166)
        rows=[dict(content=d['content']) for d in docs]
        with patch.dict(os.environ, MISSION_EXTENSION_SHA256=hashlib.sha256(raw).hexdigest(),
                        MISSION_VISAS='{}',MISSION_TECH_SHA256='',MISSION_REVIEW_SHA256=''):
            public=released(rows,'free')
            self.assertEqual(len(public),len(docs))
            for i,(original,visible) in enumerate(zip(docs,public),376):
                self.assertEqual(i,visible['order'])
                self.assertEqual(visible.get('series',[]),original['series'])
                self.assertNotEqual(visible.get('series'),[])
            self.assertFalse(released(rows,'pass'))
            os.environ['MISSION_EXTENSION_SHA256']=''
            self.assertFalse(released(rows,'free'))
