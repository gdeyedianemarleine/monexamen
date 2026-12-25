part of 'tools.dart';

class _Challenges {
  int step = 0;
  DateTime? start;
  bool claimed = false;
  final log = <(DateTime, String)>[];
  int get wins => log.where((e) => e.$2 == 'Réussi').length;
  int get xp => wins * 100;
  bool get expired =>
      start != null && DateTime.now().difference(start!).inSeconds >= 120;
  void finish(String status) {
    log.insert(0, (DateTime.now(), status));
    start = null;
    step = 0;
  }
}

extension _ChallengePages on _Panel {
  List<Widget> localHistory() {
    final rows = study.results
        .where((r) =>
            id == 74 ||
            (r['exam'] == study.exam && r['series'] == study.series))
        .toList();
    final groups = <String, List<_Doc>>{};
    for (final row in rows) {
      final key = switch (id) {
        71 => '${row["subject"]} · ${row["kind"]}',
        72 => row['subject'] as String,
        73 => row['kind'] as String,
        _ => '${row["exam"]} ${row["series"]}'.trim(),
      };
      (groups[key] ??= []).add(row);
    }
    return [
      card([
        title(id == 74 ? 'Tous mes parcours' : study.label),
        text(switch (id) {
          71 =>
            'Meilleur taux de réussite par matière et activité sur cet appareil.',
          72 => 'Nombre d’essais et points cumulés par matière.',
          73 => 'Historique local regroupé par type d’activité.',
          _ =>
            'Résultats enregistrés pour chaque examen et série sur cet appareil.'
        }),
        if (rows.isEmpty)
          text('Aucun résultat enregistré. Termine un quiz pour commencer.'),
        link(93, 'Choisir un quiz'),
      ]),
      for (final group in groups.entries)
        card([
          title(group.key),
          if (id == 71)
            big('${group.value.map((r) => (100 * r["score"] / r["total"]).round()).reduce(math.max)} %')
          else if (id == 73)
            for (final row in group.value)
              text(
                  '${row["subject"]} · ${row["score"]}/${row["total"]} · ${_date(DateTime.parse(row["date"]))}')
          else
            text(
                '${group.value.length} activité(s) · ${group.value.fold<int>(0, (n, r) => n + (r["score"] as int))} / ${group.value.fold<int>(0, (n, r) => n + (r["total"] as int))} points'),
        ])
    ];
  }

  List<Widget> rankings() {
    if (offline) return localHistory();
    final history = s.exam.records;
    final labels = ['national', 'régional', 'scolaire', 'par série'];
    final subjects = history.map((r) => r['paper'] as String).toSet().toList();
    final selected = subjects.contains(getValue('rankPaper'))
        ? getValue('rankPaper')
        : subjects.firstOrNull;
    final matches = history.where((r) => r['paper'] == selected).toList();
    final newest = matches.lastOrNull?['receipt'];
    matches.sort((a, b) => (b['grade'] as num).compareTo(a['grade'] as num));
    const perPage = 6;
    final page = (int.tryParse(getValue('rankPage')) ?? 0)
        .clamp(0, math.max(0, (matches.length - 1) ~/ perPage))
        .toInt();
    return [
      card([
        title('Classement ${labels[id - 71]} indisponible'),
        text([
          'Les entraînements locaux sont hors classement national.',
          'Aucune cohorte régionale vérifiée.',
          'Les groupes privés nécessitent une affiliation validée.',
          'Aucun barème certifié ne permet une comparaison entre séries.'
        ][id - 71]),
        text(
            'Tes propres essais restent disponibles ici, sans publication ni mélange de sujets.'),
        link(61, 'Composer une épreuve')
      ]),
      if (selected != null)
        card([
          title('Mes essais classés • ${matches.length}'),
          choices('rankPaper', subjects, onChange: (_) => put('rankPage', '0')),
          for (final item in matches.skip(page * perPage).take(perPage))
            ExpansionTile(
                leading: CircleAvatar(
                    child: Text(
                        '${1 + matches.where((r) => r["grade"] > item["grade"]).length}')),
                title: Text('${_format(item["grade"])} / 20'),
                subtitle: Text(
                    '${_date(DateTime.parse(item["date"]))}${item["receipt"] == newest ? " · dernier essai" : ""}'),
                children: [
                  text(item['receipt']),
                  for (int j = 0; j < item['questions'].length; j++)
                    ListTile(
                        title: Text(item['questions'][j]),
                        subtitle: Text('Réponse • ${item["answers"][j]}')),
                  if (item['ticket'] != '') text(item['ticket'])
                ]),
          row([
            if (page > 0)
              button('Précédente', () => put('rankPage', '${page - 1}')),
            if ((page + 1) * perPage < matches.length)
              button('Suivante', () => put('rankPage', '${page + 1}')),
            button(
                'Mon dernier essai',
                () => put('rankPage',
                    '${matches.indexWhere((r) => r["receipt"] == newest) ~/ perPage}'))
          ])
        ]),
      row([
        for (int i = 71; i <= 74; i++)
          if (i != id) link(i)
      ])
    ];
  }

