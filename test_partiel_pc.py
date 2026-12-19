"""Vérifications des adaptations et de leurs barèmes en demi-points."""

from unittest import TestCase

from content.partiel_pc import collection
from server import validate


class PartielPC(TestCase):
    def setUp(self):
        self.rows = collection()
        self.items = [
            {b["id"]: b for b in row["content"]["blocks"] if b["settings"]}
            for row in self.rows
        ]

    def answer(self, number, key):
        data = self.items[number - 1][key]["data"]
        answer = data["answer"]
        return data["options"][answer] if "options" in data else answer

    def test_coverage(self):
        self.assertEqual(collection(), self.rows)
        self.assertEqual([len(group) for group in self.items], [16, 10, 8, 8, 11, 9])
        totals = [sum(b["settings"]["points"] for b in group.values()) for group in self.items]
        self.assertEqual(totals, [16, 14, 10, 8, 14, 10])
        for row in self.rows:
            validate(row["content"])
            self.assertEqual(row["series"], [])
            self.assertEqual(row["ref"]["scope"], "3e")
            self.assertEqual(row["ref"]["status"], "revision")
            self.assertEqual(row["ref"]["urls"], [])
            self.assertEqual(row["content"]["subject"], "Physique-Chimie")
            self.assertEqual(row["content"]["level"], "BEPC")
        self.assertEqual(len({r["content"]["title"] for r in self.rows}), 6)

    def test_flottaison(self):
        self.assertEqual([self.answer(1, f"a{i}") for i in range(1, 7)],
                         ["poids", "la poussée d’Archimède", "même direction",
                          "contraires", "valeur", "gravité"])
        self.assertEqual([self.answer(1, f"b{i}").split()[0] for i in range(1, 6)],
                         ["Pₐ", "P", "a", "P", "Pₐ"])

    def test_energy_and_power(self):
        ec, ep = 2 * 6**2 / 2, 2 * 10 * 4
        for i, result in enumerate((ec, ep, ec + ep), 1):
            self.assertEqual(self.answer(1, f"c{i}"), f"{result:g} J")
        work = -65 * 10 * 7
        self.assertEqual(int(self.answer(3, "q2n")), abs(work))
        self.assertEqual(self.answer(3, "q3a"), "Résistant")
        self.assertEqual(self.answer(3, "q4n"), f"{abs(work) / 30:.2f} W".replace(".", ","))
        self.assertIn("−151,67 W", self.items[2]["q4n"]["data"]["feedback"])

    def test_immersion(self):
        force = 3 - 2
        self.assertEqual(int(self.answer(2, "q2n")), force)
        self.assertEqual(self.answer(2, "q31n"), f"{3 / 10} kg".replace(".", ","))
        self.assertEqual(int(self.answer(2, "q32n")), force / (1 * 10) * 1000)
        self.assertEqual(int(self.answer(2, "q4l")), force / 0.5)
        self.assertIn("vers le haut", self.answer(2, "q4v"))

    def test_supplements(self):
        m = 200 / 1000
        potential = m * 10 * (20 / 100)
        self.assertAlmostEqual(potential, 0.4)
        self.assertEqual(self.answer(5, "q31n"), self.answer(5, "q32"))
        self.assertEqual(int(self.answer(5, "q33n")), (2 * potential / m) ** 0.5)
        oxygen = int(self.answer(6, "q41n"))
        hydrogen = int(self.answer(6, "q42n"))
        self.assertEqual(oxygen + hydrogen, 60)
        self.assertEqual(hydrogen, 2 * oxygen)
        self.assertEqual(self.answer(6, "q31").split(" → "),
                         self.answer(6, "q32").split(" → ")[::-1])
