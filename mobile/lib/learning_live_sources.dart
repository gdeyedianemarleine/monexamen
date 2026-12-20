part of 'learning_live.dart';

Uri? _source(_Doc doc) {
  final uri = Uri.tryParse(_text(doc['url']));
  if (uri == null || !isPaperUri(uri)) return null;
  final page = int.tryParse('${doc['page']}');
  if (page != null && page > 0) {
    return uri.replace(fragment: 'page=$page');
  }
  return uri;
}

Iterable<Uri> _resources(_Doc row, int id) sync* {
  final content = row['content'];
  final ref = row['ref'];
  final urls = <String>{};
  for (final object in [row, content, ref]) {
    if (object is! Map) continue;
    for (final key in ['urls', 'media', 'resources', 'attachments']) {
      final list = object[key];
      if (list is List) {
        for (final entry in list) {
          urls.add(_text(entry is Map ? entry['url'] : entry));
        }
      }
    }
    for (final key in ['url', 'audio', 'video', 'pdf']) {
      urls.add(_text(object[key]));
    }
  }
  for (final b in _blocks(row)) {
    urls.add(_text(b['data']?['url']));
  }
  for (final url in urls) {
    final u = Uri.tryParse(url);
    if (u == null ||
        u.scheme != 'https' ||
        u.userInfo.isNotEmpty ||
        u.hasPort ||
        u.hasQuery) continue;
    final path = u.path.toLowerCase();
    if (['dpfc-ci.net', 'ecole-ci.org', 'monexamen.vercel.app']
            .contains(u.host) &&
        !u.hasFragment) {
      final allowed =
          id == 24 ? ['.mp4', '.webm'] : ['.mp3', '.ogg', '.wav', '.m4a'];
      if (allowed.any(path.endsWith)) yield u;
    }
  }
}

