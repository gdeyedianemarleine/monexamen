import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'account.dart' show account;
import 'design.dart';
import 'practice.dart';
import 'study.dart' show study;
import 'tools.dart' show courseWorkspace;

typedef _Row = Map<String, dynamic>;

const activityRoutes = {
  51,
  52,
  53,
  54,
  55,
  56,
  57,
  58,
  59,
  60,
  61,
  62,
  63,
  64,
  65,
  66,
  67,
  68,
  69,
  70,
  71,
  72,
  73,
  74,
  75,
  76,
  77,
  78,
  79,
  80
};

/// Caller supplies only lesson versions accessible to the selected track.
Widget liveActivity(int id, void Function(int) go, List<_Row> rows) {
  assert(activityRoutes.contains(id));
  final docs = rows
      .map((row) => row['content'] ?? row)
      .whereType<_Row>()
      .where((doc) =>
          doc['subject'] is String &&
          doc['level'] == study.exam &&
          doc['blocks'] is List)
      .toList();
  if (id <= 70) return courseWorkspace(id, go, docs);
  final owner = account.id;
  final label = study.label;
  return ListenableBuilder(
      listenable: Listenable.merge([account, study]),
      builder: (_, child) {
        if (owner != account.id || study.label != label)
          return const Scaffold(
              body: Center(child: Text('Le parcours a changé.')));
        return _Challenges(
            key: ValueKey((owner, label, id)), id: id, go: go, docs: docs);
      });
}

const _pages = [
  'Mes records',
  'Mes disciplines',
  'Mes activités',
  'Mes parcours',
  'Défis',
  'Badges',
  'Trophées',
  'Niveaux',
  'Statistiques des défis',
  'Récompenses'
];

String _track(_Row r) =>
    [r['exam'], if (r['series'] != '') r['series']].join(' ');
double _rate(_Row r) => r['score'] / r['total'];
String _percent(double n) =>
    '${(100 * n).toStringAsFixed(1).replaceAll('.', ',')} %';
String _date(_Row r) {
  final d = DateTime.tryParse(r['date'] ?? '')?.toUtc();
  return d == null ? '' : '${d.day}/${d.month}/${d.year}';
}

class _Challenges extends StatefulWidget {
  const _Challenges(
      {super.key, required this.id, required this.go, required this.docs});
  final int id;
  final ValueChanged<int> go;
  final List<_Row> docs;
  @override
  State<_Challenges> createState() => _ChallengeState();
}

class _ChallengeState extends State<_Challenges> {
  int get id => widget.id;
  String? filter;
  bool refreshing = false;
  int shown = 10;
  List<_Row> get history =>
      study.results.where((r) => _track(r) == study.label).toList();
  List<_Row> get games => history.where((r) => r['kind'] == 'Jeux').toList();
  int get won => games.where((r) => _rate(r) >= .8).length;
  int get perfect => games.where((r) => _rate(r) == 1).length;
  int get xp => games.fold(0, (sum, row) => sum + (_rate(row) * 100).floor());
  Set<String> get subjects => {
        for (final doc in widget.docs)
          if ((doc['blocks'] as List).whereType<Map>().any((block) =>
              const ['boolean', 'gap', 'choice'].contains(block['type'])))
            doc['subject'] as String
      };

  Future<void> refresh() async {
    if (refreshing) return;
    setState(() => refreshing = true);
    try {
      await study.load();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Actualisation impossible. Les résultats précédents restent affichés.')));
    } finally {
      if (mounted) setState(() => refreshing = false);
    }
  }

