part of 'community.dart';

extension OfflineAudit on _CommunityState {
  List<Widget> auditLocal() => [_LocalAudit(this, key: ValueKey(id))];
}

class _LocalAudit extends StatefulWidget {
  final _CommunityState owner;
  const _LocalAudit(this.owner, {super.key});
  @override
  State<_LocalAudit> createState() => _LocalAuditState();
}

class _LocalAuditState extends State<_LocalAudit> {
  final _search = TextEditingController();
  _CommunityState get host => widget.owner;
  int get id => host.id;
  late Future<List<_Doc>> source = offlineRows();
  String track = 'Tout';
  int limit = 8;
  bool visible = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  _Doc doc(_Doc r) => r['content'] as _Doc;
  String title(_Doc r) => doc(r)['title'];
  String subject(_Doc r) => doc(r)['subject'];
  Iterable<_Doc> blocks(_Doc r) => (doc(r)['blocks'] as List).cast<_Doc>();
  Iterable<_Doc> quizzes(_Doc r) => blocks(r)
      .where((b) => const {'choice', 'gap', 'boolean'}.contains(b['type']));
  Iterable<_Doc> kind(_Doc r, String name) =>
      blocks(r).where((b) => b['type'] == name);
  String status(_Doc r) => switch (r['ref']?['status']) {
        'direct' => 'Repère direct',
        'appui' => 'Appui',
        'revision' => 'Révision',
        _ => 'Sans repère'
      };
  int points(_Doc r) =>
      quizzes(r).fold(0, (sum, b) => sum + (b['settings']['points'] as int));
  Widget link(int n) => host.nav(n, auditLabels[n]);
  String count(Iterable<_Doc> items) =>
      '${items.length} activités · ${items.expand(quizzes).length} questions';
  Map<String, int> tally(Iterable<String> keys) {
    final all = <String, int>{};
    for (final k in keys) {
      all[k] = (all[k] ?? 0) + 1;
    }
    return all;
  }

