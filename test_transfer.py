from copy import deepcopy
from unittest import TestCase

from ops.drive_multi import _application, _row
from ops.drive_sync import revise, validate
from ops.national_review import load_bank, audit_bank
from ops.transfer import evidence


class TransferTests(TestCase):
    def test_all_parameters(self):
        words = ('loupe circuit poids volume vitesse lumiere acide integrateur nucleaire '
                 'bobine calcul litteral pythagore limite urne')
        for n in range(3, 98):
            for subject in ('Mathématiques', 'Physique-Chimie'):
                for t,i,q,b,v,val,u,why,g,ans,w in _application(words, subject, n):
                    opts = [f'{x} {u}'.strip() for x in (val,val+1,2*val+1)]
                    row = _row(('BAC',['D'],subject,'a'*64), (t,i,q,b,v,opts,why,g,str(ans),w,i))
                    updated = revise(row)
                    validate({'lessons':[updated]})
                    self.assertEqual(updated, revise(updated))
                    self.assertEqual(updated['id'], row['id'])

    def test_transfer_requires_intact_solution_and_matching_profile(self):
        rows = load_bank()[1]['workshops']['lessons']
        row = deepcopy(next(r for r in rows if evidence(r) == 'Énergie cinétique'))
        pack = {'lessons':[], 'workshops':{'lessons':[row]}}
        profiles = {row['id']:['3e']}
        self.assertEqual(audit_bank(pack, profiles)[0]['status'], 'direct')
        row['content']['blocks'][1]['data']['answer'] = 'Autre correction'
        self.assertIsNone(evidence(row))
        self.assertEqual(audit_bank(pack, profiles)[0]['status'], 'partiel')
        row = next(r for r in rows if evidence(r) and 'E' in r['series'])
        pack['workshops']['lessons'] = [row]
        result = audit_bank(pack, {row['id']:row['series']})[0]
        self.assertIn('E', result['missing'])
        self.assertEqual(result['status'], 'partiel')
