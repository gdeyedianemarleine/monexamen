import 'bank_sync.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'design.dart';
import 'main.dart' show Lesson;
import 'offline_catalog.dart';
import 'practice.dart';
import 'series.dart';
import 'study.dart';
import 'workshops.dart' show inClass;

typedef _Row = Map<String, dynamic>;
const _stamp = 'MISSION BEPC & BAC';
String _plain(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[éèêë]'), 'e')
    .replaceAll(RegExp('[àâä]'), 'a')
    .replaceAll(RegExp('[ôö]'), 'o')
    .replaceAll(RegExp('[ùûü]'), 'u')
    .replaceAll(RegExp('[îï]'), 'i')
    .replaceAll('ç', 'c');

bool bankVisible(_Row r) =>
    (_revision == bankRevision.value && identical(_catalog[r['id']], r)) &&
    _inProfile(r);

bool _inProfile(_Row r) =>
    r['level'] == study.exam &&
    (study.exam == 'BEPC' &&
            study.series.isEmpty &&
            (r['series'] as List).isEmpty ||
        study.exam == 'BAC' &&
            bacSeries.contains(study.series) &&
            (r['series'] as List).contains(study.series));

int _revision = -1;
Map<String, _Row> _catalog = {};
Future<List<_Row>>? _embedded;

Future<List<_Row>> _readSources() async {
  final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
  if (!manifest.listAssets().contains('assets/bank/index.json')) return [];
  final data =
      jsonDecode(await rootBundle.loadString('assets/bank/index.json'));
  if (data['watermark'] != _stamp) throw const FormatException();
  return (data['sources'] as List).cast<_Row>();
}

Future<List<_Row>> bankSources() async {
  if (_revision == bankRevision.value)
    return List.unmodifiable(_catalog.values);
  final local = await (_embedded ??= _readSources());
  if (_revision != bankRevision.value) {
    final pack = bankPack;
    final rows = <String, _Row>{
      for (final row in local)
        if (pack?.removed.contains(row['id']) != true) row['id']: row,
    };
    final originals = Map.of(rows);
    for (final row in pack?.sources ?? const <_Row>[]) {
      final original = originals[row['origin']];
      if (original != null) rows.remove(original['id']);
      if (original != null &&
          original['level'] == row['level'] &&
          (original['series'] as List).length == row['series'].length &&
          (original['series'] as List)
              .every((row['series'] as List).contains)) {
        rows[row['id']] = {
          ...row,
          '_local': original,
          'count': original['count'] + row['count'],
          'questions': original['questions'] + row['questions'],
          'related': {...original['related'] as List, ...row['related'] as List}
              .toList(),
        };
      } else {
        rows[row['id']] = row;
      }
    }
    _catalog = rows;
    _revision = bankRevision.value;
  }
  return List.unmodifiable(_catalog.values);
}

Future<_Row> bankText(_Row row) async {
  if (!bankVisible(row)) throw const FormatException();
  final local = row['_local'] as _Row?;
  final id = (local ?? row)['id'];
  if (!RegExp(r'^[a-f0-9]{24}$').hasMatch(id)) throw const FormatException();
  if (local == null && row.containsKey('sections')) {
    return {...row, 'watermark': _stamp};
  }
  final raw = await rootBundle.loadString('assets/bank/$id.json', cache: false);
  final data = jsonDecode(raw) as _Row;
  if (!bankVisible(row) ||
      data['watermark'] != _stamp ||
      data['id'] != id ||
      data['sections'].length != (local ?? row)['count']) {
    throw const FormatException();
  }
  if (local == null) return data;
  return {
    'id': row['id'],
    'watermark': _stamp,
    'sections': [...data['sections'], ...row['sections']],
    'quiz': [
      ...data['quiz'],
      for (final q in row['quiz']) [local['count'] + q[0], ...q.skip(1)],
    ],
  };
}

class Stamped extends StatelessWidget {
  final Widget child;
  const Stamped({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        child,
        IgnorePointer(
            child: ExcludeSemantics(
                child: Center(
                    child: Transform.rotate(
                        angle: -.42,
                        child: const Material(
                            type: MaterialType.transparency,
                            child: Text(_stamp,
                                style: TextStyle(
                                    color: Color(0x156746f6),
                                    fontSize: 24,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.6)))))))
      ]);
}

void _show(BuildContext context, _Row row) {
  if (bankVisible(row))
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => Stamped(child: _StudyText(row))));
}

