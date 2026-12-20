import json
import tempfile
from hashlib import sha256
from pathlib import Path
import unittest
from unittest.mock import patch

from ops import drive_sync as sync


class DriveSyncTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.inbox = Path(tmp.name)
        (self.inbox/'files').mkdir()
        self.feed = self.inbox/'pack.json'
        self.state = self.inbox/'state.json'
        self.initial = json.loads(sync.FEED.read_bytes())['lessons'][:1]
        self.feed.write_text(json.dumps(dict(role=None, lessons=self.initial)))
        self.state.write_text(json.dumps(dict(items={}, baseline=[])))
        self.name = 'Terminale/F2/Électronique/Leçon.txt'
        self.lines = 'Un conducteur ohmique de résistance 15 Ω est traversé par un courant électrique.'
        self.records = {}

    def update(self):
        data = self.lines.encode()
        digest = sha256(data).hexdigest()
        (self.inbox/'files'/(digest+'.txt')).write_bytes(data)
        self.records['private-id'] = dict(status='review', name=self.name, version=digest, sha256=digest)
        self.run_batch()

    def run_batch(self):
        with patch.object(sync, 'collect', return_value=self.records):
            sync.sync('private-folder', self.inbox, self.state, self.feed)
        self.rows = json.loads(self.feed.read_bytes())['lessons']
        for label in ('private-id', 'private-folder', 'Leçon.txt'):
            self.assertNotIn(label, self.state.read_text()+self.feed.read_text())

    def test_lifecycle(self):
        self.update()
        self.assertEqual(self.rows[-1]['series'], ['F2'])
        self.assertEqual(self.rows[-1]['content']['subject'], 'Électronique')
        manifest = json.loads((self.inbox/'bank-feed.json').read_bytes())
        payload = (self.inbox/(manifest['sha256']+'.json')).read_bytes()
        self.assertEqual(sha256(payload).hexdigest(),manifest['sha256'])
        self.assertEqual(len(payload),manifest['size'])
        bank=json.loads(payload)
        self.assertEqual(bank['workshops']['lessons'],self.rows)
        sheets=[s for s in bank['sources'] if s['kind']!='Annale']
        self.assertEqual(len(sheets),1)
        self.assertEqual(sheets[0]['series'],['F2'])
        self.assertEqual(len(sheets[0]['sections']),len(self.rows)-1)
        self.assertNotIn(b'private-id',payload)
        before = self.feed.read_bytes()
        self.records['private-id']['status'] = 'skipped'
        self.run_batch()
        self.assertEqual(self.feed.read_bytes(),before)
        self.records['private-id']['status'] = 'unavailable'
        self.run_batch()
        self.assertEqual(self.feed.read_bytes(),before)
        self.lines = self.lines.replace('15','16')
        self.update()
        self.assertNotEqual(self.feed.read_bytes(),before)
        self.assertGreaterEqual(len(self.rows),3)
        self.name = 'Troisième/Physique-Chimie/Leçon.txt'
        self.update()
        self.assertEqual(self.rows[-1]['series'],[])
        self.assertEqual(self.rows[-1]['content']['level'],'BEPC')
        count = len(self.rows)
        self.records['copy'] = dict(self.records['private-id'])
        self.run_batch()
        self.assertEqual(len(self.rows),count)
        self.records={'other':dict(name='Archive.zip',status='unsupported')}
        self.run_batch()
        self.assertEqual(self.rows,self.initial)

    def test_quarantine(self):
        for name in ['leçon.txt', 'Troisième/Terminale D/Physique-Chimie/Leçon.txt']:
            self.name = name
            self.update()
            self.assertEqual(self.rows,self.initial)
        self.name = 'Troisième/Physique-Chimie/Leçon.txt'
        self.lines += ' Matricule 321XYZ'
        self.update()
        self.assertEqual(self.rows,self.initial)
        self.assertNotIn('321XYZ',self.state.read_text()+self.feed.read_text())

    def test_empty_snapshot(self):
        before = self.feed.read_bytes()
        with self.assertRaises(ValueError):
            self.run_batch()
        self.assertEqual(self.feed.read_bytes(),before)

    def test_same_activity_for_overlapping_classes(self):
        from copy import deepcopy
        base=next(row for row in json.loads(sync.FEED.read_bytes())['lessons']
                  if row['series']==['C','D','E'])
        narrower=dict(deepcopy(base),series=['D'],id='a'*32)
        other_level=dict(deepcopy(base),series=[],id='b'*32)
        other_level['content']['level']='BEPC'
        pack,aliases=sync.presentation(dict(lessons=[base,narrower,other_level]))
        self.assertEqual(pack['lessons'],[base,other_level])
        self.assertEqual(aliases[narrower['id']],dict(target=base['id'],series=['D']))

    def test_supplement(self):
        from collections import Counter
        core = [r['id'] for r in self.initial]
        state,pack = sync.supplement(dict(core=core),dict(lessons=self.initial))
        sync.validate(pack)
        self.assertEqual((state,pack),sync.supplement(state,pack))
        expected = {s:2 for s in 'B F F1 F2 F3 F4 G1 G2 GC2'.split()}
        rows=pack['lessons'][1:]
        self.assertEqual(Counter(r['series'][0] for r in rows),expected)
        self.assertTrue(all(r['content']['level']=='BAC' and len(r['series'])==1 for r in rows))
        self.assertEqual(len(set(r['content']['title'] for r in rows)),18)
