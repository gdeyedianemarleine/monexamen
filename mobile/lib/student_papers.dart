part of 'student.dart';

const _bacSeries = [...bacSeries, 'Non précisée'];
final _paperFilters = Expando<_PaperFilters>();

class _PaperFilters {
  _PaperFilters(this.exam);
  String exam;
  String? series, year, subject;
  int start = 0;
  String search = '';
  bool training = false;
  bool sessionsOnly = false;
  bool completeOnly = false;
  bool localSolutions = false;
  _Paper? paper;
  void changeExam(String next) {
    exam = next;
    search = '';
    completeOnly = sessionsOnly = localSolutions = false;
    series = null;
    year = null;
    subject = null;
    start = 0;
    paper = null;
  }
}

class _SourceDocument {
  const _SourceDocument._();
  factory _SourceDocument.read(_Doc row, {bool range = false}) {
    final uri = Uri.parse((row['url'] as String).trim());
    final page = row['page'] as int;
    final end = range ? row['end'] as int : page;
    if (uri.userInfo.isNotEmpty ||
        uri.host.isEmpty ||
        !['http', 'https'].contains(uri.scheme) ||
        page < 1 ||
        end < page) {
      throw const FormatException();
    }
    return const _SourceDocument._();
  }
  IconData get icon => Icons.psychology_outlined;
}

class _Correction {
  final _SourceDocument doc;
  final String kind, note, evidence;
  const _Correction._(this.doc, this.kind, this.note, this.evidence);
  factory _Correction.read(_Doc row) {
    final kind = (row['kind'] as String).trim();
    if (!['corrigé', 'barème', 'corrigé partiel'].contains(kind))
      throw const FormatException();
    return _Correction._(
        _SourceDocument.read(row, range: true),
        kind,
        (row['note'] as String).trim(),
        (row['evidence'] as String?)?.trim() ?? '');
  }
  String get label => switch (kind) {
        'corrigé' => 'Corrigé complet',
        'barème' => 'Barème',
        _ => 'Corrigé partiel'
      };
}

class _Paper {
  final String exam,
      series,
      subject,
      title,
      kind,
      year,
      warning,
      session,
      evidence;
  final _SourceDocument doc;
  final List<_Correction> corrections;
  final String proposal, limitation, figure;
  late final sortSubject = _paperText(subject);
  late final sortTitle = _paperText(title);
  late final searchable =
      _paperText('$title $subject $year $nature $label $session');
  String get caption => [
        if (proposal.isNotEmpty)
          limitation.isEmpty
              ? 'Solution MISSION · hors ligne'
              : 'Solution MISSION · données manquantes',
        if (corrections.isNotEmpty || proposal.isEmpty) availability
      ].join(' · ');
  String get nature => kind.toLowerCase().startsWith('exemple') ||
          kind.toLowerCase().startsWith('format')
      ? '$kind · support pédagogique hors annales'
      : kind;
  bool get isSession => kind == 'annale';
  bool get hasComplete => corrections.any((item) => item.kind == 'corrigé');
  String get availability => corrections.isEmpty
      ? 'Aucun corrigé ni barème référencé'
      : corrections.map((c) => c.label).toSet().join(' · ');
  _Paper._(
      this.exam,
      this.series,
      this.subject,
      this.title,
      this.kind,
      this.year,
      this.doc,
      this.corrections,
      this.warning,
      this.session,
      this.evidence,
      this.proposal,
      this.limitation,
      this.figure);
  String get label => exam == 'BEPC' ? 'BEPC · 3e' : 'BAC · $series';
  factory _Paper.read(_Doc row, {bool strict = false}) {
    String read(String key) {
      final v = (row[key] as String).trim();
      if (v.isEmpty) throw const FormatException();
      return v;
    }

    final exam = read('exam');
    if (!['BEPC', 'BAC'].contains(exam)) throw const FormatException();
    final corrections = <_Correction>[];
    final linked = row['corrections'];
    if (strict && linked != null && linked is! List)
      throw const FormatException();
    if (linked is List) {
      for (final entry in linked) {
        try {
          corrections.add(_Correction.read(entry));
        } catch (_) {
          // A broken correction must not conceal an otherwise valid paper.
          if (strict) rethrow;
          _skippedCorrections++;
        }
      }
    }
    return _Paper._(
        exam,
        read('series'),
        read('subject'),
        read('title'),
        read('kind'),
        read('year'),
        _SourceDocument.read(row),
        corrections,
        (row['warning'] as String?)
                ?.replaceAll(
                    'Voir aussi le corrigé pédagogique MISSION dans Documents de classe.',
                    '')
                .trim() ??
            '',
        (row['session'] as String?)?.trim() ?? '',
        (row['evidence'] as String?)?.trim() ?? '',
        (row['proposal']?['text'] as String?)?.trim() ?? '',
        (row['proposal']?['limit'] as String?)?.trim() ?? '',
        (row['proposal']?['figure'] as String?)?.trim() ?? '');
  }
}