class BankEntryButton extends StatelessWidget {
  final String title, subject, year;
  const BankEntryButton(
      {super.key,
      required this.title,
      required this.subject,
      required this.year});
  @override
  Widget build(BuildContext context) {
    if (study.exam != 'BEPC') return const SizedBox.shrink();
    return ListenableBuilder(
        listenable: bankRevision,
        builder: (_, __) => FutureBuilder<List<_Row>>(
            future: bankSources(),
            builder: (context, s) {
              final matches = (s.data ?? []).where((r) =>
                  bankVisible(r) &&
                  r['kind'] == 'Annale' &&
                  r['title'] == title &&
                  r['subject'] == subject &&
                  r['year'] == year);
              if (matches.length != 1) return const SizedBox.shrink();
              return FilledButton.icon(
                  onPressed: () => _show(context, matches.single),
                  icon: const Icon(Icons.edit_note_rounded),
                  label: const Text('Travailler le sujet'));
            }));
  }
}

class BankPage extends StatefulWidget {
  const BankPage({super.key});
  @override
  State<BankPage> createState() => _BankPageState();
}

class _BankPageState extends State<BankPage> {
  var future = bankSources();
  @override
  void initState() {
    super.initState();
    bankRevision.addListener(reload);
  }

  void reload() => setState(() => future = bankSources());
  @override
  void dispose() {
    bankRevision.removeListener(reload);
    super.dispose();
  }