extension _Sources on _LearningState {
  Widget linkToWorkshops([String? topic]) => action(
      topic == null ? 'Mes ateliers' : 'Ateliers · $topic',
      () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) =>
              topic == null ? const Workshops() : Workshops(subject: topic))),
      icon: Icons.extension_outlined);

  List<Widget> media() {
    final resources = <Uri, _Doc>{};
    for (final row in widget.rows.where(accepts)) {
      for (final ref in _resources(row, id)) {
        resources[ref] = row;
      }
    }
    final summaries = widget.rows.where((r) =>
        accepts(r) &&
        r['reserved'] != true &&
        _extract(r, 'summary').isNotEmpty);
    return [
      heading(
          titles[id - 1],
          id == 24
              ? 'Vidéos jointes aux cours publiés.'
              : 'Pistes publiées et synthèses de cours libres. La lecture vocale nécessite une voix française locale.'),
      search(),
      subjects(widget.rows.map(_subject)),
      if (resources.isEmpty)
        Text(id == 24
            ? 'Aucune vidéo associée aux cours sélectionnés.'
            : 'Aucune piste audio enregistrée pour cette sélection.'),
      if (id == 24) link(23),
      for (final entry in resources.entries)
        Card(
            child: ExpansionTile(
                title: Text(_title(entry.value)),
                children: [mediaPlayer(entry.key, id == 24)])),
      if (id == 25)
        ...paginate(
            summaries.toList(),
            (row) => Card(
                child: ExpansionTile(
                    key: ValueKey(_id(row)),
                    title: Text(_title(row)),
                    subtitle: Text('Synthèse · ${_subject(row)}'),
                    childrenPadding: const EdgeInsets.all(14),
                    children: [spokenSummary(_extract(row, 'summary'))]))),
    ];
  }

  List<_Doc> corrections(_Doc p) => ((p['corrections'] as List?) ?? [])
      .whereType<_Doc>()
      .where((c) =>
          _source(c) != null &&
          (id != 47 ||
              c['kind'] == 'barème' ||
              _text(c['note']).toLowerCase().contains('barème')))
      .toList();

  List<Widget> annales() {
    final key = '${scope}papers';
    if (id == 50) {
      final history = records(key).toList();
      return [
        heading('Mes autoévaluations',
            'Notes sur 20 déclarées après consultation du corrigé. Elles restent sur cet appareil.'),
        if (history.isEmpty)
          const Text('Aucune autoévaluation pour le moment.'),
        link(49),
        for (final row in history)
          Card(
              child: ExpansionTile(
                  title: Text("${row['mark']} / 20 · ${row['subject']}"),
                  subtitle: Text("${row['title']} · ${row['date']}"),
                  children: [
                Text('Temps mesuré · ${row['seconds']} s'),
                for (final lesson in widget.rows
                    .where((r) => _subject(r) == row['subject'])
                    .take(3))
                  tile(_title(lesson), 'Réviser cette matière',
                      () => read(lesson)),
                link(38),
              ])),
      ];
    }
    final p = selected;
    if (p != null) {
      final proposal = p['proposal'];
      final docs = corrections(p);
      return [
        heading(
            _text(p['title']), "${p['exam']} · ${p['series']} · ${p['year']}"),
        action(
            'Retour aux sujets',
            () => update(() {
                  timer
                    ..stop()
                    ..reset();
                  input.clear();
                  selected = null;
                  showCorrection = false;
                }),
            icon: Icons.arrow_back),
        if (id == 49) ...[
          const Text(
              'Démarre le chronomètre, entraîne-toi dans un atelier de cette matière puis reviens ici pour évaluer ton travail.'),
          if (!showCorrection)
            action(
                timer.isRunning
                    ? 'Terminer et corriger'
                    : 'Démarrer le chronomètre',
                () => update(() {
                      if (timer.isRunning) {
                        timer.stop();
                        showCorrection = true;
                      } else {
                        timer.start();
                      }
                    }, top: false),
                icon: Icons.timer_outlined,
                primary: true)
          else
            Text('Temps mesuré · ${timer.elapsed.inSeconds} s'),
        ],
        if (id != 47) linkToWorkshops(_text(p['subject'])),
        if ((id != 49 || showCorrection) &&
            proposal is Map &&
            _text(proposal['text']).isNotEmpty)
          Card(
              child: ExpansionTile(
                  title: const Text('Comparer avec la solution MISSION'),
                  childrenPadding: const EdgeInsets.all(16),
                  children: [
                if (_text(proposal['limit']).isNotEmpty)
                  Text(_text(proposal['limit'])),
                Text(_text(proposal['text']))
              ])),
        if (id == 47 || showCorrection) ...[
          for (final c in docs) ...[
            Text(_text(c['kind']),
                style: Theme.of(context).textTheme.titleSmall),
            Text(_text(c['note'])),
          ],
          if (id == 49) ...[
            TextField(
                controller: input,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'Ma note sur 20 après correction')),
            action('Enregistrer mon autoévaluation', () async {
              final mark =
                  double.tryParse(input.text.trim().replaceAll(',', '.'));
              if (mark == null || !mark.isFinite || mark < 0 || mark > 20) {
                notify('Saisis une note de 0 à 20.');
                return;
              }
              final ok = await append(key, {
                'mark': mark,
                'subject': p['subject'],
                'title': p['title'],
                'date': DateTime.now().toIso8601String().split('T').first,
                'seconds': timer.elapsed.inSeconds
              });
              if (ok) {
                update(() {
                  selected = null;
                  showCorrection = false;
                  timer.reset();
                  input.clear();
                });
                go(50);
              }
            }, primary: true),
          ]
        ],
      ];
    }
    final items = papers
        .where((paper) =>
            (subject.isEmpty || subject == paper['subject']) &&
            matches("${paper['title']} ${paper['year']} ${paper['session']}") &&
            (id == 47
                ? corrections(paper).isNotEmpty
                : _source(paper) != null) &&
            (id != 49 || corrections(paper).any((c) => c['kind'] == 'corrigé')))
        .toList();
    return [
      heading(
          titles[id - 1],
          switch (id) {
            47 =>
              'Barèmes et grilles signalés dans les références de correction.',
            48 =>
              'Choisis une épreuve pour travailler les notions de sa discipline.',
            _ => 'Chronomètre ton entraînement et conserve ton autoévaluation.',
          }),
      if (id == 49) link(50),
      search('Année, session ou sujet'),
      subjects(papers.map((p) => _text(p['subject']))),
      ...paginate(
          items,
          (p) => tile(
              _text(p['title']),
              "${p['year']} · ${p['series']} · ${p['subject']}",
              () => update(() => selected = p),
              icon: id == 48
                  ? Icons.extension_outlined
                  : Icons.assignment_outlined)),
    ];
  }
}
