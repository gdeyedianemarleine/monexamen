"""Cinq activités originales de troisième associées aux progressions ivoiriennes."""

import json
from pathlib import Path

from content.extension_dpfc import _build


def collection():
    path = Path(__file__).with_name("dpfc") / "progression.json"
    groups = {g["id"]: g for g in json.loads(path.read_text(encoding="utf8"))}
    return [_build(groups[key], *fields) for key, *fields in _ACTIVITIES]


_ACTIVITIES = [
    (
        "D15-P08-02", 1, "ONU • retrouver l’organe dans un compte rendu",
        "Distinguer l’Assemblée générale et le Conseil de sécurité à partir de leur composition.",
        "Le journal du collège prépare un dossier sur l’ONU. Une dépêche évoque quinze États réunis pour examiner une menace contre la paix.",
        "L’ONU naît en 1945 après la Seconde Guerre mondiale. À l’Assemblée générale, tous les États membres sont représentés et chacun dispose d’une voix. Le Conseil de sécurité assume la responsabilité principale du maintien de la paix et de la sécurité internationales. Il réunit cinq membres permanents et dix élus pour deux ans.",
        "Dans la dépêche, le nombre de sièges permet de reconnaître le Conseil de sécurité. Le thème de la paix seul ne suffirait pas car l’Assemblée générale en débat également.",
        "Quel indice désigne précisément l’Assemblée générale de l’ONU ?",
        ["Tous les États membres y ont chacun une voix", "Elle comprend cinq membres permanents et dix élus", "Elle débat de la paix"],
        "La représentation de tous les États membres distingue l’Assemblée. Les quinze sièges désignent le Conseil.",
        "Combien de sièges du Conseil de sécurité sont attribués par élection ? Réponds en chiffres.",
        "10", "Sur quinze sièges, cinq sont permanents. Il reste dix sièges électifs.",
        "Pour identifier un organe, croise sa mission avec la composition indiquée dans le document.",
    ),
    (
        "D05-P09-01", 0, "Une mini-entreprise de carnets recyclés",
        "Évaluer si les ventes prévues couvrent les dépenses d’un projet collectif.",
        "Un club veut financer un jardin scolaire en vendant des carnets. Avant d’engager une dépense, il interroge les acheteurs possibles.",
        "Un projet précise le besoin, les clients, les moyens et les responsabilités. Prépare ensuite un budget. Les recettes prévues correspondent aux quantités vendues multipliées par le prix unitaire. Retire toutes les dépenses pour estimer le résultat. Un sondage aide à prévoir les ventes sans les garantir.",
        "Pour fabriquer 20 carnets, le club prévoit 3 000 F CFA de fournitures et 1 000 F de transport. Si les 20 sont vendus à 250 F, il reçoit 5 000 F et dégage 1 000 F.",
        "Si le club ne vend que 12 carnets, avec les mêmes dépenses et le même prix, quel est le bilan des encaissements et décaissements ?",
        ["Il manque 1 000 F", "Il reste 3 000 F de bénéfice", "Les dépenses sont exactement couvertes"],
        "Les ventes apportent 12 × 250 = 3 000 F. Le club a dépensé 4 000 F pour le lot entier.",
        "Combien de carnets à 250 F faut-il vendre pour récupérer exactement les 4 000 F dépensés ?",
        "16", "4 000 ÷ 250 = 16. Les ventes suivantes apporteront un excédent si aucune autre dépense ne survient.",
        "Compare les ventes réalistes aux dépenses du projet entier avant de décider.",
    ),
    (
        "D08-P10-01", 1, "Triple saut • décoder les empreintes",
        "Reconnaître l’enchaînement des appuis du triple saut sur un schéma.",
        "Sur une fiche d’observation, D désigne le pied droit et G le pied gauche. La première lettre indique le pied d’appel. On note ensuite les deux contacts avant le sable.",
        "Au triple saut, le cloche-pied ramène sur le pied d’appel. La foulée bondissante amène sur le pied opposé. Le dernier saut mène à la fosse. Les trois lettres de la fiche décrivent donc l’appel et les deux appuis intermédiaires. La réception dans le sable est indiquée séparément.",
        "Pour un appel gauche, la fiche indique G, G, D, puis sable. Le premier contact reste à gauche et le second passe à droite.",
        "Quelle fiche respecte cet ordre pour un appel droit ?",
        ["D, D, G, sable", "D, G, D, sable", "D, D, D, sable"],
        "Le cloche-pied conserve D. La foulée suivante change l’appui en G avant le dernier saut.",
        "Complète G, G, …, sable avec une seule lettre.",
        "D", "Après le cloche-pied gauche, le pied droit reçoit la foulée bondissante.",
        "Sur la fiche, les deux premières lettres sont identiques et la troisième change. La pratique nécessite un encadrement.",
    ),
    (
        "D04-P13-01", 1, "Peindre le rythme du marché par l’abstraction",
        "Traduire une sensation par un choix de formes, de couleurs et d’intervalles.",
        "Pour évoquer le marché de Bouaké, une élève veut montrer le passage du calme à l’agitation en utilisant uniquement des bandes colorées.",
        "Au début du XXe siècle, des artistes explorent l’abstraction. Formes, lignes et couleurs peuvent organiser une œuvre sans représenter d’objet reconnaissable. La répétition crée un rythme visuel. L’intervalle est l’espace entre deux formes. En le modifiant progressivement, on peut suggérer un changement de cadence.",
        "Sur une bande de papier, dessine quatre traits verticaux de même épaisseur. Laisse successivement 4 cm, 2 cm puis 1 cm entre eux. De gauche à droite, la répétition se resserre et peut évoquer une accélération.",
        "Quelle modification permet de tester uniquement l’effet de l’espacement des traits ?",
        ["Garder les traits identiques et réduire les intervalles", "Changer à la fois leur couleur et leur taille", "Ajouter un portrait entre les traits"],
        "Avec les mêmes formes et les mêmes couleurs, la comparaison permet d’observer l’effet propre de l’écartement.",
        "Combien d’intervalles séparent cinq traits parallèles successifs, sans compter les marges ?",
        "4", "On compte les espaces entre deux voisins. Cinq traits délimitent quatre intervalles.",
        "Une composition abstraite peut suggérer un mouvement par les relations entre ses formes. Justifie ton interprétation par ce que tu vois.",
    ),
    (
        "D06-P06-01", 2, "Ré mineur harmonique • entendre la note sensible",
        "Retrouver le septième degré de la gamme de ré mineur harmonique.",
        "Au clavier, deux élèves finissent une phrase sur do puis ré, ou sur do dièse puis ré. Quelle fin fait entendre une sensible qui rejoint la tonique ?",
        "La gamme de ré mineur naturel se lit ré, mi, fa, sol, la, si bémol, do, ré. En mineur harmonique, on élève le septième degré d’un demi-ton. Le do devient do dièse. Ce dernier se trouve un demi-ton sous le ré final et joue le rôle de sensible.",
        "Sur un clavier, entre do et ré se trouve une touche noire. Joue do puis ré, puis cette touche noire et ré. Le second trajet, do dièse vers ré, est plus court d’un demi-ton.",
        "Quelle succession termine la gamme ascendante de ré mineur harmonique ?",
        ["La, si bémol, do dièse, ré", "La, si bémol, do, ré", "La, si, do dièse, ré"],
        "Le si reste bémol. Seul le septième degré de la gamme mineure naturelle est élevé.",
        "Combien de demi-tons séparent le do dièse du ré immédiatement supérieur ? Réponds en chiffres.",
        "1", "Ces deux touches sont voisines. Le do naturel serait à deux demi-tons du ré.",
        "En ré mineur harmonique, le do dièse est la sensible et le ré la tonique.",
    ),
]