  Widget link(int n) => FilledButton.tonalIcon(
      onPressed: () => widget.go(n),
      icon: const Icon(Icons.arrow_forward_rounded),
      label: Text(_pages[n - 71]));
  Widget card(List<Widget> contents) => Card(
      child: Padding(
          padding: const EdgeInsets.all(18),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, w) in contents.indexed) ...[
              if (i > 0) const SizedBox(height: 10),
              w
            ]
          ])));
  Widget heading(String value) =>
      Text(value, style: Theme.of(context).textTheme.titleLarge);

  Widget bar(double value) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 480),
      builder: (_, n, child) => LinearProgressIndicator(
          value: n,
          minHeight: 9,
          borderRadius: BorderRadius.circular(20),
          color: value >= .8 ? jade : iris));

  Widget select(List<_Row> entries) {
    final names = {for (final r in entries) r['subject'] as String};
    return Wrap(spacing: 6, children: [
      for (final s in <String?>[null, ...names])
        ChoiceChip(
            label: Text(s ?? 'Toutes'),
            selected: filter == s,
            onSelected: (_) => setState(() {
                  filter = s;
                  shown = 10;
                }))
    ]);
  }

  Widget attempt(_Row r, {int? rank}) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: rank == null ? null : CircleAvatar(child: Text('$rank')),
      title: Text('${r["subject"]} · ${r["kind"]}'),
      subtitle: Text(
          '${_date(r)}  •  ${r["score"]} / ${r["total"]}  •  ${_percent(_rate(r))}'));

  List<Widget> scores() {
    final entries = id == 74 ? study.results : history;
    final scope = switch (id) {
      71 => 'Rang national indisponible.',
      72 => 'Aucune donnée régionale collectée.',
      73 => 'Classement scolaire indisponible.',
      _ => 'Comparaison limitée à tes propres parcours.'
    };
    final result = <Widget>[
      card([
        Text('$scope Seuls tes résultats personnels sont affichés.'),
        if (entries.isEmpty) const Text('Aucun résultat dans cette sélection.'),
        if (id == 71 && entries.isNotEmpty) select(entries)
      ])
    ];
    if (id == 71) {
      final ranked = entries
          .where((r) => filter == null || r['subject'] == filter)
          .toList()
        ..sort((a, b) => _rate(b).compareTo(_rate(a)));
      int rank = 0;
      for (int i = 0; i < ranked.length && i < shown; i++) {
        if (i == 0 || _rate(ranked[i]) != _rate(ranked[i - 1])) rank = i + 1;
        result.add(Card(
            child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: attempt(ranked[i], rank: rank))));
      }
      if (shown < ranked.length)
        result.add(TextButton(
            onPressed: () => setState(() => shown += 10),
            child: const Text('Voir la suite')));
    } else {
      final groups = <String, List<_Row>>{};
      for (final r in entries) {
        final key = switch (id) {
          72 => r['subject'] as String,
          73 => r['kind'] as String,
          _ => _track(r)
        };
        (groups[key] ??= []).add(r);
      }
      for (final group in groups.entries) {
        final items = group.value;
        final avg = items.map(_rate).reduce((a, b) => a + b) / items.length;
        result.add(card([
          heading(group.key),
          Text('${items.length} résultat(s)  •  Moyenne ${_percent(avg)}'),
          bar(avg),
          ExpansionTile(
              title: const Text('Détail des tentatives'),
              children: [for (final r in items) attempt(r)])
        ]));
      }
    }
    return [...result, link(75)];
  }

  void play(String subject) {
    final rows = widget.docs.where((d) => d['subject'] == subject).toList();
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => Practice(rows: rows, kind: 'Jeux', subject: subject)));
  }

  Widget award(String name, String rule, int value, int target, IconData icon) {
    final done = value >= target;
    return card([
      ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(done ? icon : Icons.lock_outline,
              color: done ? jade : null, size: 30),
          title: Text(name),
          subtitle: Text(rule)),
      bar((value / target).clamp(0, 1)),
      Text(done ? 'Obtenu' : '$value / $target')
    ]);
  }

  List<Widget> challenges() {
    final played = games.map((r) => r['subject']).toSet();
    switch (id) {
      case 75:
        return [
          card([
            heading('Mission Orion'),
            const Text(
                'Atteins au moins 80 % dans une partie pour valider un défi. Les étoiles servent à obtenir des indices. Seul ton score de fin compte pour les badges.'),
            Text('$won défi(s) réussi(s) sur ${games.length}'),
            link(79)
          ]),
          if (subjects.isEmpty)
            card([
              const Text('Aucune question de jeu publiée pour ce parcours.')
            ]),
          for (final s in subjects)
            Card(
                child: ListTile(
                    title: Text(s),
                    subtitle: Text(played.contains(s)
                        ? 'Relever le défi à nouveau'
                        : 'Première mission'),
                    trailing:
                        const Icon(Icons.play_circle_fill_rounded, size: 34),
                    onTap: () => play(s)))
        ];
      case 76:
        return [
          award('Décollage', 'Terminer une partie', games.length, 1,
              Icons.rocket_launch_rounded),
          award('Exploration', 'Jouer dans trois disciplines', played.length, 3,
              Icons.travel_explore),
          award('Précision', 'Obtenir un sans-faute', perfect, 1,
              Icons.stars_rounded),
          link(77),
          link(75)
        ];
      case 77:
        return [
          for (final target in [3, 5, 10])
            award(
                switch (target) { 3 => 'Bronze', 5 => 'Argent', _ => 'Or' },
                'Réussir $target défis à 80 % ou plus',
                won,
                target,
                Icons.emoji_events),
          link(80),
          link(75)
        ];
      case 78:
        return [
          card([
            heading('Niveau ${1 + xp ~/ 300}'),
            Text('$xp XP · ${300 - xp % 300} XP avant le niveau suivant'),
            bar((xp % 300) / 300),
            const Text(
                'Chaque partie rapporte son pourcentage de réussite arrondi à l’entier inférieur en XP. Un niveau correspond à 300 XP. Les étoiles dépensées ne réduisent pas ton score.'),
            link(75)
          ])
        ];
      case 79:
        final items = games
            .where((r) => filter == null || r['subject'] == filter)
            .toList();
        final count = items.where((r) => _rate(r) >= .8).length;
        return [
          card([
            select(games),
            if (items.isEmpty)
              const Text('Aucune partie terminée.')
            else ...[
              heading('$count / ${items.length} défis réussis'),
              bar(count / items.length),
              Text(
                  'Seuil de réussite • 80 %\nMeilleur score • ${_percent(items.map(_rate).reduce((a, b) => a > b ? a : b))}')
            ]
          ]),
          for (final item in items.take(shown)) card([attempt(item)]),
          if (shown < items.length)
            TextButton(
                onPressed: () => setState(() => shown += 10),
                child: const Text('Voir la suite')),
          link(75)
        ];
      default:
        final title = perfect > 0
            ? 'Pilote de précision'
            : won > 0
                ? 'Explorateur d’Orion'
                : 'Cadet en formation';
        return [
          card([
            heading(title),
            const Text(
                'Une victoire ouvre le titre Explorateur d’Orion. Un sans-faute donne accès à Pilote de précision. Ces titres sont personnels, sans valeur marchande.'),
            if (won > 0)
              FilledButton.icon(
                  onPressed: () async {
                    var message = 'Titre copié, sans identifiant.';
                    try {
                      await Clipboard.setData(
                          ClipboardData(text: 'MISSION BEPC & BAC · $title'));
                    } catch (_) {
                      message = 'Copie indisponible.';
                    }
                    if (mounted)
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(message)));
                  },
                  icon: const Icon(Icons.copy),
                  label: const Text('Copier mon titre')),
            link(75),
            link(76)
          ])
        ];
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(_pages[id - 71]), actions: [
        IconButton(
            onPressed: refreshing ? null : refresh,
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualiser'),
        IconButton(
            onPressed: () => widget.go(0),
            icon: const Icon(Icons.home_outlined),
            tooltip: 'Accueil')
      ]),
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 780),
                  child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 48),
                      children: [
                        if (refreshing) const LinearProgressIndicator(),
                        Container(
                            padding: const EdgeInsets.all(20),
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(24),
                                gradient:
                                    const LinearGradient(colors: [ink, iris])),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.auto_awesome,
                                      color: sun, size: 30),
                                  const SizedBox(height: 10),
                                  Text('${study.label}  ·  $xp XP',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 24,
                                          fontWeight: FontWeight.w900)),
                                  const SizedBox(height: 6),
                                  const Text(
                                      'Calcul personnel sur les 200 derniers résultats du compte, toutes activités confondues. Les acquis peuvent évoluer quand les anciens résultats sortent de cet historique.',
                                      style: TextStyle(
                                          color: Colors.white, height: 1.4))
                                ])),
                        if (id <= 74) ...scores() else ...challenges(),
                        const SizedBox(height: 20),
                        ExpansionTile(
                            title: const Text(
                                'Explorer mes résultats et mes défis'),
                            children: [
                              for (int i = 71; i <= 80; i++)
                                if (i != id)
                                  ListTile(
                                      title: Text(_pages[i - 71]),
                                      trailing: const Icon(Icons.arrow_forward),
                                      onTap: () => widget.go(i))
                            ])
                      ])))));
}
