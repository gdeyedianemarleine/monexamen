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
  List<Widget> rankings() {
    final facet = switch (id) {
      71 => ['Session 1', 'Session 2'],
      72 => ['Abidjan', 'Gbêkê', 'Cavally'],
      73 => ['Ma classe', 'Autre classe'],
      _ => ['Série A', 'Série D'],
    };
    final filter = getValue('filter$id', facet.first);
    final opts =
        choices('filter$id', facet, onChange: (_) => put('rankPage', '1'));
    if (filter == 'Autre classe')
      return [opts, text('Groupe privé • accès réservé à ses membres.')];
    if (filter == 'Cavally')
      return [
        opts,
        text('Moins de 10 participants volontaires. Détail masqué.')
      ];
    const names = [
      'Ibis',
      'Colibri',
      'Lune',
      'Aube',
      'Baobab',
      'Lion',
      'Ébène',
      'Saphir',
      'Zèbre',
      'Moka',
      'Kora',
      'Éclair'
    ];
    final points = facet.indexOf(filter) == 0
        ? [18, 16, 16, 12, 11, 10, 10, 9, 9, 8, 6, 4]
        : [20, 19, 18, 17, 15, 14, 14, 12, 10, 8, 7, 7];
    final offset = getValue('rankPage', '1') == '1' ? 0 : 6;
    return [
      opts,
      card([
        title('$filter • 12 volontaires'),
        text(
            'Barème sur 20 • version ${facet.indexOf(filter) + 1} • profil fictif Kora'),
        for (int i = offset; i < offset + 6; i++)
          ListTile(
              contentPadding: EdgeInsets.zero,
              leading:
                  CircleAvatar(child: Text('${points.indexOf(points[i]) + 1}')),
              title: Text(names[i]),
              subtitle: i < 3 ? const Text('Podium') : null,
              selected: i == 10,
              trailing: Text('${points[i]} / 20')),
        row([
          button('Page ${offset == 0 ? 2 : 1}',
              () => put('rankPage', offset == 0 ? '2' : '1')),
          button('Ma ligne', () => put('rankPage', '2'))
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
                  if (c.expired) {
                    c.finish('Expiré');
                    report('Temps écoulé. Aucun point attribué.');
                  } else if (_number(getValue('challenge')) != q.$2) {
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
