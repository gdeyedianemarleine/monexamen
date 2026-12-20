"""Correct three BEPC workshops without losing their source or progress keys."""
from .workshops import block

# Matching a source as well as a title matters. The same synthetic numerical
# parameter can occur in an unrelated text with a different fingerprint.
_CASES = {
    # Oxydation des corps purs simples, p. 2, activités 2–4.
    '635e1aba64698dc22ec74e829ed5ef98c7e2422b64c5b94bb96cd0c56468e595': (
        '1ebfd68d70b89aad26a98f76b9869c16', 'Physique-Chimie', 'Bobine · inductance de 5 mH',
        'Suivre les atomes d’oxygène · la combustion du fer',
        'La combustion du fer dans le dioxygène peut former un oxyde magnétique de formule Fe₃O₄. '
        'Chaque unité de cet oxyde contient trois atomes de fer et quatre atomes d’oxygène.',
        'Combien de molécules de dioxygène apportent quatre atomes d’oxygène ?',
        'Deux molécules O₂ apportent 2 × 2 = 4 atomes d’oxygène.',
        'Quelle équation conserve le nombre d’atomes de chaque élément ?',
        ('Fe + 2 O₂ → Fe₃O₄', '3 Fe + 2 O₂ → Fe₃O₄', '3 Fe + 4 O₂ → Fe₃O₄'), 1,
        'Il faut trois atomes de fer à gauche. Deux molécules O₂ fournissent les quatre atomes '
        'd’oxygène attendus. Avec 4 O₂, on en aurait huit.',
        'Pour former deux unités de Fe₃O₄, combien d’atomes de fer faut-il au total ?', '6',
        'Chaque unité contient trois atomes de fer. En doublant tous les coefficients, '
        'on obtient 6 Fe + 4 O₂ → 2 Fe₃O₄.',
        'Pour équilibrer une équation, change les coefficients devant les formules. '
        'Modifier un indice changerait la nature du corps représenté.'),
    # Devoir 1, UP Ouest, p. 2, exercice 2. Valeurs lues sur les deux dynamomètres.
    '257a67ff3a83ddd2e45396f3865d100a3ba7632f383dd2f2ad41449e36c4e9bf': (
        '1fd0be3ed42da46a1418511a5a9fae85', 'Physique-Chimie', 'Bobine · inductance de 88 mH',
        'Pourquoi un objet flotte-t-il ? · un solide suspendu dans l’eau',
        'Un dynamomètre indique 5,4 N pour un solide au repos dans l’air. Entièrement plongé '
        'dans l’eau sans toucher le fond, le même solide reste suspendu et l’appareil indique 3,4 N. '
        'On néglige la poussée de l’air.',
        'Pourquoi l’indication du dynamomètre diminue-t-elle ?',
        'L’eau exerce sur le solide une poussée vers le haut. Le fil supporte donc une partie '
        'seulement du poids. La masse du solide reste la même.',
        'Quelle est la valeur de la poussée d’Archimède exercée sur ce solide ?',
        ('8,8 N', '3,4 N', '2 N'), 2,
        'À l’équilibre, la tension et la poussée compensent le poids. La poussée vaut donc '
        '5,4 − 3,4 = 2 N. La valeur de 3,4 N correspond à la tension du fil.',
        'Avec g = 10 N/kg, quelle masse d’eau déplacée en grammes a un poids de 2 N ?', '200',
        'La poussée est égale au poids de l’eau déplacée. Sa masse vaut 2 ÷ 10 = 0,2 kg, '
        'soit 0,2 × 1 000 = 200 g.',
        'La différence entre poids et poids apparent mesure la poussée. Si on coupe le fil ici, '
        'le solide commence à descendre car son poids dépasse la poussée.'),
    # Fiches de troisième, calcul littéral, p. 2. Les dimensions illustratives
    # sont précisées ici pour rendre le problème indépendant de la figure.
    'd8191b29c19c19a46edfe2340a7974c4a329fde9bce8d72ad15763d17eea8501': (
        'baeb471efc76486869b99f8a92c05a58', 'Mathématiques', 'Limite · la fonction 3 + 1/x',
        'Développer ou factoriser une expression · les stands de la kermesse',
        'La cour carrée de la kermesse a un côté de x mètres, avec x supérieur à 6. À chacun '
        'des quatre coins, un stand occupe un triangle rectangle dont les deux côtés de l’angle '
        'droit mesurent 3 m. Le reste de la cour est réservé aux jeux.',
        'Comment calculer l’aire d’un stand ?',
        'Le triangle occupe la moitié d’un carré de 3 m de côté. Son aire est 3 × 3 ÷ 2 = 4,5 m².',
        'Quelle expression donne l’aire réservée aux jeux, en m² ?',
        ('x² − 18', 'x² − 36', '(x − 6)²'), 0,
        'Les quatre stands occupent 4 × 4,5 = 18 m². On retire cette aire de x². '
        'Soustraire 36 m² reviendrait à enlever quatre carrés entiers.',
        'Si la cour mesure 12 m de côté, combien de m² restent pour les jeux ?', '126',
        'Remplace x par 12 dans x² − 18. On calcule d’abord 12² = 144, puis 144 − 18 = 126 m².',
        'Pour écrire une différence d’aires, calcule chaque aire avant de soustraire. '
        'Vérifie le résultat en additionnant les aires des stands et des jeux.'),
}


def _replace(row, case):
    _, subject, old, title, intro, question, back, prompt, options, pos, reason, gap, answer, why, summary = case
    doc = row['content']
    if (doc['level'], doc['subject'], doc['title']) != ('BEPC', subject, old):
        return row
    blocks = [block('text', intro), block('card', question, answer=back),
              block('choice', prompt, options=list(options), answer=pos, feedback=reason),
              block('gap', gap, answer=answer, feedback=why), block('summary', summary)]
    return dict(row, version=row['version'] + 1,
                content=dict(doc, title=title, skill=prompt, blocks=blocks))


def fix(row):
    """Migrate a stored row once. Preserve IDs and leave all other records intact."""
    for case in _CASES.values():
        if row['id'] == case[0]:
            return _replace(row, case)
    return row


def for_source(row, digest):
    """Rebuild the same lesson from its source before public IDs are assigned."""
    case = _CASES.get(digest)
    return _replace(row, case) if case else row