  String query = '', subject = '', year = '', kind = '';
  Widget menu(String label, String selected, List<String> choices,
          ValueChanged<String> update) =>
      DropdownButtonFormField<String>(
          key: ValueKey((label, selected)),
          initialValue: selected,
          isExpanded: true,
          decoration: InputDecoration(labelText: label, isDense: true),
          items: [
            for (final s in ['', ...choices])
              DropdownMenuItem(
                  value: s,
                  child: Text(s.isEmpty ? 'Tout' : s,
                      overflow: TextOverflow.ellipsis))
          ],
          onChanged: (v) => setState(() => update(v ?? '')));
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Banque pédagogique')),
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: FutureBuilder<List<_Row>>(
                      future: future,
                      builder: (context, s) {
                        if (s.hasError)
                          return const Center(
                              child: Text(
                                  'Banque indisponible dans cette édition.'));
                        if (!s.hasData)
                          return const Center(
                              child: CircularProgressIndicator());
                        return ListenableBuilder(
                            listenable: study,
                            builder: (context, _) {
                              final all = s.data!.where(bankVisible).toList();
                              List<String> values(String key) => all
                                  .map((e) => e[key] as String)
                                  .where((v) => v.isNotEmpty)
                                  .toSet()
                                  .toList()
                                ..sort();
                              final subjects = values('subject'),
                                  years = values('year').reversed.toList(),
                                  kinds = values('kind');
                              if (!subjects.contains(subject)) subject = '';
                              if (!years.contains(year)) year = '';
                              if (!kinds.contains(kind)) kind = '';
                              final rows = all
                                  .where((r) =>
                                      (subject == '' ||
                                          r['subject'] == subject) &&
                                      (year == '' || r['year'] == year) &&
                                      (kind == '' || r['kind'] == kind) &&
                                      query.split(' ').every(_plain(
                                              "${r['title']} ${r['subject']} ${r['year']} ${r['kind']}")
                                          .contains))
                                  .toList()
                                ..sort((a, b) {
                                  for (final k in [
                                    'year',
                                    'subject',
                                    'title'
                                  ]) {
                                    final n = (a[k] as String).compareTo(b[k]);
                                    if (n != 0) return k == 'year' ? -n : n;
                                  }
                                  return 0;
                                });
                              return ListView.builder(
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 4, 16, 36),
                                  itemCount: rows.length + 1,
                                  itemBuilder: (ctx, index) {
                                    if (index == 0)
                                      return Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Container(
                                                padding:
                                                    const EdgeInsets.all(18),
                                                decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xff282253),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            20)),
                                                child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                          study.exam == 'BEPC'
                                                              ? 'TROISIÈME  ·  BEPC'
                                                              : study.label,
                                                          style: const TextStyle(
                                                              color: Color(
                                                                  0xffc5baff),
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold)),
                                                      const SizedBox(height: 6),
                                                      const Text(
                                                          'Que veux-tu réviser ?',
                                                          style: TextStyle(
                                                              fontSize: 22,
                                                              color:
                                                                  Colors.white,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold)),
                                                      const SizedBox(
                                                          height: 12),
                                                      TextField(
                                                          style:
                                                              const TextStyle(
                                                                  color: ink),
                                                          decoration: const InputDecoration(
                                                              filled: true,
                                                              fillColor:
                                                                  Colors.white,
                                                              hintText:
                                                                  'Titre, matière, session…',
                                                              prefixIcon: Icon(
                                                                  Icons
                                                                      .search)),
                                                          onChanged: (v) =>
                                                              setState(() =>
                                                                  query = _plain(
                                                                      v.trim())))
                                                    ])),
                                            const SizedBox(height: 16),
                                            menu('Matière', subject, subjects,
                                                (v) => subject = v),
                                            const SizedBox(height: 10),
                                            Row(children: [
                                              Expanded(
                                                  child: menu('Type', kind,
                                                      kinds, (v) => kind = v)),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                  child: menu('Année', year,
                                                      years, (v) => year = v))
                                            ]),
                                            Padding(
                                                padding: const EdgeInsets.only(
                                                    top: 14),
                                                child: Text(
                                                    rows.isEmpty
                                                        ? 'Aucun résultat pour ces filtres.'
                                                        : '${rows.length} résultats · ${study.label}',
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .labelLarge))
                                          ]);
                                    final r = rows[index - 1];
                                    final prev =
                                        index > 1 ? rows[index - 2] : null;
                                    final heading = r['year'] == ''
                                        ? 'Sans date'
                                        : r['year'];
                                    return Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (prev?['year'] != r['year'] ||
                                              prev?['subject'] != r['subject'])
                                            Padding(
                                                padding:
                                                    const EdgeInsets.fromLTRB(
                                                        4, 18, 4, 6),
                                                child: Text(
                                                    "$heading  ·  ${r['subject']}",
                                                    style: const TextStyle(
                                                        color: iris,
                                                        fontSize: 16,
                                                        fontWeight:
                                                            FontWeight.w800))),
                                          Card(
                                              child: ListTile(
                                                  title: Text(r['title']),
                                                  subtitle: Text(
                                                      "${r['kind']} · ${r['count']} sections"),
                                                  trailing: const Icon(
                                                      Icons.chevron_right),
                                                  onTap: () =>
                                                      _show(context, r)))
                                        ]);
                                  });
                            });
                      })))));
}

class _StudyText extends StatefulWidget {
  final _Row row;
  const _StudyText(this.row);
  @override
  State<_StudyText> createState() => _StudyTextState();
}

class _StudyTextState extends State<_StudyText> {
  _Row get row => widget.row;
  // Keep an open copy and its draft across a background refresh.
  // A change of class or an explicit withdrawal still closes access.
  bool get available {
    if (!_inProfile(row)) return false;
    if (bankVisible(row)) return true;
    final next = bankPack;
    if (next == null || next.removed.contains(row['origin'] ?? row['id']))
      return false;
    return next.sources.any((r) =>
        (r['id'] == row['id'] || r['origin'] == row['id']) && _inProfile(r));
  }

