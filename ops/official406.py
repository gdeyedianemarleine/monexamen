"""Rapprochements vérifiés dans des modules publics de formation du secondaire technique.

« direct » qualifie la compétence figurant dans un programme reproduit dans le
module. Ce statut n'établit ni la validité pour une session, ni un visa de cours.
Les prérequis n'attribuent jamais une série de terminale à une page de seconde.
"""
from hashlib import sha256
from pathlib import Path
from urllib.request import urlopen

from approvals import digest
from .reinforcement import TARGETS

_BASE = 'https://dpfc-ci.net/wp-content/uploads/dpfc_fichiers/2020-2021/technique/'
SOURCES = {
    'B': (_BASE + 'juillet/Module%20de%20Fomration_ECONOMIE.pdf', 89,
          '32d13eba9a93533dbccb6e52210716d73826f161a371a9178597ae4e2c65f150'),
    'G1': (_BASE + 'juillet/Modules%20de%20formation_TAB.pdf', 62,
           '4167696ba46e5b1b6b94c3dcc6d2adac179e3ded15fca943080731f7105b1acc'),
    'G2': (_BASE + 'Modules%20de%20Formation_Finance%20Comptabilit%C3%A9.pdf', 85,
           '535034eb420b6c7acbf461442d9f58cad8f67103a4dc7895167945bace0ea89a'),
}

