from collections import Counter
from copy import deepcopy
from unittest import TestCase

from approvals import digest
from ops.national_review import load_bank, read, ROOT, check_questions
from ops.reinforcement import BLOCK, TARGETS, catalogue, course, original, question, sheets
from server import validate


class ReinforcementTests(TestCase):
    @classmethod
    def setUpClass(cls):
        cls.pack = load_bank()[1]
        cls.orig = read(ROOT / 'offline/4ca7472faa3302dbeaaec5b8899bddbd64901bdadd60c76f5f6aa4eef9e05eec.json')

    def test_exercises(self):
        baseline = {r['id']: r for r in self.orig['lessons'] + self.orig['workshops']['lessons']}
        self.assertEqual(Counter(t[0] for t in TARGETS.values()), {'partiel':231, 'non_repere':175})
        self.assertEqual(len(catalogue()), 406)
        for key, task in catalogue().items():
            initial = baseline[key]['content']
            self.assertEqual(digest(initial), TARGETS[key][1])
            self.assertNotIn(task['text'], [b['data']['text'] for b in initial['blocks']])
            check_questions({'blocks': [question(key)]})

    def test_course_integrity(self):
        extended = [course(row) for row in self.orig['lessons']]
        self.assertEqual(extended, self.pack['lessons'])
        self.assertEqual([original(row) for row in extended], self.orig['lessons'])
        count = 0
        for row in extended:
            self.assertEqual(course(row), row)
            if row['version'] == 2:
                count += 1
                validate(row['content'])
                self.assertEqual(sum(b['id']==BLOCK for b in row['content']['blocks']), 1)
        self.assertEqual(count, 278)
        modified = deepcopy(next(r for r in extended if r['version']==2))
        b = next(b for b in modified['content']['blocks'] if b['id']==BLOCK)
        b['data']['answer'] = (b['data']['answer'] + 1) % 3
        self.assertIs(original(modified), modified)

    def test_scoped_sheets_and_removal(self):
        workshops = self.pack['workshops']['lessons']
        actual = {r['id']:r for r in self.pack['sources']}
        found = []
        rows = {row['id']:row for row in workshops}
        for sheet in sheets(workshops):
            self.assertEqual(sheet, actual[sheet['id']])
            self.assertEqual(len(sheet['related']), len(sheet['quiz']))
            self.assertLessEqual(sheet['questions'], 10)
            for i,key in enumerate(sheet['related']):
                found.append(key)
                self.assertEqual(sorted(rows[key]['series']), sheet['series'])
                for field in ['level','subject']:
                    self.assertEqual(rows[key]['content'][field],sheet[field])
                q = catalogue()[key]
                self.assertEqual(sheet['quiz'][i], [i,q['text'],q['options'],q['answer'],q['feedback']])
        self.assertEqual(len(found),len(set(found)))
        row = deepcopy(rows[found[0]])
        row['content']['skill'] += ' modifié'
        self.assertEqual(list(sheets([row])), [])
        self.assertEqual(list(sheets([])), [])
        changed = dict(rows[found[0]], series=['GC2','A1'])
        self.assertEqual(list(sheets([changed])), [])
        expected = [k for k in rows if k in TARGETS and digest(rows[k]['content']) == TARGETS[k][1]
                    and sorted(rows[k]['series'] or ['3e']) == sorted(TARGETS[k][3])]
        self.assertCountEqual(found, expected)
        self.assertEqual(sum(s['questions'] for s in sheets(self.orig['workshops']['lessons'])), 128)
