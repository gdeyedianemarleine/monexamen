"""La correction du studio suit les règles de mobile/lib/answers.dart."""

import json
from pathlib import Path
import shutil
import subprocess
import unittest

ROOT = Path(__file__).parent
CASES = [
    ["8 400", "8400", None, True],
    ["8\u202f400", "8400", None, True],
    [" 8400,0 ", "8400", None, True],
    ["8400.", "8400", None, True],
    ["84 00", "8400", None, False],
    ["-8400", "8400", None, False],
    ["", "8400", None, False],
    ["-5", "−5", None, True],
    ["2,5", "2.5", None, True],
    ["l'aorte", "L’aorte", None, True],
    ["equite", "équité", "EDHC", True],
    ["these", "thèse", "Français", False],
    ["these", "thèse", None, False],
    ["ou", "où", "Philosophie", True],
    ["aorte", "veine", "EDHC", False],
    ["7 / 8", "7/8", None, True],
    ["7 8", "7/8", None, False],
    [",65", "0,65", None, True],
    ["l’ellipse", "ellipse", "Arts plastiques", True],
    ["Ki Zerbo", "Ki-Zerbo", "Philosophie", True],
    ["le meilleur", "meilleur", "Français", False],
    ["18 cm", "18", "Mathématiques", False],
]


@unittest.skipUnless(shutil.which("node"), "Node absent")
class WebAnswers(unittest.TestCase):
    def test_rules(self):
        script = (ROOT / "web/answers.js").read_text() + (
            "\nconsole.log(JSON.stringify("
            + json.dumps(CASES)
            + ".map(([own, target, subject]) => acceptsAnswer(own, target, subject))));"
        )
        run = subprocess.run(
            ["node", "--input-type=module", "-"],
            input=script,
            capture_output=True,
            text=True,
            check=True,
        )
        for case, given in zip(CASES, json.loads(run.stdout), strict=True):
            self.assertIs(given, case[3], case)


if __name__ == "__main__":
    unittest.main()