# D = habileté directe, P = sous-compétence ou application partielle,
# R = prérequis ou exemple sans preuve pour la classe de terminale concernée.
_RULES = {
    '1ccfa7588e8ac0baa9e23b484d79f665': ('B', 'R', (9, 12),
        'Seconde AB. Le budget familial est étudié. Le coût d’opportunité est un prolongement.'),
    'e0888acfab82e2b16ca17efbd1b80c75': ('B', 'R', (15, 19),
        'Première B. Loi de l’offre et de la demande et fixation du prix.'),
    'a2b671d4562716de7ba452bf3db7a493': ('B', 'R', (15, 19),
        'Première B. Régulation du marché. Le déplacement graphique de l’offre est une application.'),
    '598b7c31c5200d98fdeffb4d58824fa0': ('B', 'R', (9, 12),
        'Seconde AB. Calcul de l’élasticité-prix. La méthode du point milieu reste à vérifier.'),
    '93eced803b4597d2ea9d592567e7555f': ('B', 'R', (15, 16),
        'Première B. Travail et mesure de la production. La distinction moyenne et marginale est un approfondissement.'),
    'b94b750db5c8548035fb219305c0ee67': ('B', 'R', (15, 16),
        'Première B. Coûts fixes, variables et moyens. Le seuil de rentabilité prolonge ce chapitre.'),
    'a6c8a7c147d4a52cc16b685eb22b2ae3': ('B', 'R', (15, 16, 17),
        'Première B. Valeur ajoutée et agrégats selon l’optique de la production, dont le PIB.'),
    '6e7d45ad240f07286fdfcd02f28e0cf7': ('B', 'D', (21,),
        'Terminale B. Mesurer la croissance économique en distinguant variation en volume et variation des prix.'),
    '80b76992b7aa75488fd83166fa3b6a9b': ('B', 'P', (21, 24),
        'Terminale B. Le chômage et le marché du travail sont explicites. Les dénominateurs des deux taux ne sont pas détaillés.'),
    '86e4537ed78c09ebae77ff023721349a': ('B', 'P', (21, 24),
        'Terminale B. Le chapitre sur l’inflation en donne la définition, les causes et les conséquences. Le calcul à panier fixe est une application.'),
    '54c67975ac5bb3aa5844ea51dfd17bf4': ('B', 'R', (15, 19),
        'Première B. Déficit budgétaire et emprunts de l’État. La variation du stock de dette est une application.'),
    '9b8c6af1a8a48751b0a4ba32978ba820': ('B', 'R', (9,),
        'Seconde AB. Classification des biens individuels et collectifs. Le passager clandestin va au-delà de cet intitulé.'),
    '0e1ef9b1f73b2e1a15294cb704c55ca7': ('B', 'P', (21,),
        'Terminale B. Nuisances sociales et environnementales de la croissance. Le calcul du coût externe est une transposition à une entreprise.'),
    'a4091b26268124adbc7b49b247f591e5': ('G1', 'D', (24, 25),
        'Terminale G1. Exprimer une demande opérationnelle dans un courrier professionnel.'),
    '588eb4ebb4e25b5b1a7941532d6adef5': ('G1', 'D', (21, 24),
        'Terminale G1. Diffuser une information et transmettre un message sous une forme adaptée au destinataire.'),
    '6ff70ecd8a24da4f52a11da4d54b40fb': ('G1', 'D', (21, 24),
        'Terminale G1. Choisir les moyens de transmission et les outils de communication.'),
    'd22c8b581cc0b24b3fd75fe48167054d': ('G1', 'P', (21, 22),
        'Terminale G1. Recherche documentaire et contrôle de qualité. Les critères de fiabilité sont une application.'),
    'cc913383954c4dbef8969e4a256f34c4': ('G1', 'D', (21, 22),
        'Terminale G1. Concevoir un document de suivi qui facilite la consultation des informations.'),
    'f6614e40beb34fdcaf9646b852f34be4': ('G1', 'P', (21, 24, 25),
        'Terminale G1. Transmission et correspondance professionnelle. Les pièces jointes de courriel ne sont pas citées.'),
    'd0183de6887b5886664594d14a080c89': ('G1', 'D', (24, 25),
        'Terminale G1. Rédaction et mise en forme du courrier externe de réponse.'),
    'e1f8b625db3b707482fe91c9e863d33e': ('G1', 'D', (19, 24, 25),
        'Terminale G1. Rédaction du courrier interne. La note de service est nommée en première et reprise dans le cadre de la consolidation des acquis.'),
    'bec5b9b048acce6c56c28ca12e0b9d3f': ('G1', 'P', (21, 22),
        'Terminale G1. Production et analyse de documents. La distinction entre constat et recommandation reste à confirmer pour le rapport.'),
    'bce214b0de4c6d1a99183ea618f9ba22': ('G1', 'D', (24, 25),
        'Terminale G1. Rédiger le courrier externe de réclamation à partir de pièces commerciales.'),
    '6b49a8849c1c8c67c853300b398a7e4e': ('G1', 'D', (24, 25),
        'Terminale G1. Rédiger une réponse externe et adapter son expression au destinataire.'),
    '3dd41f3bcb5c2f931a3ce48944d71d6d': ('G1', 'P', (21, 22, 24),
        'Terminale G1. Planification du travail et restitution fidèle des messages. Le suivi des décisions de réunion est une application.'),
    '78780a6adce47eb1318e833183ed92a0': ('G1', 'P', (21, 22, 24),
        'Terminale G1. Analyse de contenu et restitution fidèle. La synthèse de deux sources n’est pas détaillée.'),
    'fc4b0a3a1cc89813a015a391790bcf2d': ('G1', 'P', (21, 22),
        'Terminale G1. Planning et analyse des coûts administratifs. L’argumentation commerciale prolonge ces acquis.'),
    '93d2206cd82ccce623d2d272d3cc20db': ('G1', 'P', (24, 25),
        'Terminale G1. Traitement de texte et rédaction de courrier externe. La fusion automatique de champs n’est pas spécifiée.'),
    'c3a6bcf8206d7df867b7042c4a32c8c8': ('G2', 'R', (38, 39),
        'La rubrique informatique « Tle B, Tles G » cite les références relatives et absolues. Elle ne précise ni G1 ni la référence mixte.'),
    '2676f64b6ec4c144432c74772b33d2d0': ('G1', 'P', (21, 22),
        'Terminale G1. Saisie et contrôle de qualité des documents administratifs. Les règles de validation dans le tableur ne sont pas précisées.'),
    'fbda0a6c752b293e8579374eeb430ead': ('G1', 'P', (21, 22),
        'Terminale G1. Recherche et consultation de données. Le filtrage à deux critères est une application.'),
    '17980ae09a37b671320dade4e4169d97': ('G2', 'P', (29, 31, 85),
        'Terminale G2. États financiers SYSCOHADA. L’égalité du bilan est un acquis de seconde mobilisé pour calculer les capitaux propres.'),
    'c7104b92e1c5752db99755bed7b1fb30': ('G2', 'D', (29, 31),
        'Terminale G2. Comptabilisation des opérations courantes, avec réemploi de la partie double étudiée en seconde.'),
    'b25a4f5aa0945e0db169ce7303d24680': ('G2', 'R', (30,),
        'Première G2. Journal, grand livre et balance figurent en révision.'),
    '1542453f9ea7604630e52e5e5370abe1': ('G2', 'P', (29, 31, 85),
        'Terminale G2. États financiers SYSCOHADA. Le calcul du résultat reprend les bases de seconde, sans établir tout le compte de résultat.'),
    '7b6b7934b6c9797779847498e1ef8200': ('G2', 'D', (31,),
        'Terminale G2. Régularisations des charges et des produits, appliquées ici aux assurances payées d’avance.'),
    'df9e29e0e80b9f82f5e314229a5aa7ae': ('G2', 'P', (30, 31, 85),
        'Terminale G2. États financiers et exercice de formation sur les soldes intermédiaires de gestion. La marge commerciale en est un aspect.'),
    '6888c77b1e44d68c679a079652c1fe9c': ('G2', 'R', (30,),
        'Première G2. Grand livre et balance. Le contrôle des comptes auxiliaires n’est pas nommé.'),
    '36edf06275cfda53d679a01be55c73ac': ('G2', 'P', (31,),
        'Terminale G2. Le contrôle des espèces appuie la comptabilisation des opérations courantes. La procédure de petite caisse reste à confirmer.'),
    'df47ddd26404286bda20fbb3f2325a5f': ('G2', 'D', (31,),
        'Terminale G2. État de rapprochement bancaire, chapitre 5 du thème de comptabilité générale.'),
    '7e059692dfd9f7e0a942a84f07eb7f82': ('G2', 'R', (30,),
        'Première G2. Valorisation des stocks. La page ne prescrit pas la méthode PEPS.'),
    'e0ae1c0a99bc369836f2a44b09a8205a': ('G2', 'D', (31,),
        'Terminale G2. Amortissement des immobilisations. La méthode linéaire fournit un cas d’application.'),
    'b225a8fb20541cf5b9d5d764f0dfbdbd': ('G2', 'P', (3, 31),
        'Terminale G2. États financiers. L’analyse financière est citée en didactique, sans exigence explicite du ratio de liquidité générale.'),
    'c2acd8d604f2fc562097eecb8b82cdea': ('G2', 'R', (3, 30),
        'Gestion des stocks et valorisation en première G2. La rotation des stocks n’est pas spécifiée.'),
    'ed9470460b77879cb7a413f7ecde9d7d': ('G2', 'P', (31, 33),
        'Terminale G2. Coût de l’investissement et immobilisations. La ventilation des frais de mise en service appelle un contrôle SYSCOHADA.'),
    'f7dd068d8be956fd6b7b51f2b360ceb3': ('G2', 'D', (31, 33),
        'Terminale G2. Régularisations de charges et révision des intérêts simples appliquées à la clôture de l’exercice.'),
    '744fb0cac6baa66506d33a672f4eba61': ('G2', 'R', (30,),
        'Première G2. Coûts complets et hiérarchie des coûts pour calculer le coût de production.'),
    '56a2160e0fb3c3bdd4e9b696fd25d11e': ('G2', 'R', (30,),
        'Première G2. Calcul des coûts complets. La décomposition des écarts prix et quantité reste à établir.'),
    'e2f0e1de5a5fac1c9fd9673b61363456': ('G2', 'R', (30,),
        'Première G2. Calcul des coûts particuliers. La décision sur commande supplémentaire reste à établir.'),
    '582607fe0f15c1b6d9ad44676f5feac2': ('G1', 'D', (21, 22),
        'Terminale G1. Mesure et contrôle des temps, planning des travaux administratifs.'),
    '883b681379d3d6dcd620320bcab72410': ('G1', 'P', (21, 22),
        'Terminale G1. Contrôle de qualité du travail administratif. Application au dédoublonnage des contacts.'),
    '8becdcb3bab8c2d6f9a4556822e49103': ('G2', 'P', (29, 31, 85),
        'Terminale G2. Opérations courantes. Le calcul de remise est proposé aux enseignants p. 85, sans être un chapitre propre à la terminale.'),
    'eb7ccdaaea59ece25ed49622dc784016': ('G2', 'P', (29, 31),
        'Terminale G2. Suivi des opérations courantes à partir du solde d’un compte étudié en seconde. La caisse n’est pas traitée séparément.'),
}


