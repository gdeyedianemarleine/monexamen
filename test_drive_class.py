from unittest import TestCase

from ops.drive_class import classify
from ops.drive_sources import SERIES


class DriveClassification(TestCase):
    def test_paths(self):
        for path, expected in {
            'Troisième/Physique-Chimie/Leçon.pdf': ('BEPC', [], 'Physique-Chimie'),
            '3ème/DEVOIR_HG.docx': ('BEPC', [], 'Histoire-Géographie'),
            '3ᵉ/Sciences de la Vie et de la Terre/Cellule.doc': ('BEPC', [], 'Sciences de la Vie et de la Terre'),
            'Terminale/F2/Électronique/Chapitre 2.pdf': ('BAC', ['F2'], 'Électronique'),
            'Tle_CDE/Maths.pdf': ('BAC', ['C', 'D', 'E'], 'Mathématiques'),
            'BAC G1/Gestion administrative.pdf': ('BAC', ['G1'], 'Gestion administrative'),
            'Terminale F/Physique appliquée.pdf': ('BAC', ['F'], 'Physique appliquée'),
        }.items():
            with self.subTest(path=path):
                self.assertEqual(classify(path, ''), expected)

    def test_headers(self):
        self.assertEqual(classify('Sujet.pdf', 'BACCALAURÉAT\nSérie : GC2\nGénie civil'),
                         ('BAC', ['GC2'], 'Génie civil'))
        self.assertEqual(classify('3EME/leçon.docx', 'ÉPREUVE DE FRANÇAIS\nIl apprend les maths.'),
                         ('BEPC', [], 'Français'))
        self.assertEqual(classify('Cours.pdf', 'Classe : TleD\nDiscipline : SVT'),
                         ('BAC', ['D'], 'Sciences de la Vie et de la Terre'))

    def test_no_implicit_extension(self):
        for code in SERIES:
            with self.subTest(code=code):
                self.assertEqual(classify(f'Terminale/{code}/Maths.pdf', ''),
                                 ('BAC', [code], 'Mathématiques'))

    def test_conflicts_and_missing_data(self):
        for path, header in [
            ('3EME/Corrigé cPhysique Tle CDE Supernova/leçon.docx', ''),
            ('BEPC/Anglais.pdf', 'Terminale C'),
            ('Terminale/F2/Maths.pdf', 'Série F3'),
            ('Terminale/Maths.pdf', ''),
            ('BAC/X/Maths.pdf', ''),
            ('Troisième/F2/Électronique.pdf', ''),
            ('BEPC/Maths.pdf', 'Épreuve de français'),
            ('Troisième/Leçon 1.pdf', ''),
            ('Cours de droit.pdf', ''),
            ('Terminale/F2/F3/Électronique.pdf', ''),
            ('BAC C et D/Maths.pdf', ''),
            ('BAC F2-F3/Maths.pdf', ''),
        ]:
            with self.subTest(path=path):
                with self.assertRaises(ValueError):
                    classify(path, header)