// Sort by the numeric session, with undated examples after the actual exams.
int _yearOrder(String a, String b) {
  final order = (int.tryParse(b) ?? -1).compareTo(int.tryParse(a) ?? -1);
  return order == 0 ? a.compareTo(b) : order;
}

String _paperText(String value) => value
    .toLowerCase()
    .replaceAll(RegExp('[éèêë]'), 'e')
    .replaceAll(RegExp('[àâä]'), 'a')
    .replaceAll(RegExp('[îï]'), 'i')
    .replaceAll(RegExp('[ôö]'), 'o')
    .replaceAll(RegExp('[ùûü]'), 'u')
    .replaceAll('ç', 'c')
    .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
    .trim();

int _paperOrder(_Paper a, _Paper b) {
  final year = _yearOrder(a.year, b.year);
  if (year != 0) return year;
  final subject = a.sortSubject.compareTo(b.sortSubject);
  if (subject != 0) return subject;
  final title = a.sortTitle.compareTo(b.sortTitle);
  return title != 0 ? title : a.series.compareTo(b.series);
}

int _skippedCorrections = 0;
List<_Paper>? _papers;
int _skippedPapers = 0;
Future<void> preloadStudentPapers({AssetBundle? bundle}) async {
  if (_papers != null && bundle == null) return;
  try {
    final rows = live || offline
        ? await loadPaperFeed()
        : jsonDecode(
                await (bundle ?? rootBundle).loadString('assets/epreuves.json'))
            as List;
    final valid = <_Paper>[];
    _skippedCorrections = 0;
    for (final row in rows) {
      try {
        valid.add(_Paper.read(row));
      } catch (_) {
        continue;
      }
    }
    _skippedPapers = rows.length - valid.length;
    _papers = valid;
  } catch (_) {
    _papers = null;
  }
}