  late final future = bankText(row);
  late final lessons = offlineRows();
  final drafts = <int, String>{};
  final done = <int>{};
  int pos = 0;
  bool hidden = false;
  Future<void> review(List parts) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final entries =
        drafts.keys.where((i) => drafts[i]!.trim().isNotEmpty).toList()..sort();
    final chosen = await showModalBottomSheet<int>(
        context: context,
        useSafeArea: true,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (ctx) => FractionallySizedBox(
            heightFactor: .8,
            child: Stamped(
                child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                  Text('Ma copie',
                      style: Theme.of(ctx).textTheme.headlineSmall),
                  const Text(
                      'Les brouillons sont effacés à la fermeture du support.'),
                  if (entries.isEmpty)
                    const ListTile(title: Text('Aucune réponse rédigée.')),
                  for (final i in entries)
                    Card(
                        child: ExpansionTile(
                            title: Text('Section ${i + 1}'),
                            subtitle: Text(drafts[i]!,
                                maxLines: 2, overflow: TextOverflow.ellipsis),
                            childrenPadding: const EdgeInsets.all(14),
                            expandedCrossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                          const Text('Extrait',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                          Text(parts[i][1]),
                          const Divider(),
                          const Text('Ma réponse',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                          Text(drafts[i]!),
                          TextButton(
                              onPressed: () => Navigator.pop(ctx, i),
                              child: const Text('Modifier ma réponse'))
                        ]))
                ]))));
    if (mounted && chosen != null) move(chosen);
  }

  final controller = ScrollController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void move(int n) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      pos = n;
      hidden = false;
    });
    if (controller.hasClients) controller.jumpTo(0);
  }

  Future<void> choose(List parts) async {
    String query = '';
    final n = await showModalBottomSheet<int>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => FractionallySizedBox(
            heightFactor: .85,
            child: Padding(
                padding: EdgeInsets.fromLTRB(
                    16, 0, 16, MediaQuery.viewInsetsOf(ctx).bottom),
                child: StatefulBuilder(builder: (ctx, change) {
                  final ids = [
                    for (int i = 0; i < parts.length; i++)
                      if (query.isEmpty || _plain(parts[i][1]).contains(query))
                        i
                  ];
                  return Column(children: [
                    TextField(
                        decoration: const InputDecoration(
                            hintText: 'Chercher dans le texte',
                            prefixIcon: Icon(Icons.search)),
                        onChanged: (v) =>
                            change(() => query = _plain(v.trim()))),
                    Expanded(
                        child: ids.isEmpty
                            ? const Center(child: Text('Aucun passage trouvé.'))
                            : ListView.builder(
                                itemCount: ids.length,
                                itemBuilder: (_, k) {
                                  final i = ids[k];
                                  return ListTile(
                                      selected: i == pos,
                                      leading: done.contains(i)
                                          ? const Icon(Icons.check_circle,
                                              color: jade)
                                          : Text('${i + 1}'),
                                      title: Text(parts[i][1],
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis),
                                      onTap: () => Navigator.pop(ctx, i));
                                }))
                  ]);
                }))));
    if (mounted && n != null) move(n);
  }

  void practice(String kind, List<_Row> pool) {
    if (!available || pool.isEmpty) return;
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => Stamped(
                child: Practice(
                    rows: pool, kind: kind, subject: row['subject']))));
  }

  Widget actions(List quiz) {
    return FutureBuilder<List<_Row>>(
        future: lessons,
        builder: (context, s) {
          final related = (s.data ?? [])
              .where((r) =>
                  inClass(r, study.exam, study.series) &&
                  row['related'].contains(r['id']))
              .toList();
          final pool = <_Row>[...related];
          if (quiz.isNotEmpty)
            pool.add({
              'content': {
                'title': row['title'],
                'subject': row['subject'],
                'blocks': [
                  for (final q in quiz)
                    {
                      'type': 'choice',
                      'settings': {'points': 1},
                      'data': {
                        'text':
                            'Retrouve le mot de l’extrait · section ${q[0] + 1}\n${q[1]}',
                        'options': q[2],
                        'answer': q[3],
                        'feedback': q[4]
                      }
                    }
                ]
              }
            });
          if (pool.isEmpty) return const SizedBox.shrink();
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(spacing: 6, children: [
                  for (final mode in ['Exercices', 'Jeux', 'Devoirs'])
                    ActionChip(
                        label: Text(mode),
                        onPressed: () => practice(mode, pool))
                ]),
                if (related.isNotEmpty)
                  ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text('Leçons associées (${related.length})'),
                      children: [
                        for (final r in related)
                          ListTile(
                              title: Text(r['content']['title']),
                              trailing: const Icon(Icons.arrow_forward),
                              onTap: () async {
                                final store =
                                    await SharedPreferences.getInstance();
                                if (!context.mounted ||
                                    !available ||
                                    !inClass(r, study.exam, study.series))
                                  return;
                                Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => Stamped(
                                            child:
                                                Lesson(row: r, store: store))));
                              })
                      ])
              ]);
        });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: Listenable.merge([study, bankRevision]),
      builder: (context, _) {
        if (!available)
          return Scaffold(
              appBar: AppBar(),
              body: const Center(child: Text('Parcours modifié.')));
        return Scaffold(
            appBar: AppBar(title: Text(row['title']), actions: [
              IconButton(
                  tooltip: 'Relire ma copie',
                  icon: const Icon(Icons.fact_check_outlined),
                  onPressed: () => future.then((data) {
                        if (mounted && available) review(data['sections']);
                      }, onError: (_) {}))
            ]),
            body: SafeArea(
                child: FutureBuilder<_Row>(
                    future: future,
                    builder: (context, s) {
                      if (s.hasError)
                        return const Center(child: Text('Texte indisponible.'));
                      if (!s.hasData)
                        return const Center(child: CircularProgressIndicator());
                      final parts = s.data!['sections'] as List;
                      return Center(
                          child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 790),
                              child: ListView(
                                  controller: controller,
                                  padding: const EdgeInsets.all(18),
                                  children: [
                                    Text(
                                        "${study.label} · ${row['subject']} · ${row['kind']} ${row['year']}",
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: iris)),
                                    const SizedBox(height: 8),
                                    Text(row['title'],
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge),
                                    const SizedBox(height: 8),
                                    const Text(
                                        'Transcription automatique à vérifier. Des tableaux, formules et schémas peuvent manquer.',
                                        style: TextStyle(fontSize: 12)),
                                    actions(s.data!['quiz']),
                                    OutlinedButton.icon(
                                        onPressed: () => choose(parts),
                                        icon: const Icon(Icons.manage_search),
                                        label: Text(
                                            'Sommaire · ${pos + 1} / ${parts.length}')),
                                    LinearProgressIndicator(
                                        value: done.length / parts.length),
                                    Card(
                                        child: Padding(
                                            padding: const EdgeInsets.all(16),
                                            child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(_stamp,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .labelSmall
                                                          ?.copyWith(
                                                              color: iris,
                                                              letterSpacing:
                                                                  2)),
                                                  const SizedBox(height: 10),
                                                  TextButton.icon(
                                                      icon: Icon(hidden
                                                          ? Icons.visibility
                                                          : Icons
                                                              .visibility_off_outlined),
                                                      onPressed: () => setState(
                                                          () =>
                                                              hidden = !hidden),
                                                      label: Text(hidden
                                                          ? 'Revoir le passage'
                                                          : 'Masquer pour mémoriser')),
                                                  if (hidden)
                                                    const Text(
                                                        'De mémoire, écris les idées clés ou les étapes de résolution. Puis affiche le passage pour comparer.')
                                                  else
                                                    SelectableText(
                                                        parts[pos][1],
                                                        key: ValueKey(pos),
                                                        style: const TextStyle(
                                                            height: 1.5,
                                                            fontSize: 16))
                                                ]))),
                                    TextFormField(
                                        key: ValueKey('draft-$pos'),
                                        initialValue: drafts[pos],
                                        onChanged: (s) => drafts[pos] = s,
                                        maxLines: 4,
                                        maxLength: 2500,
                                        decoration: const InputDecoration(
                                            labelText:
                                                'Ma réponse ou mes notes',
                                            helperText:
                                                'Brouillon de cette séance')),
                                    CheckboxListTile(
                                        contentPadding: EdgeInsets.zero,
                                        value: done.contains(pos),
                                        title: const Text('Section travaillée'),
                                        onChanged: (v) => setState(() {
                                              if (v == true) {
                                                done.add(pos);
                                              } else {
                                                done.remove(pos);
                                              }
                                            })),
                                    Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          IconButton(
                                              tooltip: 'Section précédente',
                                              onPressed: pos > 0
                                                  ? () => move(pos - 1)
                                                  : null,
                                              icon: const Icon(
                                                  Icons.chevron_left)),
                                          Text(
                                              '${done.length} / ${parts.length}'),
                                          FilledButton(
                                              onPressed: pos + 1 < parts.length
                                                  ? () => move(pos + 1)
                                                  : () => Navigator.maybePop(
                                                      context),
                                              child: Text(pos + 1 < parts.length
                                                  ? 'Suivant'
                                                  : 'Terminer'))
                                        ])
                                  ])));
                    })));
      });
}
