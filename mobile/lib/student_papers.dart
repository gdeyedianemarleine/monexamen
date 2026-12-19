part of 'student.dart';

const _bacSeries = [
  'A',
  'A1',
  'A2',
  'B',
  'C',
  'D',
  'E',
  'F',
  'F1',
  'F2',
  'F4',
  'GC2',
  'Non précisée'
];
final _paperFilters = Expando<_PaperFilters>();

class _PaperFilters {
  _PaperFilters(this.exam);
  String exam;
  String? series, year, subject;
  int start = 0;
  bool training = false;
  _Paper? paper;
  void changeExam(String next) {
    exam = next;
    series = null;
    year = null;
    subject = null;
    start = 0;
    paper = null;
  }
}

class _Paper {
  final String exam, series, subject, title, kind, year;
  final Uri source;
  final String format;
  bool get isPdf => format == 'PDF';
  Uri get link => isPdf ? source.replace(fragment: 'page=$page') : source;
  String get pageHint =>
      isPdf ? 'PDF p. $page' : '$format · p. $page indicative';
  IconData get icon =>
      isPdf ? Icons.picture_as_pdf_outlined : Icons.description_outlined;
  String get nature => kind.toLowerCase().startsWith('exemple') ||
          kind.toLowerCase().startsWith('format')
      ? '$kind · support pédagogique hors annales'
      : kind;

  final int page;
  _Paper._(this.exam, this.series, this.subject, this.title, this.kind,
      this.year, this.source, this.page, this.format);
  String get label => exam == 'BEPC' ? 'BEPC · 3e' : 'BAC · $series';
  factory _Paper.read(_Doc row) {
    String read(String key) {
      final v = (row[key] as String).trim();
      if (v.isEmpty) throw const FormatException();
      return v;
    }

    final exam = read('exam'), series = read('series');
    final uri = Uri.parse(read('url'));
    final page = row['page'] as int;
    if (!['BEPC', 'BAC'].contains(exam) ||
        uri.userInfo.isNotEmpty ||
        uri.host.isEmpty ||
        !['http', 'https'].contains(uri.scheme) ||
        page < 1) throw const FormatException();
    final path = uri.path.toLowerCase();
    final type = (row['format'] ?? '').toString().toLowerCase();
    final format = path.endsWith('.pdf') || type == 'pdf'
        ? 'PDF'
        : path.endsWith('.doc') ||
                path.endsWith('.docx') ||
                ['doc', 'docx', 'word'].contains(type)
            ? 'Word'
            : 'Document';
    return _Paper._(exam, series, read('subject'), read('title'), read('kind'),
        read('year'), uri, page, format);
  }
}

List<_Paper>? _papers;
int _skippedPapers = 0;
Future<void> preloadStudentPapers({AssetBundle? bundle}) async {
  if (_papers != null && bundle == null) return;
  try {
    final rows = jsonDecode(
            await (bundle ?? rootBundle).loadString('assets/epreuves.json'))
        as List;
    final valid = <_Paper>[];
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

  List<Widget> paperBrowser() {
    final all = _papers;
    final v = examsView;
    if (all == null)
      return [
        panel('Index indisponible',
            'Les références n’ont pas pu être chargées. Les exercices locaux restent accessibles.'),
        action('Réessayer', () async {
          await preloadStudentPapers();
          refresh(save: false);
        })
      ];
    if (id == 45) {
      final p = v.paper;
      if (p == null)
        return [
          panel('Aucune référence sélectionnée',
              'Choisis un document dans le catalogue pour consulter sa source.'),
          link(41)
        ];
      return [
        panel(p.title, '${p.label} · ${p.subject} · ${p.year}\n${p.nature}',
            icon: p.icon),
        panel(p.pageHint,
            'Source · ${p.link.host}\nColle le lien dans ton navigateur. ${p.isPdf ? 'Si le lecteur ignore le repère, ouvre la page ${p.page} du PDF.' : 'Pagination indicative, susceptible de changer selon le logiciel de lecture.'}',
            child: SelectableText(p.link.toString())),
        action('Copier le lien ${p.format}', () async {
          try {
            await Clipboard.setData(ClipboardData(text: p.link.toString()));
            if (mounted) notice('Lien copié · page ${p.page}');
          } catch (_) {
            if (mounted) notice('Sélectionne le lien pour le copier.');
          }
        }),
        link(41, 'Retour au catalogue'),
      ];
    }
    final refs = all.where((p) => p.exam == v.exam).toList();
    final scoped =
        refs.where((p) => v.series == null || v.series == p.series).toList();
    final dated =
        scoped.where((p) => v.year == null || v.year == p.year).toList();
    final years = <String>{
      if (v.year != null) v.year!,
      ...scoped.map((p) => p.year)
    }.toList()
      ..sort((a, b) => b.compareTo(a));
    final subjects = dated.map((p) => p.subject).toSet().toList()..sort();
    final missing = _bacSeries
        .where((n) => n != 'Non précisée')
        .where((n) => !all.any((p) => p.exam == 'BAC' && p.series == n));
    final query = (draft['publicSearch'] ?? '').trim().toLowerCase();
    final results = dated
        .where((p) =>
            (v.subject == null || p.subject == v.subject) &&
            '${p.title} ${p.subject} ${p.year} ${p.nature} ${p.label} ${p.link.host}'
                .toLowerCase()
                .contains(query))
        .toList();
    final offset = v.start >= results.length ? 0 : v.start;
    void series(String? x) {
      v.series = x;
      v.subject = null;
    }

    return [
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
      if (v.exam == 'BAC') choosePaper('Série', _bacSeries, v.series, series),
      if (v.exam == 'BAC' && missing.isNotEmpty)
        Text(
            'Aucune référence pour les séries suivantes · ${missing.join(', ')}.'),
      if (_skippedPapers > 0)
        Text('$_skippedPapers fiches invalides écartées.'),
      if (results.isNotEmpty &&
          !results.any((p) => p.kind.toLowerCase().startsWith('annale')))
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
        if (id != 43 && v.exam == 'BAC') link(43, 'Séries'),
        if (id != 44) link(44, v.subject ?? 'Matières'),
        if (id != 41) link(41, 'Catalogue'),
      ]),
      TextFormField(
          initialValue: query,
          decoration: const InputDecoration(
              labelText: 'Rechercher un sujet, une matière ou une année',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.search)),
          onChanged: (text) {
            draft['publicSearch'] = text;
            v.start = 0;
            refresh(save: false);
          }),
      if (results.isEmpty)
        panel('Aucun sujet référencé',
            'Aucun document ne correspond à cette sélection. Les exercices locaux sont distincts du catalogue.')
      else ...[
        Text(
            '${results.length} ${results.length == 1 ? 'référence' : 'références'} · page ${offset ~/ 8 + 1} sur ${(results.length + 7) ~/ 8}'),
        for (final p in results.skip(offset).take(8))
          tile(p.title,
              '${p.label} · ${p.subject} · ${p.year}\n${p.nature} · ${p.pageHint}',
              () {
            v.paper = p;
            go(45);
          }, icon: p.icon),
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