  Widget listing(Map<String, int> counts) {
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Column(children: [
      for (final entry in sorted)
        ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(entry.key),
            trailing: Text('${entry.value}',
                style: Theme.of(context).textTheme.titleMedium))
    ]);
  }

  Future<void> open(_Doc row) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => Lesson(row: row, store: prefs)));
    } catch (_) {
      if (mounted)
        host.reject('Impossible d’ouvrir cette leçon sur cet appareil.');
    }
  }

  List<Widget> entries(Iterable<_Doc> list, String Function(_Doc) detail) {
    final docs = list.toList();
    return [
      Text('${docs.length} activités trouvées',
          style: Theme.of(context).textTheme.titleMedium),
      for (final r in docs.take(limit))
        Card(
            child: ListTile(
                title: Text(title(r)),
                subtitle:
                    Text('${doc(r)["level"]} · ${subject(r)}\n${detail(r)}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => open(r))),
      if (docs.length > limit)
        host.action(
            'Afficher la suite', () => setState(() => limit += 8), false)
    ];
  }

  bool bad(_Doc b) {
    final data = b['data'];
    final answer = data['answer'];
    if ((data['feedback'] ?? '').toString().trim().isEmpty) return true;
    if (b['type'] == 'gap') return answer is! String || answer.trim().isEmpty;
    final choices = data['options'];
    return choices is! List ||
        choices.length < 2 ||
        answer is! int ||
        answer < 0 ||
        answer >= choices.length ||
        choices.map((s) => s.toString().toLowerCase().trim()).toSet().length !=
            choices.length;
  }

  List<Widget> page(List<_Doc> all, List<_Doc> data) {
    final box = host.box;
    final qs = data.expand(quizzes);
    switch (id) {
      case 131:
        return [
          box('Ressources embarquées',
              '${count(all)}\n${all.map(subject).toSet().length} disciplines · ${all.expand(blocks).length} blocs'),
          listing(tally(all.map((r) => doc(r)['level'] as String))),
          for (final n in auditLabels.keys.skip(1)) link(n)
        ];
      case 132:
        return [
          box('Activités par discipline', count(data)),
          listing(tally(data.map(subject))),
          link(134)
        ];
      case 133:
        return [
          box('Accès par parcours',
              'Les leçons communes peuvent compter dans plusieurs séries. Ces nombres ne mesurent pas la couverture intégrale du programme.'),
          for (final s in ['', ...bacSeries])
            ListTile(
                title: Text(s.isEmpty ? 'BEPC' : 'BAC $s'),
                subtitle: Text(count(all.where(
                    (r) => matchesSeries(r, s.isEmpty ? 'BEPC' : 'BAC', s))))),
          host.nav(7, 'Choisir mon parcours')
        ];
      case 134:
        return entries(data, (r) => doc(r)['skill']);
      case 135:
        return [
          box('Blocs pédagogiques',
              '${data.expand(blocks).length} blocs répartis dans ${data.length} activités.'),
          listing(tally(data
              .expand(blocks)
              .map((b) => headings[b['type']] ?? b['type'].toString())))
        ];
      case 136:
        return [
          host.choose('offlineQuizFilter', 'Format',
              ['Tous', 'QCM', 'Texte à trous', 'Vrai ou faux']),
          ...entries(data.where((r) => selectedQuiz(r).isNotEmpty),
              (r) => selectedQuiz(r).map((b) => b['data']['text']).join('\n'))
        ];
      case 137:
        final ranked = data.toList()
          ..sort((a, b) => points(b).compareTo(points(a)));
        return [
          box('Points des blocs',
              '${data.fold<int>(0, (s, r) => s + points(r))} points au total. Les examens blancs appliquent leur propre barème.'),
          ...entries(ranked,
              (r) => '${points(r)} points · ${quizzes(r).length} questions')
        ];
      case 138:
        final cards = data.expand((r) => kind(r, 'card')).toList();
        return [
          box('Révision active',
              '${cards.length} cartes. Cherche la réponse avant de déplier la carte.'),
          for (final b in cards.take(limit))
            Card(
                child: ExpansionTile(
                    key: ObjectKey(b),
                    title: Text(b['data']['text']),
                    childrenPadding: const EdgeInsets.all(14),
                    children: [SelectableText(b['data']['answer'])])),
          if (cards.length > limit)
            host.action('Autres cartes', () => setState(() => limit += 8))
        ];
      case 139:
        return entries(data.where((r) => kind(r, 'example').isNotEmpty),
            (r) => kind(r, 'example').first['data']['text']);
      case 140:
        return [
          box('Simulations dans les cours',
              '${data.expand((r) => kind(r, "lab")).length} blocs interactifs dans la sélection.'),
          ...entries(
              data.where((r) => kind(r, 'lab').isNotEmpty),
              (r) => kind(r, 'lab')
                  .map((b) => labNames[b['settings']['model']])
                  .join(' · ')),
          host.nav(24, 'Ouvrir les animations et le labo 3D')
        ];
      case 141:
        return [
          box('Nature des repères',
              'Le rattachement à une progression ne vaut pas validation institutionnelle.'),
          listing(tally(data.map(status))),
          ...entries(data,
              (r) => '${status(r)} · ${r["ref"]?["topic"] ?? doc(r)["source"]}')
        ];
      case 142:
        final links = data
            .expand(
                (r) => (r['ref']?['urls'] as List? ?? []).whereType<String>())
            .toSet();
        return [
          box('Références distinctes',
              '${links.length} adresses citées. Le comptage inclut les renvois à des pages différentes et ne vérifie pas leur disponibilité en ligne.'),
          listing(tally(
              links.map((u) => Uri.tryParse(u)?.host ?? 'Adresse invalide'))),
          link(141)
        ];
      case 143:
        final issues = qs.where(bad).length;
        return [
          box('Structure des réponses',
              '$issues anomalies sur ${qs.length} questions. Vérification des choix, de la clé et de la présence d’une explication. Le fond scientifique reste à relire.'),
          if (issues > 0)
            ...entries(data.where((r) => quizzes(r).any(bad)),
                (r) => '${quizzes(r).where(bad).length} questions à contrôler'),
          link(136)
        ];
      case 144:
        String normalize(_Doc r) =>
            title(r).toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');
        final titles = tally(data.map(normalize));
        return [
          box('Comparaison des titres',
              '${titles.length} titres distincts pour ${data.length} activités. Les majuscules et les espaces répétés sont ignorés.'),
          ...entries(data.where((r) => titles[normalize(r)]! > 1),
              (r) => doc(r)['skill'])
        ];
      case 145:
        return entries(data.where((r) => kind(r, 'remedy').isNotEmpty),
            (r) => kind(r, 'remedy').first['data']['text']);
      case 146:
        final history = study.results
            .where(
                (r) => r['exam'] == study.exam && r['series'] == study.series)
            .toList();
        return [
          box('Bilan du parcours',
              '${study.label} · Les résultats personnels restent masqués jusqu’à votre demande.'),
          host.action(visible ? 'Masquer les résultats' : 'Voir les résultats',
              () => setState(() => visible = !visible)),
          if (visible) ...[
            Text('${history.length} résultats enregistrés'),
            for (final name in history.map((r) => r['subject']).toSet())
              _average(name, history.where((r) => r['subject'] == name))
          ],
          host.nav(61, 'Examens blancs')
        ];
      case 147:
        final log = _demo.audit.where((e) => e.contains(' · E')).toList();
        return [
          box('Journal de cet espace',
              '${log.length} actions consignées localement. Les événements du lecteur de cours ne figurent pas dans ce journal.'),
          host.action(visible ? 'Masquer le journal' : 'Afficher le journal',
              () => setState(() => visible = !visible)),
          if (visible) ...[
            for (final line in log.take(limit)) ListTile(title: Text(line)),
            if (log.length > limit)
              host.action('Voir la suite', () => setState(() => limit += 8))
          ]
        ];
      case 148:
        final active = _demo.records['courses'] ?? const <String>[];
        final archived = _demo.records['archived'] ?? const <String>[];
        return [
          box('Studio de cet appareil',
              '${active.length} fiches actives enregistrées, exemple inclus s’il est présent.\n${archived.length} fiches archivées.'),
          host.nav(112, 'Gérer les fiches et restaurer une archive'),
          host.nav(113, 'Modifier une fiche'),
          host.nav(117, 'Vérifier un brouillon')
        ];
      case 149:
        final report = [
          'Inventaire · $track',
          count(data),
          for (final e in tally(data.map(subject)).entries)
            '${e.key} · ${e.value}'
        ].join('\n');
        return [
          const Text(
              'Seuls les effectifs du catalogue sont copiés. Aucun résultat personnel.'),
          host.exportText(report)
        ];
      default:
        final missing = all.where((r) => quizzes(r).isEmpty).length;
        final duplicates = all.length - all.map((r) => r['id']).toSet().length;
        return [
          box('Lecture du paquet',
              '${all.length} activités décodées.\n$duplicates identifiants répétés.\n$missing activités sans question notée.\n${all.where((r) => r["reserved"] == true).length} contenus réservés.'),
          box(
              'Stockage de l’espace personnel',
              _demo.failure.value.isNotEmpty
                  ? _demo.failure.value
                  : 'Aucune erreur signalée par le studio.'),
          host.action('Relancer le diagnostic',
              () => setState(() => source = offlineRows())),
          link(143),
          link(144),
        ];
    }
  }

  Widget _average(String name, Iterable<_Doc> rows) {
    final scores = rows
        .where((r) => r['total'] is num && r['total'] > 0)
        .map((r) => r['score'] / r['total'])
        .toList();
    if (scores.isEmpty) return Text(name);
    return host.bar('$name · ${scores.length} notes',
        (100 * scores.reduce((a, b) => a + b) / scores.length).round());
  }

  Iterable<_Doc> selectedQuiz(_Doc r) {
    final filter = host.get('offlineQuizFilter', 'Tous');
    return quizzes(r)
        .where((b) => filter == 'Tous' || headings[b['type']] == filter);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<_Doc>>(
      future: source,
      builder: (context, snap) {
        if (snap.hasError)
          return Column(children: [
            const Text('Catalogue local indisponible.'),
            host.action(
                'Réessayer', () => setState(() => source = offlineRows()))
          ]);
        if (!snap.hasData)
          return const Center(child: CircularProgressIndicator());
        final all = snap.requireData;
        final filtered = id >= 132 && id <= 145 && id != 133 || id == 149;
        final q = _search.text.toLowerCase().trim();
        final data = !filtered
            ? all
            : all
                .where((r) =>
                    (track == 'Tout' ||
                        matchesSeries(
                            r,
                            track.startsWith('BAC') ? 'BAC' : 'BEPC',
                            track == 'BEPC' ? '' : track.substring(4))) &&
                    (q.isEmpty ||
                        [title(r), subject(r), doc(r)['skill']]
                            .join(' ')
                            .toLowerCase()
                            .contains(q)))
                .toList();
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (filtered) ...[
                DropdownButtonFormField<String>(
                    initialValue: track,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Parcours'),
                    items: [
                      for (final s in [
                        'Tout',
                        'BEPC',
                        for (final b in bacSeries) 'BAC $b'
                      ])
                        DropdownMenuItem(value: s, child: Text(s))
                    ],
                    onChanged: (s) => setState(() {
                          track = s ?? 'Tout';
                          limit = 8;
                        })),
                TextField(
                    controller: _search,
                    decoration: const InputDecoration(
                        labelText: 'Titre, matière ou objectif',
                        prefixIcon: Icon(Icons.search)),
                    onChanged: (_) => setState(() => limit = 8))
              ],
              for (final w in page(all, data))
                Padding(padding: const EdgeInsets.only(top: 12), child: w),
              if (id != 131) link(131)
            ]);
      });
}
