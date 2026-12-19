"""Six études de cas originales à données fictives, pour révision par série."""

from tech_lessons import lesson


PHYSICS = "https://openstax.org/books/college-physics-2e/pages/"
ECONOMICS = "https://openstax.org/books/principles-economics-3e/pages/"


def collection():
    cases = [
        lesson(
            "B", "Économie",
            "Une teinturerie doit-elle traiter ses rejets ?",
            "Comparer deux décisions en intégrant les coûts supportés par les riverains.",
            ECONOMICS + "12-1-the-economics-of-pollution",
            "Dans une étude fictive à Bouaké, une teinturerie vend 100 lots de tissu par semaine à 8 000 F CFA chacun. "
            "Produire un lot lui coûte 6 000 F. En aval, les habitants dépensent ensemble 150 000 F supplémentaires par semaine pour purifier l’eau. "
            "Un traitement en atelier coûterait 90 000 F par semaine et ramènerait les dépenses supplémentaires des habitants à 20 000 F.",
            "Une externalité négative est un dommage imposé à un tiers que le producteur ne prend pas directement en charge. "
            "Dresse deux comptes séparés. Pour la teinturerie, retranche des recettes les dépenses qu’elle paie. "
            "Pour comparer les solutions à production identique, additionne les coûts réels supportés par l’atelier et les habitants. "
            "Cette comparaison ne chiffre que les effets indiqués et ne préjuge pas des obligations légales.",
            "Sans traitement, l’atelier dégage 800 000 − 600 000 = 200 000 F et le coût collectif est de 750 000 F. "
            "Avec traitement, l’atelier dégage 110 000 F et le coût collectif devient 600 000 + 90 000 + 20 000 = 710 000 F. "
            "La collectivité économise 40 000 F par semaine alors que l’atelier perd 90 000 F de résultat. Le décalage explique l’intérêt d’une action collective.",
            "Une autre installation coûte 75 000 F par semaine et évite 60 000 F de dommages hebdomadaires. À production identique, comment varie le coût collectif ?",
            ["Il augmente de 15 000 F", "Il baisse de 15 000 F", "Il baisse de 135 000 F"],
            "Le coût de traitement dépasse de 15 000 F la dépense évitée. Seuls les effets monétaires fournis sont comptés.",
            "Les dommages hebdomadaires passent de 150 000 à 20 000 F. Quel coût maximal de traitement, en F par semaine, laisse le coût collectif inchangé ? Écris un entier sans espace.",
            130000, "Le gain pour les riverains atteint 150 000 − 20 000 = 130 000 F. Au même montant de traitement, le gain collectif net est nul.",
            "Comparer deux solutions exige de préciser qui paie et quels dommages sont réellement évités.",
        ),
        lesson(
            "F", "Technologie",
            "Deux machines font-elles deux fois plus de bruit ?",
            "Combiner des niveaux sonores de sources indépendantes et interpréter une mesure d’atelier.",
            PHYSICS + "17-3-sound-intensity-and-sound-level",
            "Au même poste d’observation, chaque machine d’un atelier produit séparément un niveau d’intensité sonore de 76 dB. "
            "Les deux sources sont indépendantes et le bruit de fond est négligeable. On souhaite prévoir l’indication quand elles fonctionnent ensemble.",
            "Le niveau L = 10 log₁₀(I/I₀) s’exprime en décibels avec I₀ = 10⁻¹² W/m². "
            "Pour des sources indépendantes, les intensités moyennes reçues s’ajoutent. "
            "Avec n contributions identiques, I est multipliée par n, donc le niveau augmente de 10 log₁₀(n). "
            "Un niveau instantané isolé ne suffit pas à évaluer l’exposition quotidienne.",
            "Deux contributions de 76 dB donnent 76 + 10 log₁₀(2) ≈ 79,01 dB. "
            "Si l’une des machines est arrêtée, le niveau revient à 76 dB. Pour quatre contributions identiques, le niveau serait 76 + 6,02 ≈ 82 dB. "
            "Chaque doublement d’intensité ajoute environ 3 dB.",
            "Deux sources indépendantes donnent chacune 70 dB au poste. Quel niveau total prévoit-on au décibel près ?",
            ["73 dB", "140 dB", "70 dB"],
            "Le facteur deux s’applique à l’intensité. Le niveau augmente de 10 log₁₀(2), soit environ 3 dB.",
            "Dix sources indépendantes produisent chacune 65 dB au même poste. Quel est le niveau total en dB, sans unité ?",
            75, "10 log₁₀(10) = 10 dB. Le niveau total vaut donc 65 + 10 = 75 dB.",
            "Le décibel est une unité logarithmique. Reviens aux intensités pour additionner des contributions différentes.",
        ),
        lesson(
            "F1", "Mécanique",
            "Un volant peut-il alimenter une presse pendant un cycle ?",
            "Déterminer l’énergie de rotation disponible entre deux vitesses imposées.",
            PHYSICS + "10-4-rotational-kinetic-energy-work-and-energy-revisited",
            "Un modèle de presse utilise un volant de moment d’inertie J = 0,8 kg·m². "
            "Au départ, il tourne à 120 rad/s. Pour assurer le cycle suivant, sa vitesse ne doit pas descendre sous 100 rad/s. "
            "Une opération exige 1 500 J utiles. Le rendement de transmission est de 80 %.",
            "Pour un solide en rotation autour d’un axe fixe, l’énergie cinétique vaut E = ½Jω². "
            "Entre une vitesse initiale ω₁ et une limite basse ω₂, seule la différence ½J(ω₁² − ω₂²) est disponible. "
            "Multiplie-la par le rendement pour obtenir l’énergie utile. Ce bilan énergétique ne garantit pas que le couple demandé soit disponible à chaque instant.",
            "Au départ, E₁ = 0,4 × 120² = 5 760 J. À la limite, E₂ = 0,4 × 100² = 4 000 J. "
            "Le volant peut céder 1 760 J et la presse en reçoit au mieux 0,80 × 1 760 = 1 408 J. "
            "Il manque donc 92 J. Le volant seul ne suffit pas dans les conditions imposées.",
            "Un volant peut céder 2 000 J avec un rendement de transmission de 75 %. Quelle demande utile peut-il satisfaire d’après ce seul bilan ?",
            ["1 450 J", "1 550 J", "2 000 J"],
            "L’énergie utile maximale vaut 2 000 × 0,75 = 1 500 J. Seule la demande de 1 450 J respecte la limite de 1 500 J.",
            "Un volant de moment d’inertie 2 kg·m² ralentit de 50 à 40 rad/s. Combien de joules cède-t-il avant les pertes ? Écris un entier.",
            900, "½ × 2 × (50² − 40²) = 2 500 − 1 600 = 900 J. Soustraire les vitesses avant de les élever au carré donnerait un autre résultat.",
            "Distingue la réserve totale, la part libérable dans la plage de vitesse et la part utile après transmission.",
        ),
        lesson(
            "F2", "Électronique",
            "Étalonner un capteur à effet Hall",
            "Déduire la sensibilité, le décalage de zéro et le signe d’un champ magnétique.",
            PHYSICS + "22-6-the-hall-effect",
            "Un capteur linéaire alimenté en continu fournit 2,10 V pour un champ de −20 mT et 2,90 V pour +20 mT. "
            "Sur une maquette de positionnement, la sortie tombe à 2,20 V. Il faut déterminer le champ signé.",
            "Un champ perpendiculaire au déplacement des porteurs de charge produit une tension transversale par effet Hall. "
            "Dans la plage linéaire du module conditionné, on modélise la sortie par U = U₀ + SB. "
            "La pente S est la différence des tensions divisée par celle des champs. "
            "La tension à champ nul U₀ comprend le décalage du module. L’orientation positive est fixée lors de l’étalonnage.",
            "S = (2,90 − 2,10) / (20 − (−20)) = 0,020 V/mT. Par symétrie, U₀ = (2,90 + 2,10) / 2 = 2,50 V. "
            "Pour U = 2,20 V, B = (2,20 − 2,50) / 0,020 = −15 mT. Cette valeur se trouve dans la plage étalonnée.",
            "Un capteur linéaire de sensibilité positive donne 1,65 V à champ nul. Quelle conclusion tirer de 1,40 V dans sa plage étalonnée ?",
            ["Le champ signé est négatif", "Le champ signé est positif", "Le champ est nécessairement nul"],
            "La différence 1,40 − 1,65 est négative. En la divisant par une sensibilité positive, on conserve le signe.",
            "Un module vérifie U = 2,50 + 0,020 B, avec U en V et B en mT. Il indique 2,80 V. Quelle valeur de B en mT faut-il retenir, sans unité ?",
            15, "Le signal utile vaut 2,80 − 2,50 = 0,30 V. Diviser par 0,020 V/mT donne 15 mT.",
            "Retire la tension de zéro avant de diviser par la sensibilité. Contrôle le signe et les limites de l’étalonnage.",
        ),
        lesson(
            "F3", "Électrotechnique",
            "Récupérer une partie de l’énergie d’une bobine",
            "Calculer l’énergie magnétique libérée par une baisse de courant et établir un bilan par cycle.",
            PHYSICS + "23-9-inductance",
            "Un actionneur simulé contient une bobine linéaire de 80 mH. À chaque cycle, son courant descend de 3 A à 1 A. "
            "Un système de récupération restitue 60 % de l’énergie libérée. Le cycle se répète cinq fois par seconde.",
            "Dans une inductance constante L, l’énergie magnétique vaut E = ½LI². Convertis les millihenrys en henrys. "
            "Si le courant final reste non nul, une partie de l’énergie demeure stockée. "
            "La récupération par cycle vaut η(E₁ − E₂). Pour des cycles identiques, multiplie cette énergie par la fréquence pour obtenir une puissance moyenne.",
            "Avec L = 0,080 H, E₁ = 0,040 × 9 = 0,36 J et E₂ = 0,040 × 1 = 0,04 J. "
            "Le circuit récupère 0,60 × 0,32 = 0,192 J par cycle. À cinq cycles par seconde, cela représente 0,96 W en moyenne. "
            "L’alimentation doit encore rétablir le courant initial à chaque cycle.",
            "Une bobine linéaire passe de 4 A à 2 A. Quelle fraction de son énergie magnétique initiale reste stockée ?",
            ["Un quart", "La moitié", "Trois quarts"],
            "Le rapport des énergies est (2 / 4)² = 1/4. Les trois quarts correspondent à l’énergie libérée.",
            "Une bobine de 100 mH passe de 4 A à 0 A. La moitié de l’énergie libérée est récupérée. Combien de mJ sont récupérés par cycle ?",
            400, "½ × 0,100 × 4² = 0,80 J. La moitié représente 0,40 J, soit 400 mJ.",
            "L’énergie libérée se calcule entre deux états. Le rendement puis la fréquence permettent de passer à la puissance récupérée.",
        ),
        lesson(
            "F4", "Génie civil",
            "Une cuve enterrée vide peut-elle se soulever ?",
            "Comparer le poids d’une cuve et la poussée de l’eau pour repérer un risque de soulèvement.",
            PHYSICS + "11-7-archimedes-principle",
            "Après une pluie, une cuve étanche de volume extérieur 3 m³ est entièrement sous la nappe. "
            "Sa masse vide est de 1 800 kg. Dans le modèle, l’eau atteint aussi la face inférieure. "
            "On néglige le sol de couverture, les frottements et les ancrages. Prends ρ = 1 000 kg/m³ et g = 10 N/kg.",
            "La résultante des pressions de l’eau sur un volume fermé immergé est une poussée verticale ascendante égale au poids de l’eau déplacée. "
            "Le volume extérieur immergé intervient, même lorsque la cuve est vide. "
            "Compare ρgV et mg. Une résultante ascendante signale un risque dans ce modèle. Le calcul ne dimensionne ni une fondation ni un ancrage.",
            "L’eau déplacée a une masse de 1 000 × 3 = 3 000 kg. La poussée atteint 30 kN. Le poids vide vaut 18 kN. "
            "La différence de 12 kN vers le haut signale un risque de soulèvement. Ajouter 1 200 kg donnerait seulement l’équilibre idéal, sans marge de sécurité.",
            "Une cuve étanche reste entièrement immergée à volume extérieur constant. Si on la remplit partiellement, que devient la poussée de l’eau extérieure ?",
            ["Elle reste constante", "Elle augmente avec la masse intérieure", "Elle disparaît"],
            "Le volume extérieur déplacé reste identique. Le contenu supplémentaire augmente le poids de l’ensemble.",
            "Une cuve de 2 m³ extérieurs, entièrement immergée dans l’eau de masse volumique 1 000 kg/m³, pèse 14 kN. Avec g = 10 N/kg, donne l’excès de poussée sur le poids en kN, sans unité.",
            6, "La poussée vaut 1 000 × 10 × 2 = 20 000 N, soit 20 kN. L’excès est de 20 − 14 = 6 kN vers le haut.",
            "Pour un ouvrage réel, une étude géotechnique et structurelle doit compléter ce bilan simplifié.",
        ),
    ]
    cases[1]["ref"]["scope"] = "BAC F · Appui transversal"
    cases[1]["content"]["source"] = "BAC F · Appui transversal · OpenStax, College Physics 2e"
    return cases