extension _PaperBrowser on _StudentState {
  Widget paperWarning(_Paper paper) => Card(
      color: Theme.of(context).colorScheme.errorContainer,
      child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              Icon(Icons.warning_amber_rounded),
              SizedBox(width: 8),
              Expanded(
                  child: Text('Attention · Erreur signalée',
                      style: TextStyle(fontWeight: FontWeight.bold)))
            ]),
            const SizedBox(height: 8),
            Text(paper.warning)
          ])));

  Future<void> updatePaperFeed() async {
    if (busy || !s.current) return;
    busy = true;
    refresh(save: false);
    try {
      final rows = await widget.paperFeed();
      if (rows.isEmpty) throw const FormatException();
      final ready = [for (final row in rows) _Paper.read(row, strict: true)];
      if (!mounted || !s.current) return;
      _papers = ready;
      _skippedPapers = 0;
      _skippedCorrections = 0;
      examsView.start = 0;
      examsView.paper = null;
      notice('Catalogue actualisé.');
    } catch (_) {
      if (mounted)
        notice(_papers == null
            ? 'Catalogue indisponible. Réessaie plus tard.'
            : 'Actualisation impossible. Le catalogue précédent reste disponible.');
    } finally {
      busy = false;
      refresh(save: false);
    }
  }

  Widget choosePaper(String name, List<String> options, String? selected,
      void Function(String?) update) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(name, style: Theme.of(context).textTheme.labelLarge),
      Wrap(spacing: 6, children: [
        for (final v in <String?>[null, ...options])
          ChoiceChip(
              label: Text(v ?? 'Toutes'),
              selected: v == selected,
              onSelected: (_) {
                update(v);
                examsView.start = 0;
                examsView.paper = null;
                refresh(save: false);
              })
      ]),
    ]);
  }

  Widget trainSubject(_Paper p) => action(
      'Ateliers · ${p.subject}',
      () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => Workshops(subject: p.subject))),
      secondary: true);

  bool revealedPart(_Paper p, int i) =>
      draft['correction:${p.title}:$i'] == 'yes';

  List<Widget> solutionReader(_Paper p) {
    final parts = p.proposal
        .split(RegExp(r'^## ', multiLine: true))
        .where((s) => s.trim().isNotEmpty)
        .toList();
    return [
      panel('Solution MISSION',
          'Proposition pédagogique à relire · non officielle. Compare ta démarche avec les étapes ci-dessous. Les réponses rédigées sont des exemples possibles.',
          icon: Icons.auto_stories_rounded),
      if (p.limitation.isNotEmpty)
        panel('Données manquantes', p.limitation,
            icon: Icons.warning_amber_rounded),
      if (RegExp(r'^bac-[0-9]+[.]png$').hasMatch(p.figure))
        panel('Tracé commenté', 'Pince pour agrandir ou déplace le graphique.',
            child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: InteractiveViewer(
                    maxScale: 5,
                    child: Image.asset('assets/figures/${p.figure}',
                        semanticLabel:
                            'Graphique de correction · ${p.subject} ${p.year}',
                        errorBuilder: (_, __, ___) => const Text(
                            'Graphique indisponible dans cette version. Voir les étapes du tracé.'))))),
      for (final part in parts.asMap().entries)
        Card(
            child: ExpansionTile(
                key: PageStorageKey(
                    '${p.series}-${p.year}-${p.title}-${part.key}'),
                initiallyExpanded: false,
                leading: CircleAvatar(
                    radius: 15,
                    child: Text('${part.key + 1}',
                        style: const TextStyle(fontSize: 13))),
                title: Text(part.value.split('\n').first,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                childrenPadding: const EdgeInsets.fromLTRB(17, 0, 17, 20),
                children: [
              TextFormField(
                  key: PageStorageKey((p.title, part.key)),
                  initialValue: draft['answer:${p.title}:${part.key}'],
                  onChanged: (v) => draft['answer:${p.title}:${part.key}'] = v,
                  maxLines: 3,
                  maxLength: 1000,
                  decoration: const InputDecoration(
                      labelText: 'Ma démarche',
                      helperText: 'Brouillon pour cette séance')),
              TextButton.icon(
                  icon: Icon(revealedPart(p, part.key)
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined),
                  label: Text(revealedPart(p, part.key)
                      ? 'Masquer la solution'
                      : 'Comparer avec la solution'),
                  onPressed: () {
                    final key = 'correction:${p.title}:${part.key}';
                    if (revealedPart(p, part.key)) {
                      draft.remove(key);
                    } else {
                      draft[key] = 'yes';
                    }
                    refresh(save: false);
                  }),
              if (revealedPart(p, part.key))
                Align(
                    alignment: Alignment.centerLeft,
                    child: SelectableText(
                        part.value.split('\n').skip(1).join('\n').trim(),
                        key: const PageStorageKey("solution-body"),
                        style: const TextStyle(
                            height: 1.58,
                            fontSize: 15.5,
                            fontFamilyFallback: ['DejaVu'])))
            ])),
      if (p.corrections.isNotEmpty)
        const Text('Indications de correction',
            style: TextStyle(fontWeight: FontWeight.w700)),
    ];
  }

  List<Widget> correctionBrowser(_Paper p) {
    final selected =
        step.clamp(0, p.corrections.isEmpty ? 0 : p.corrections.length - 1);
    final correction = p.corrections.isEmpty ? null : p.corrections[selected];
    return [
      panel(p.title, '${p.label} · ${p.subject} · ${p.year}\n${p.nature}',
          icon: Icons.fact_check_outlined),
      if (p.warning.isNotEmpty) paperWarning(p),
      if (p.proposal.isNotEmpty) ...solutionReader(p),
      if (correction == null && p.proposal.isEmpty)
        panel('Aucun corrigé ni barème référencé',
            'Aucune solution n’est associée à ce document dans le catalogue.')
      else if (correction != null) ...[
        if (p.corrections.length > 1)
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final entry in p.corrections.asMap().entries)
              ChoiceChip(
                  label: Text('${entry.key + 1} · ${entry.value.label}'),
                  selected: entry.key == selected,
                  onSelected: (_) {
                    step = entry.key;
                    refresh(save: false);
                  })
          ]),
        panel(
            correction.label,
            [
              if (correction.kind == 'barème')
                'Ce document indique la répartition des points. Il ne vaut pas corrigé complet.',
              if (correction.kind == 'corrigé partiel')
                'Cette référence couvre une partie du sujet.',
              if (correction.note.isNotEmpty) correction.note,
            ].join('\n'),
            icon: correction.doc.icon),
        if (correction.evidence.isNotEmpty)
          panel('Origine et correspondance', correction.evidence),
        trainSubject(p),
      ],
      link(45, 'Revoir le sujet'),
      link(41, 'Retour au catalogue'),
    ];
  }

  List<Widget> paperBrowser() {
    bool allowed(_Paper p) =>
        !scoped ||
        (p.exam == study.exam &&
            (p.exam == 'BEPC' || p.series == study.series));
    final all = _papers?.where(allowed).toList();
    final v = examsView;
    if (all == null)
      return [
        panel(
            'Index indisponible',
            live
                ? 'Vérifie ta connexion et réessaie.'
                : 'Les références n’ont pas pu être chargées. Les exercices locaux restent accessibles.'),
        action(
            offline ? 'Relire le catalogue local' : 'Actualiser les références',
            busy ? null : updatePaperFeed),
        action('Réessayer', () async {
          await preloadStudentPapers();
          refresh(save: false);
        })
      ];
    if (id == 45 || id == 46) {
      final p = v.paper;
      if (p == null || !allowed(p))
        return [
          panel('Aucune référence sélectionnée',
              'Choisis un sujet de ton parcours.'),
          link(41)
        ];
      if (id == 46) return correctionBrowser(p);
      return [
        panel(p.title, '${p.label} · ${p.subject} · ${p.year}\n${p.nature}',
            icon: p.doc.icon),
        if (p.warning.isNotEmpty) paperWarning(p),
        if (p.isSession && (p.session.isNotEmpty || p.evidence.isNotEmpty))
          panel('Identification de la session',
              [p.session, p.evidence].where((e) => e.isNotEmpty).join('\n')),
        BankEntryButton(title: p.title, subject: p.subject, year: p.year),
        trainSubject(p),
        if (p.proposal.isNotEmpty)
          action('Lire la solution MISSION', () => go(46)),
        if (p.corrections.isNotEmpty || p.proposal.isEmpty)
          panel('Corrigés et barèmes', p.availability,
              child: action(
                  'Consulter les références de correction', () => go(46),
                  secondary: true)),
        link(41, 'Retour au catalogue'),
      ];
    }
    final refs = all.where((p) => p.exam == v.exam).toList();
    final bySeries =
        refs.where((p) => v.series == null || v.series == p.series).toList();
    final dated =
        bySeries.where((p) => v.year == null || v.year == p.year).toList();
    final years = <String>{
      if (v.year != null) v.year!,
      ...bySeries.map((p) => p.year)
    }.toList()
      ..sort(_yearOrder);
    final subjects = dated.map((p) => p.subject).toSet().toList()
      ..sort((a, b) => _paperText(a).compareTo(_paperText(b)));
    final missing = _bacSeries
        .where((n) => n != 'Non précisée')
        .where((n) => !all.any((p) => p.exam == 'BAC' && p.series == n));
    final terms = _paperText(v.search).split(' ');
    final results = dated
        .where((p) =>
            (v.subject == null || p.subject == v.subject) &&
            (!v.sessionsOnly || p.isSession) &&
            (!v.completeOnly || p.hasComplete) &&
            (!v.localSolutions || p.proposal.isNotEmpty) &&
            terms.every(p.searchable.contains))
        .toList()
      ..sort(_paperOrder);
    final offset = v.start >= results.length ? 0 : v.start;
    final groups = <String, Map<String, List<_Paper>>>{};
    for (final p in results.skip(offset).take(8)) {
      final year = groups.putIfAbsent(p.year, () => {});
      year.putIfAbsent(p.subject, () => []).add(p);
    }
    void series(String? x) {
      v.series = x;
      v.subject = null;
    }

    return [
      if (scoped)
        panel(
            'Annales · ${study.label}', 'Révise les épreuves de ton parcours.',
            icon: Icons.school_outlined)
      else
        Wrap(spacing: 8, children: [
          for (final exam in ['BEPC', 'BAC'])
            ChoiceChip(
                label: Text(exam),
                selected: v.exam == exam,
                onSelected: (_) {
                  v.changeExam(exam);
                  refresh(save: false);
                })
        ]),
      if (!scoped && v.exam == 'BAC')
        choosePaper('Série', _bacSeries, v.series, series),
      if (!scoped && v.exam == 'BAC' && missing.isNotEmpty)
        Text(
            'Aucune référence pour les séries suivantes · ${missing.join(', ')}.'),
      Wrap(spacing: 8, children: [
        FilterChip(
            label: const Text('Sujets de session'),
            selected: v.sessionsOnly,
            onSelected: (value) {
              v.sessionsOnly = value;
              v.start = 0;
              v.paper = null;
              refresh(save: false);
            }),
        FilterChip(
            label: const Text('Avec corrigé complet'),
            selected: v.completeOnly,
            onSelected: (value) {
              v.completeOnly = value;
              if (value) v.localSolutions = false;
              v.start = 0;
              v.paper = null;
              refresh(save: false);
            }),
        if (refs.any((p) => p.proposal.isNotEmpty))
          FilterChip(
              label: const Text('Solutions MISSION'),
              avatar: const Icon(Icons.offline_pin_outlined, size: 18),
              selected: v.localSolutions,
              onSelected: (value) {
                v.localSolutions = value;
                if (value) v.completeOnly = false;
                v.start = 0;
                v.paper = null;
                refresh(save: false);
              }),
      ]),
      if (v.localSolutions)
        const Text(
            'Propositions rédigées pour la révision. Elles ne constituent pas un barème officiel.'),
      if (_skippedCorrections > 0)
        Text(
            '$_skippedCorrections références de correction invalides écartées.'),
      if (_skippedPapers > 0)
        Text('$_skippedPapers fiches invalides écartées.'),
      if (results.isNotEmpty && !results.any((p) => p.isSession))
        const Text(
            'Aucune annale référencée pour cette sélection. Les exemples et formats ne constituent pas des sujets de sessions passées.'),
      if (id == 42)
        choosePaper('Session', years, v.year, (x) {
          v.year = x;
          v.subject = null;
        }),
      if (id == 44)
        choosePaper('Discipline', subjects, v.subject, (x) {
          v.subject = x;
        }),
      if (id == 43)
        const Text(
            'Les séries sont filtrées selon la mention du document. Une série générique ne prouve pas la couverture de ses spécialités.'),
      Wrap(spacing: 6, runSpacing: 6, children: [
        if (id != 42) link(42, v.year ?? 'Années'),
        if (!scoped && id != 43 && v.exam == 'BAC') link(43, 'Séries'),
        if (id != 44) link(44, v.subject ?? 'Matières'),
        if (id != 41) link(41, 'Catalogue'),
      ]),
      TextFormField(
          key: ValueKey(v.exam),
          initialValue: v.search,
          decoration: const InputDecoration(
              labelText: 'Rechercher un sujet, une matière ou une année',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.search)),
          onChanged: (text) {
            v.search = text;
            v.paper = null;
            v.start = 0;
            refresh(save: false);
          }),
      action(
          offline ? 'Relire le catalogue local' : 'Actualiser les références',
          busy ? null : updatePaperFeed,
          secondary: true),
      if (results.isEmpty)
        panel(
            'Aucun sujet référencé',
            v.completeOnly
                ? 'Aucun corrigé complet ne correspond à cette sélection. Les barèmes et corrigés partiels sont exclus de ce filtre.'
                : v.sessionsOnly
                    ? 'Aucune annale ne correspond à cette sélection. Les exemples et les formats sont exclus.'
                    : 'Aucun document ne correspond à cette sélection. Les exercices locaux sont distincts du catalogue.')
      else ...[
        Text(
            '${results.length} ${results.length == 1 ? 'référence' : 'références'} · page ${offset ~/ 8 + 1} sur ${(results.length + 7) ~/ 8}'),
        for (final year in groups.entries) ...[
          Semantics(
              header: true,
              child: Row(children: [
                Icon(Icons.calendar_month_rounded, color: accent),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(
                        int.tryParse(year.key) != null
                            ? 'Session ${year.key}'
                            : 'Année non précisée',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold))),
              ])),
          for (final subject in year.value.entries) ...[
            Semantics(
                header: true,
                child: Text(subject.key,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: accent, fontWeight: FontWeight.w700))),
            for (final p in subject.value)
              tile(p.title, '${p.label} · ${p.nature}\n${p.caption}', () {
                v.paper = p;
                go(45);
              }, icon: Icons.chevron_right_rounded),
          ],
        ],
        Wrap(spacing: 8, children: [
          if (offset > 0)
            action('Précédent', () {
              v.start = offset - 8;
              scroll.jumpTo(0);
              refresh(save: false);
            }, secondary: true),
          if (offset + 8 < results.length)
            action('Suivant', () {
              v.start = offset + 8;
              scroll.jumpTo(0);
              refresh(save: false);
            }),
        ]),
      ]
    ];
  }
}