def enrich(row, ref):
    """Utiliser seulement les versions et les séries de la relecture initiale."""
    key = row.get('id')
    rule, target = _RULES.get(key), TARGETS.get(key)
    if not rule or not target or ref.get('status') != 'non_repere' or ref.get('urls'):
        return ref
    doc = row.get('content', {})
    if (target[0] != 'non_repere' or row.get('series') != target[3]
            or doc.get('level') != 'BAC' or digest(doc) != target[1]):
        return ref
    source, match, pages, detail = rule
    if match != 'R' and target[3] != [source]:
        return ref
    return dict(status='direct' if match == 'D' else 'partiel',
                topic='Module de formation DPFC, programme historique. ' + detail,
                tracks=[] if match == 'R' else [source],
                urls=[f'{SOURCES[source][0]}#page={p}' for p in pages])


def verify_pdfs(folder=None):
    found = {}
    for code, (url, pages, expected) in SOURCES.items():
        if folder is None:
            with urlopen(url, timeout=40) as response:
                data = response.read(32 * 1024 * 1024)
        else:
            data = (Path(folder) / f'{code}.pdf').read_bytes()
        if sha256(data).hexdigest() != expected:
            raise ValueError(f'Module {code} modifié, vérifier les citations.')
        import fitz
        with fitz.open(stream=data, filetype='pdf') as pdf:
            if len(pdf) != pages:
                raise ValueError(f'Pagination du module {code} modifiée.')
            found[code] = len(pdf)
    return found
