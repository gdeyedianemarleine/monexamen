"""Cinq approfondissements originaux reliés aux progressions DPFC."""
import json
from pathlib import Path

from content.extension_dpfc import _build


def collection():
    path = Path(__file__).with_name("dpfc") / "progression.json"
    groups = {g["id"]: g for g in json.loads(path.read_text(encoding="utf-8"))}
    return [_build(groups[key], *fields) for key, *fields in _COURSES]


_COURSES = [
    ("D12-P12-01", 3, "Éruption ou irruption ? Relire une dépêche",
     "Choisir entre deux paronymes en utilisant les indices de sens.",
     "Le journal du collège annonce une « irruption volcanique ». Tu dois relire le titre avant impression.",
     "Les paronymes ont des formes proches et des sens distincts. Une éruption désigne notamment une émission de matières volcaniques ou l’apparition de boutons sur la peau. Une irruption est une entrée soudaine et brusque. Remplace le nom par sa définition puis vérifie que la scène reste cohérente.",
     "« La chèvre a fait éruption dans la cour. » L’animal entre brusquement dans un lieu. On écrit donc « La chèvre a fait irruption dans la cour ». Dans le titre du journal, la lave sort du volcan. On rétablit « éruption volcanique ».",
     "Quelle phrase emploie correctement le nom ?",
     ["Le médecin observe une éruption cutanée.", "Une irruption de lave recouvre la route.", "Un chien fait éruption dans la salle."],
     "L’adjectif « cutanée » renvoie à la peau. L’apparition de boutons est une éruption. Le chien, lui, fait irruption.",
     "Complète par éruption ou irruption. Les supporters font … sur la pelouse.", "irruption",
     "La pelouse est le lieu où les supporters pénètrent brusquement. La locution est « faire irruption ».",
     "Une entrée brusque est une irruption. Pour le volcan et la peau, retiens éruption."),
    ("D03-P08-01", 1, "Cultural habits · Nuancer un compte rendu",
     "Présenter une différence de pratique en anglais sans généraliser au-delà des témoignages.",
     "Two partner classes discuss greetings. Six of ten respondents in class A wave. Two of ten in class B wave. Write one sentence for the school newsletter.",
     "Pour comparer, nomme la population observée. « Among those surveyed » limite la portée du constat. « Most » signifie plus de la moitié et « all » la totalité. « Whereas » met deux propositions en contraste. Une fréquence mesurée dans une classe ne permet pas d’attribuer une habitude à tout un pays.",
     "Six sur dix représentent une majorité, deux sur dix une minorité. On peut écrire « Among those surveyed, most pupils in class A wave, whereas only two in class B do. » Ici, do reprend wave et évite une répétition.",
     "Which headline fits the interviews?",
     ["Waving was more common among respondents in A than in B.", "Nobody in B waves.", "Every pupil in A waves."],
     "Six respondents in A and two in B wave. With equal sample sizes, the first proportion is higher. Neither group gave a unanimous answer.",
     "Choose most or all. Eight out of ten pupils agreed, so … of the ten agreed.", "most",
     "Eight exceeds half of ten. All would require ten positive answers.",
     "Précise qui a répondu, compare les proportions et réserve all aux réponses unanimes."),
    ("D01-P07-01", 2, "Mein Lieblingsfach · Décoder les noms composés",
     "Identifier le dernier nom d’un composé allemand pour choisir son article au nominatif singulier.",
     "Un correspondant écrit « Mein Lieblingsfach ist Deutsch ». Tu veux lui demander où trouver son livre d’allemand.",
     "Dans un nom composé, le dernier élément donne la catégorie de l’objet et son genre grammatical. Le premier précise le sens. Dans das Lieblingsfach, das Fach signifie la matière scolaire. Dans das Deutschbuch, das Buch indique que l’objet est un livre. Le composé s’écrit en un mot avec une majuscule initiale.",
     "Die Schule et der Hof donnent der Schulhof, la cour de l’école. La forme Schul- perd son e final. Pour retrouver l’article, pars de Hof. De même, on demande « Wo ist das Deutschbuch? » en s’appuyant sur das Buch.",
     "Quel groupe nominal est correct si le cahier se dit das Heft ?",
     ["das Matheheft", "die Matheheft", "der Matheheft"],
     "Le cahier de maths est un type de cahier. Heft, nom final neutre, impose das.",
     "Complète par der, die ou das au nominatif. Le plan se dit der Plan. Heute ist … Stundenplan neu.", "der",
     "Dans Stundenplan, emploi du temps, le genre masculin vient de Plan. On écrit donc « Heute ist der Stundenplan neu ».",
     "Lis le mot composé de droite à gauche pour identifier le nom principal, puis sa précision."),
    ("D10-P04-01", 3, "¿Dónde, cuándo o quién? Préparer une rencontre",
     "Demander en espagnol le lieu, le moment ou l’identité d’une personne à partir d’une réponse.",
     "El club organiza una reunión. Ana presenta el proyecto el viernes en la biblioteca. Hay que completar la invitación.",
     "Repère d’abord ce qui manque. ¿Dónde? demande le lieu, ¿cuándo? le moment et ¿quién? l’identité d’une personne. À l’écrit, conserve l’accent sur le mot interrogatif et encadre la question par les deux signes d’interrogation.",
     "Pour obtenir « En la biblioteca », demande « ¿Dónde es la reunión? ». On emploie ser pour le lieu d’un événement. Pour obtenir « Ana », demande « ¿Quién presenta el proyecto? ». Ici, quién est le sujet du verbe.",
     "Quelle question appelle la réponse « El viernes » ?",
     ["¿Cuándo es la reunión?", "¿Dónde es la reunión?", "¿Quién presenta el proyecto?"],
     "El viernes indique un jour. Cuándo porte sur le temps, tandis que dónde porte sur le lieu et quién sur la personne.",
     "Écris seulement le mot interrogatif accentué. ¿… presenta el proyecto? — Ana.", "Quién",
     "Ana désigne une personne. Au début de la question, on écrit Quién avec une majuscule et un accent sur le e.",
     "Associe dónde au lieu, cuándo au moment et quién à la personne."),
    ("D17-P05-02", 2, "Une croyance partagée suffit-elle à établir une vérité ?",
     "Distinguer un constat sur la religion d’une justification philosophique de la croyance en Dieu.",
     "Pendant un débat, un élève affirme que la présence de croyances religieuses dans de nombreuses sociétés démontre l’existence de Dieu. Un camarade tire la conclusion inverse de la diversité des religions.",
     "Une enquête décrit des pratiques et des convictions. Une démonstration établit une conclusion à partir de prémisses justifiées. Passer de la fréquence d’une croyance à la vérité de son objet suppose que toute opinion répandue soit vraie. Il faut examiner cette prémisse. La foi peut engager personnellement celui qui croit sans constituer une preuve contraignante pour tous.",
     "Les deux élèves vont trop loin. Une idée largement admise peut être révisée, comme l’idée d’une Terre immobile. Inversement, un désaccord sur une question ne prouve pas que toutes les réponses sont fausses. On peut donc étudier la diffusion et la diversité des religions tout en laissant ouverte la question de l’existence de Dieu.",
     "Que permet d’établir une enquête fiable sur les pratiques religieuses d’un groupe ?",
     ["La fréquence des pratiques déclarées dans le groupe.", "La vérité de la conviction majoritaire.", "La fausseté de toute conviction minoritaire."],
     "Une enquête recueille des déclarations. Pour conclure à la vérité ou à la fausseté de leur objet, il faudrait un argument supplémentaire.",
     "Choisis entre prémisse et conclusion. Dans « Beaucoup le pensent, donc cela est vrai », la proposition après donc est la …", "conclusion",
     "Le mot donc annonce ce que le locuteur veut établir. La popularité est ici la prémisse explicite et ne suffit pas à justifier la conclusion.",
     "Distingue ce que des personnes croient, leurs raisons de croire et ce qu’un argument permet effectivement de prouver."),
]
