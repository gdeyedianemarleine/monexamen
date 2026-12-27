import 'dart:convert';
import 'package:flutter/material.dart';
import 'workshops.dart' show Workshops;
import 'package:shared_preferences/shared_preferences.dart';

import 'account.dart' show account;
import 'answers.dart';
import 'book_exam_engine.dart' show scoreLabel;
import 'design.dart' show Reveal;
import 'leave_guard.dart';
import 'practice.dart' show PracticeQuestion;
import 'api_config.dart' show endpoint;
import 'catalog.dart' show titles;
import 'curriculum.dart' show statuses;
import 'main.dart' show Lesson, decodeLibrary;
import 'paper_feed.dart';
import 'paper_uri.dart';
import 'series.dart';
import 'study.dart' show study;
import 'learning_live_media.dart'
    if (dart.library.js_interop) 'learning_live_media_web.dart';

part 'learning_live_drills.dart';
part 'learning_live_sources.dart';

const learningRoutes = <int>{
  10,
  18,
  19,
  20,
  21,
  22,
  23,
  24,
  25,
  26,
  27,
  28,
  29,
  30,
  31,
  32,
  33,
  34,
  35,
  36,
  37,
  38,
  39,
  40,
  47,
  48,
  49,
  50
};
typedef _Doc = Map<String, dynamic>;

Widget liveLearning(
        int id, void Function(int) go, List<Map<String, dynamic>> rows,
        {Future<List<dynamic>> Function() paperFeed = loadPaperFeed}) =>
    _Learning(
        key: ValueKey((account.id, study.label, id)),
        id: id,
        go: go,
        paperFeed: paperFeed,
        rows: rows
            .where((r) => matchesSeries(r, study.exam, study.series))
            .toList());

const _purple = Color(0xff6746f6);
const _night = Color(0xff211c45);
String _text(dynamic value) => value is String ? value.trim() : '';
String _title(_Doc row) => _text(row['content']['title']);
String _subject(_Doc row) => _text(row['content']['subject']);
String _id(_Doc row) => row['id'].toString();
Iterable<_Doc> _blocks(_Doc row) =>
    (row['content']['blocks'] as List).whereType<_Doc>();
String _extract(_Doc row, String type) => _blocks(row)
    .where((b) => b['type'] == type)
    .map((b) => _text(b['data']?['text']))
    .where((s) => s.isNotEmpty)
    .join('\n\n');

class _Learning extends StatefulWidget {
  final int id;
  final Future<List<dynamic>> Function() paperFeed;
  final ValueChanged<int> go;
  final List<_Doc> rows;
  const _Learning(
      {super.key,
      required this.id,
      required this.go,
      required this.paperFeed,
      required this.rows});
  @override
  State<_Learning> createState() => _LearningState();
}

class _LearningState extends State<_Learning> {
  final owner = account.id;
  final track = study.label;
  int get id => widget.id;
  String get base => '$owner/campus/';
  String get scope => '${base}learning/$track/';
  bool get current =>
      mounted && owner != null && owner == account.id && track == study.label;
  final input = TextEditingController();
  final scroll = ScrollController();
  late SharedPreferences store;
  bool ready = false, failed = false, busy = false;
  String query = '', subject = '', format = '';
  _Doc? selected;
  int page = 0;
  List<_Doc> papers = [];
  late final bank = _questions(widget.rows);
  List<_Question> round = [];
  final outcomes = <String, bool>{};
  String? answer;
  bool hint = false, showCorrection = false;
  String? report;
  int position = 0;
  final timer = Stopwatch();
  String get notesKey =>
      '$owner/$endpoint/${selected!['id']}/${selected!['version']}/note';

  @override
  void initState() {
    super.initState();
    account.addListener(refresh);
    study.addListener(refresh);
    load();
  }

  @override
  void dispose() {
    account.removeListener(refresh);
    study.removeListener(refresh);
    input.dispose();
    scroll.dispose();
    timer.stop();
    super.dispose();
  }

  void refresh() {
    if (!mounted) return;
    if (!current) input.clear();
    setState(() {});
  }

  void update(VoidCallback change, {bool top = true}) {
    if (!current) return;
    setState(change);
    if (top && scroll.hasClients) scroll.jumpTo(0);
  }

