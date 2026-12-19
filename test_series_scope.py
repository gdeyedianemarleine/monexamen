import json
import os
from unittest import TestCase
from unittest.mock import patch

from approvals import digest
from live_catalog import released,visas


class SeriesScopeTest(TestCase):
    def test_optional_scope_for_new_publications(self):
        doc = {'level': 'BAC', 'title': 'Activité de test'}
        entry = {'date': '2024-01-01', 'visa': 'fixture', 'access': 'free', 'series': ['F2','GC2']}
        with patch.dict(os.environ, MISSION_REVIEW_SHA256='', MISSION_VISAS=json.dumps({digest(doc):entry})):
            self.assertEqual(released([{'content':doc}], 'free')[0]['series'], ['F2','GC2'])
            self.assertFalse(released([{'content':doc}], 'pass'))
            for bad in [[], 'A1', ['X'], ['A', 'A'], [None]]:
                entry['series'] = bad
                os.environ['MISSION_VISAS'] = json.dumps({digest(doc):entry})
                with self.assertRaises(ValueError):
                    visas()