  List<Widget> challengePages() {
    final c = s.challenges;
    if (id <= 74) return rankings();
    switch (id) {
      case 75:
        const problems = [('3 × 4', 12), ('25 ÷ 5', 5), ('7²', 49)];
        final q = problems[c.step];
        return [
          card([
            title('Calcul express'),
            text('3 calculs justes en 2 minutes. 100 XP par série réussie.'),
            progress(c.step / 3),
            if (c.start == null)
              button('Participer', () {
                c.start = DateTime.now();
                report('Défi lancé.');
              }, primary: true)
            else ...[
              text(
                  'Fin à ${c.start!.toUtc().add(const Duration(minutes: 2)).toString().substring(11, 19)} UTC'),
              big(q.$1),
              input('challenge', 'Résultat'),
              row([
                button('Valider', () {
                  // Une case vide, ou un second appui, n’est pas une erreur.
                  if (!c.expired && getValue('challenge').trim().isEmpty) {
                    report('Écris ton résultat avant de valider.');
                    return;
                  }
                  if (c.expired) {
                    c.finish('Expiré');
                    report('Temps écoulé. Aucun point attribué.');
                  } else if (!acceptsAnswer(getValue('challenge'), '${q.$2}')) {
                    c.finish('Échec');
                    report('La réponse était ${q.$2}. Réessaie !');
                  } else if (++c.step == 3) {
                    c.finish('Réussi');
                    report('Défi réussi ! +100 XP');
                  } else {
                    report('Bravo, passe au calcul suivant.');
                  }
                  put('challenge', '');
                }, primary: true),
                button('Abandonner', () {
                  c.finish('Abandon');
                  put('challenge', '');
                })
              ])
            ]
          ]),
          row([link(76), link(78), link(79), link(80)])
        ];
      case 76:
        return [
          for (final item in [('Déclic', 1), ('Endurance', 3), ('Expert', 5)])
            card([
              ExpansionTile(
                  title: Text(item.$1),
                  leading: Icon(
                      c.wins >= item.$2 ? Icons.verified : Icons.lock_outline),
                  children: [
                    text(
                        'Réussir ${item.$2} défi(s) • ${c.wins >= item.$2 ? "Obtenu" : "En cours"}'),
                    progress(c.wins / item.$2)
                  ])
            ]),
          link(75)
        ];
      case 77:
        final earned = c.log.where((e) => e.$2 == 'Réussi');
        return [
          title('Vitrine • Calcul express'),
          if (earned.isEmpty)
            text('Réussis un défi pour obtenir ton premier trophée.'),
          for (final result in earned)
            card([
              const Icon(Icons.emoji_events,
                  size: 54, color: Color(0xffbf7800)),
              title('Calcul express · ${_date(result.$1)}'),
              ExpansionTile(title: const Text('Aperçu du partage'), children: [
                text('MISSION • Série réussie · +100 XP'),
                button(
                    'Copier', () => copy('MISSION • Série réussie · +100 XP'))
              ])
            ]),
          link(75)
        ];
      case 78:
        return [
          card([
            big('Niveau ${1 + c.xp ~/ 200}'),
            text(
                '${c.xp} XP · prochain niveau à ${(1 + c.xp ~/ 200) * 200} XP'),
            progress((c.xp % 200) / 200),
            text(
                'Un niveau tous les 200 XP. Le classement scolaire reste indépendant des XP.'),
            link(75)
          ])
        ];
      case 79:
        final activity = c.log.where((e) =>
            getValue('period', 'Aujourd’hui') == 'Tout' ||
            _date(e.$1) == _date(DateTime.now()));
        return [
          choices('period', ['Aujourd’hui', 'Tout']),
          card([
            for (final status in ['Réussi', 'Échec', 'Abandon', 'Expiré'])
              text('$status · ${activity.where((e) => e.$2 == status).length}'),
            for (final e in activity)
              button('Calcul express • ${e.$2} · ${_date(e.$1)}', () => go(75)),
            link(75)
          ])
        ];
      default:
        return [
          card([
            title('Titre honorifique • As du calcul'),
            text('Obtenir 100 XP. Un seul titre par profil.'),
            if (c.claimed)
              text('Titre réclamé · historique local')
            else ...[
              toggle('confirmPrize', 'Confirmer l’ajout à ma vitrine'),
              button(
                  'Réclamer',
                  c.xp >= 100 && flag('confirmPrize')
                      ? () {
                          c.claimed = true;
                          update();
                        }
                      : null,
                  primary: true)
            ],
            row([link(75), link(77)])
          ])
        ];
    }
  }
}