  Future<void> load() async {
    if (!current) return;
    update(() {
      ready = false;
      failed = false;
    });
    try {
      store = await SharedPreferences.getInstance();
      if (!current) return;
      if (id >= 47 && id < 50) {
        final docs = await widget.paperFeed();
        if (!current) return;
        papers = docs
            .whereType<_Doc>()
            .where((p) =>
                p['kind'] == 'annale' &&
                matchesPaper(p, study.exam, study.series))
            .toList();
      }
      update(() => ready = true);
    } catch (_) {
      update(() => failed = true);
    }
  }

  void notify(String msg) {
    if (!current) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<bool> write(Future<bool> Function() action) async {
    if (busy || !current) return false;
    update(() => busy = true, top: false);
    try {
      if (await action()) return current;
    } catch (_) {
      // The caller still owns unsaved input.
    } finally {
      update(() => busy = false, top: false);
    }
    notify('Écriture locale impossible. Vérifie l’espace disponible.');
    return false;
  }

  List<String> saved(String key) => store.getStringList(key) ?? [];
  Future<void> toggle(String key, String value) async {
    final items = [...saved(key)];
    if (!items.remove(value)) items.insert(0, value);
    await write(() => store.setStringList(key, items));
  }

  Iterable<_Doc> records(String key) sync* {
    for (final item in saved(key)) {
      try {
        final value = jsonDecode(item);
        if (value is _Doc) yield value;
      } catch (_) {
        continue;
      }
    }
  }

  Future<bool> append(String key, _Doc entry) => write(() =>
      store.setStringList(key, [jsonEncode(entry), ...saved(key).take(59)]));
  void go(int to) {
    if (current) widget.go(to);
  }

  Future<void> read(_Doc row) async {
    if (!current || busy) return;
    final key = '${base}history';
    final ids = [_id(row), ...saved(key).where((v) => v != _id(row)).take(59)];
    await write(() => store.setStringList(key, ids));
    if (!current) return;
    final lesson = {...row};
    final reference = lesson['ref'];
    if (reference is Map &&
        (!statuses.containsKey(reference['status']) ||
            reference['urls'] is! List ||
            reference['scope'] is! String ||
            reference['topic'] is! String)) {
      lesson.remove('ref');
    }
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => Lesson(row: lesson, store: store)));
    refresh();
  }

  Widget action(String label, VoidCallback fn,
      {IconData icon = Icons.arrow_forward_rounded, bool primary = false}) {
    final child = Text(label, textAlign: TextAlign.center);
    return primary
        ? FilledButton.icon(
            onPressed: busy ? null : fn, icon: Icon(icon), label: child)
        : FilledButton.tonalIcon(
            onPressed: busy ? null : fn, icon: Icon(icon), label: child);
  }

  Widget link(int to) => action(titles[to - 1], () => go(to));
  Widget heading(String title, [String? detail]) => Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(colors: [_night, Color(0xff4e36b2)])),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(track,
            style: const TextStyle(
                color: Color(0xffe4dfff), fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(title,
            style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Colors.white)),
        if (detail != null) ...[
          const SizedBox(height: 8),
          Text(detail,
              style: const TextStyle(color: Colors.white, height: 1.35))
        ],
      ]));
  Widget tile(String name, String detail, VoidCallback? tap,
          {IconData icon = Icons.school_outlined, Widget? end}) =>
      Card(
          child: ListTile(
              leading: Icon(icon, color: _purple),
              title: Text(name),
              subtitle: detail.isEmpty ? null : Text(detail),
              trailing:
                  end ?? (tap == null ? null : const Icon(Icons.chevron_right)),
              onTap: tap));
  Widget search([String label = 'Rechercher']) => TextField(
      decoration: InputDecoration(
          labelText: label, prefixIcon: const Icon(Icons.search)),
      onChanged: (v) => update(() {
            query = v.trim().toLowerCase();
            page = 0;
          }, top: false));
  bool matches(String value) => value.toLowerCase().contains(query);
  Widget subjects(Iterable<String> names) => DropdownButtonFormField<String>(
      initialValue: subject,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Matière'),
      items: [
        for (final s in {'', ...names})
          DropdownMenuItem(
              value: s,
              child: Text(s.isEmpty ? 'Toutes les matières' : s,
                  overflow: TextOverflow.ellipsis))
      ],
      onChanged: (s) => update(() {
            subject = s ?? '';
            page = 0;
          }));
  bool accepts(_Doc row) =>
      (subject.isEmpty || subject == _subject(row)) &&
      matches(
          '${_title(row)} ${_subject(row)} ${row['content']['skill'] ?? ''}');
  List<Widget> paginate<T>(List<T> items, Widget Function(T) render,
      [String? empty]) {
    if (items.isEmpty)
      return [Text(empty ?? 'Aucun résultat pour cette sélection.')];
    const size = 12;
    final start = page * size < items.length ? page * size : 0;
    return [
      Text(
          '${start + 1}–${(start + size).clamp(0, items.length)} sur ${items.length}'),
      for (final item in items.skip(start).take(size)) render(item),
      if (items.length > size)
        Wrap(spacing: 8, children: [
          if (start > 0)
            action('Précédent', () => update(() => page--),
                icon: Icons.chevron_left),
          if (start + size < items.length)
            action('Suivant', () => update(() => page = start ~/ size + 1)),
        ])
    ];
  }

  List<_Doc> cached() {
    final result = <_Doc>[];
    for (final key
        in store.getKeys().where((k) => k.startsWith('${scope}free/'))) {
      try {
        final row = decodeLibrary(store.getString(key)!).single;
        if (row['reserved'] != true &&
            key == '${scope}free/${_id(row)}' &&
            matchesSeries(row, study.exam, study.series)) result.add(row);
      } catch (_) {
        continue;
      }
    }
    return result;
  }

  List<Widget> downloads() {
    final copies = cached();
    final available = widget.rows.where((r) => r['reserved'] != true).toList();
    final downloaded = copies.map(_id).toSet();
    return [
      heading('${copies.length} cours sur cet appareil',
          'Seuls les cours libres sont copiés. Tu peux les rouvrir sans réseau tant que ta session reste active.'),
      search(),
      if (copies.isNotEmpty) ...[
        for (final row in copies.where(accepts))
          tile(_title(row), '${_subject(row)} · version ${row['version']}',
              () => read(row),
              icon: Icons.offline_pin_outlined,
              end: IconButton(
                  tooltip: 'Retirer la copie',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: busy
                      ? null
                      : () => write(
                          () => store.remove('${scope}free/${_id(row)}')))),
      ],
      const Divider(),
      ...paginate(
          available
              .where((r) =>
                  accepts(r) &&
                  !copies.any(
                      (c) => _id(c) == _id(r) && c['version'] == r['version']))
              .toList(),
          (row) => tile(
                  _title(row),
                  downloaded.contains(_id(row))
                      ? 'Mettre à jour'
                      : 'Télécharger · ${_subject(row)}', () async {
                final payload = jsonEncode({
                  'lessons': [row]
                });
                if (await write(
                    () => store.setString('${scope}free/${_id(row)}', payload)))
                  notify('Copie disponible sur cet appareil.');
              }, icon: Icons.download_outlined),
          'Aucun autre cours libre à télécharger.'),
    ];
  }

  List<Widget> course() {
    if (id == 20) return downloads();
    final favorite = '${base}favorites';
    final ids = saved(id == 19 ? '${base}history' : favorite);
    final rows = widget.rows.where(accepts).toList();
    if (id == 18 || id == 19) {
      rows.removeWhere((r) => !ids.contains(_id(r)));
      rows.sort((a, b) => ids.indexOf(_id(a)).compareTo(ids.indexOf(_id(b))));
    }
    if (id == 21)
      return [
        heading('Tes matières',
            'Choisis une discipline pour retrouver ses chapitres.'),
        search('Matière ou notion'),
        for (final s in rows.map(_subject).toSet())
          tile(s, '${rows.where((r) => _subject(r) == s).length} cours',
              () => update(() => subject = s)),
        if (subject.isNotEmpty) ...[
          action('Toutes les matières', () => update(() => subject = ''),
              icon: Icons.arrow_back),
          ...paginate(
              rows,
              (row) => tile(_title(row), _text(row['content']['skill']),
                  () => read(row))),
        ],
        if (rows.isEmpty) const Text('Aucun cours pour cette sélection.'),
      ];
    if (id == 28 && selected != null)
      return [
        heading(_title(selected!),
            'Note locale, liée à cette version du cours. Évite les données personnelles.'),
        TextField(
            controller: input,
            minLines: 5,
            maxLines: 12,
            maxLength: 3000,
            decoration: const InputDecoration(labelText: 'Mes notes')),
        action('Enregistrer', () async {
          final value = input.text.trim();
          if (await write(() => value.isEmpty
              ? store.remove(notesKey)
              : store.setString(notesKey, value))) {
            notify(value.isEmpty ? 'Note effacée' : 'Note enregistrée');
            update(() => selected = null);
          }
        }, primary: true, icon: Icons.save_outlined),
        action('Annuler', () => update(() => selected = null),
            icon: Icons.close),
      ];
    String note(_Doc row) =>
        store.getString(
            '$owner/$endpoint/${row['id']}/${row['version']}/note') ??
        '';
    if (id == 28)
      rows.sort(
          (a, b) => (note(b).isEmpty ? 0 : 1) - (note(a).isEmpty ? 0 : 1));
    if (id == 27) rows.removeWhere((r) => _extract(r, 'summary').isEmpty);
    if (id == 29) rows.removeWhere((r) => !bank.any((q) => q.row == r));
    return [
      heading(
          switch (id) {
            18 => 'Mes cours favoris',
            19 => 'Reprendre une lecture',
            22 => 'Par chapitre',
            23 => 'Commencer le cours',
            27 => 'L’essentiel à retenir',
            28 => 'Mon carnet',
            29 => 'Teste tes acquis',
            _ => 'Mes cours'
          },
          id == 29
              ? 'Sélectionne un cours pour répondre à ses questions.'
              : null),
      search(),
      subjects(widget.rows.map(_subject)),
      ...paginate(rows, (row) {
        final title = _title(row), name = _subject(row);
        if (id == 27)
          return Card(
              child: ExpansionTile(
                  key: ValueKey(_id(row)),
                  title: Text(title),
                  subtitle: Text(name),
                  childrenPadding: const EdgeInsets.all(16),
                  children: [
                SelectableText(_extract(row, 'summary')),
                action('Ouvrir le cours', () => read(row))
              ]));
        if (id == 28)
          return tile(
              title,
              note(row).isEmpty ? name : note(row),
              () => update(() {
                    selected = row;
                    input.text = note(row);
                  }),
              icon: Icons.edit_note);
        if (id == 29)
          return tile(title, name, () => start(bank.where((q) => q.row == row)),
              icon: Icons.quiz_outlined);
        final liked = saved(favorite).contains(_id(row));
        return tile(
            title,
            id == 22
                ? '$name · ${_blocks(row).length} étapes\n${_text(row['content']['skill'])}'
                : name,
            () => read(row),
            icon: id == 19 ? Icons.history : Icons.menu_book,
            end: IconButton(
                tooltip: liked ? 'Retirer des favoris' : 'Ajouter aux favoris',
                onPressed: () => toggle(favorite, _id(row)),
                icon: Icon(liked ? Icons.bookmark : Icons.bookmark_outline)));
      }),
      if (id == 18 || id == 19) link(23),
      if (id == 29) link(30),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      if (!current)
        const Text('Session terminée. Rouvre ton espace.')
      else if (failed) ...[
        const Text('Chargement impossible. Vérifie la connexion.'),
        action('Réessayer', load)
      ] else if (!ready)
        const Center(child: CircularProgressIndicator())
      else if (id >= 47)
        ...annales()
      else if (id == 26)
        linkToWorkshops()
      else if (id >= 24 && id <= 25)
        ...media()
      else if (round.isNotEmpty)
        ...session()
      else if (id == 10 || id >= 30)
        ...exercises()
      else
        ...course()
    ];
    return Scaffold(
        appBar: AppBar(
            title: Text(titles[id - 1], overflow: TextOverflow.ellipsis)),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 790),
                    child: ListView.separated(
                        controller: scroll,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 42),
                        itemCount: children.length,
                        itemBuilder: (_, i) => children[i],
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: 12))))));
  }
}
