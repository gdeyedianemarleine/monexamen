import 'dart:async' show unawaited;
import 'bank_sync.dart' show startBankSync;
import 'capsules.dart' show capsuleForLesson;
import 'lab3d.dart';
import 'practice.dart';
import 'welcome.dart';
import 'campus.dart';
import 'student.dart' show recordLiveResult, enableOfflineProgress;
import 'design.dart';
import 'curriculum.dart';
import 'account.dart';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'api_config.dart';
import 'offline_catalog.dart';
export 'api_config.dart' show endpoint;
import 'directory.dart';
import 'lesson_view.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

typedef Json = Map<String, dynamic>;
const pilot = bool.fromEnvironment('MISSION_PILOT');
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  lessonIllustration = capsuleForLesson;
  if (offline) unawaited(startBankSync());
  runApp(MaterialApp(
    title: 'MISSION BEPC & BAC',
    theme: missionTheme(),
    debugShowCheckedModeBanner: false,
    // « Retour », « Fermer » : les libellés du système en français.
    locale: const Locale('fr'),
    supportedLocales: const [Locale('fr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: live || offline
        ? const WelcomeFlow(child: Campus())
        : pilot
            ? const Library()
            : Directory(library: (_) => const Library()),
  ));
}

const headings = {
  'situation': 'Situation d’apprentissage',
  'objective': 'Objectif',
  'prior': 'Prérequis',
  'discovery': 'Découverte',
  'text': 'Explication',
  'definition': 'Définition',
  'example': 'Exemple résolu',
  'guided': 'Exercice guidé',
  'card': 'Carte mémoire',
  'scale': 'Proportionnalité',
  'practice': 'Application',
  'summary': 'Synthèse',
  'choice': 'QCM',
  'boolean': 'Vrai ou faux',
  'gap': 'Texte à trous',
  'remedy': 'Remédiation',
  'lab': 'Laboratoire interactif',
  'next': 'Pour aller plus loin',
};

List<Json> decodeLibrary(String raw) {
  final body = jsonDecode(raw) as Json;
  if (body['role'] != null) throw const FormatException();
  final rows = (body['lessons'] as List).cast<Json>();
  for (final row in rows) {
    final doc = row['content'] as Json;
    if (doc['schema'] != 1 || (doc['blocks'] as List).isEmpty) {
      throw const FormatException();
    }
    for (final b in doc['blocks']) {
      if (b['schema'] != 1 ||
          !headings.containsKey(b['type']) ||
          (b['type'] == 'lab' &&
              !labNames.containsKey(b['settings']['model']))) {
        throw const FormatException();
      }
    }
  }
  return rows;
}

class Library extends StatefulWidget {
  const Library({super.key});
  @override
  State<Library> createState() => _LibraryState();
}

class _LibraryState extends State<Library> {
  List<Json> rows = [], samples = [];
  List<Json> progression = [];
  String subject = '', level = '', query = '', status = '';
  bool matches(Json row) =>
      (subject.isEmpty || row['content']['subject'] == subject) &&
      (level.isEmpty || row['content']['level'] == level) &&
      (status.isEmpty || row['ref']?['status'] == status) &&
      [row['content']['title'], row['content']['skill'], row['ref']?['topic']]
          .join(' ')
          .toLowerCase()
          .contains(query.trim().toLowerCase());
  bool busy = true;
  String message = '';
  SharedPreferences? store;

  @override
  void initState() {
    super.initState();
    if (live) account.addListener(clearPrivate);
    load();
  }

  void clearPrivate() {
    if (mounted)
      setState(() {
        rows = rows.where((r) => r['reserved'] != true).toList();
        subject = '';
      });
  }

  @override
  void dispose() {
    account.removeListener(clearPrivate);
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      busy = true;
      message = '';
    });
    try {
      store = await SharedPreferences.getInstance();
      if (offline) {
        rows = await offlineRows();
        return;
      }
      if (!pilot && !live && samples.isEmpty) {
        final data = await rootBundle.loadString('assets/lessons.json');
        final ref =
            jsonDecode(await rootBundle.loadString('assets/curriculum.json'));
        progression = (ref['progression'] as List).cast<Json>();
        final docs = (jsonDecode(data) as List).cast<Json>();
        if (!mounted) return;
        setState(() {
          samples = [
            for (final doc in docs)
              {
                'id': "model-${doc['subject']}-${doc['title']}",
                'version': 1,
                'content': doc,
                'ref': ref['lessons'][doc['title']],
              }
          ];
        });
      }
      final res = await http
          .get(Uri.parse(endpoint))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) throw Exception();
      final raw = utf8.decode(res.bodyBytes);
      rows = decodeLibrary(raw);
      if (live && account.id != null) {
        final owner = account.id;
        try {
          final paid = await account.premium();
          if (!mounted || owner != account.id) return;
          if (paid.statusCode == 200) {
            rows = [
              ...rows,
              for (final row in decodeLibrary(utf8.decode(paid.bodyBytes)))
                {...row, 'reserved': true}
            ];
          } else if (paid.statusCode != 403) {
            message =
                'Accès au pass indisponible. Actualise ou reconnecte-toi.';
          }
        } catch (_) {
          message = 'Impossible de vérifier le pass. Réessaie dans un instant.';
        }
      }
      if (!pilot && !live && !await store!.setString(endpoint, raw)) {
        message = 'Copie locale indisponible.';
      }
    } catch (e) {
      if (pilot || live || offline) rows = [];
      message = e is FormatException
          ? 'Format incompatible. Vérifie la version du lecteur.'
          : 'Synchronisation indisponible.';
      final cached =
          pilot || live || offline ? null : store?.getString(endpoint);
      if (cached != null) {
        try {
          rows = decodeLibrary(cached);
          message += ' Dernière copie locale.';
        } catch (_) {
          message += ' Cache illisible.';
        }
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mes leçons'), actions: [
          IconButton(
              onPressed: busy ? null : load,
              tooltip: 'Actualiser',
              icon: const Icon(Icons.refresh)),
        ]),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          if (busy) const LinearProgressIndicator(),
          if (live)
            const Padding(
                padding: EdgeInsets.only(bottom: 14),
                child: Text(
                    'Révisions MISSION • Les références DPFC indiquent les notions étudiées. Ces activités ne sont pas des épreuves officielles.')),
          if (message.isNotEmpty) Text(message),
          TextField(
              decoration: const InputDecoration(
                  labelText: 'Titre, notion ou compétence',
                  prefixIcon: Icon(Icons.search)),
              onChanged: (v) => setState(() => query = v)),
          DropdownButton<String>(
              isExpanded: true,
              value: subject,
              items: [
                const DropdownMenuItem(
                    value: '', child: Text('Toutes les disciplines')),
                for (final name
                    in [...samples, ...rows]
                        .map((r) => r['content']['subject'] as String)
                        .toSet()
                        .union({subject})
                      ..remove(''))
                  DropdownMenuItem(
                      value: name,
                      child: Text(name, overflow: TextOverflow.ellipsis))
              ],
              onChanged: (v) => setState(() => subject = v ?? '')),
          Wrap(spacing: 8, children: [
            for (final exam in ['', 'BEPC', 'BAC'])
              ChoiceChip(
                  label: Text(exam.isEmpty ? 'Tous' : exam),
                  selected: exam == level,
                  onSelected: (_) => setState(() => level = exam))
          ]),
          if (!pilot && !live && !offline)
            DropdownButton<String>(
                value: status,
                isExpanded: true,
                items: [
                  const DropdownMenuItem(
                      value: '', child: Text('Tous les cours')),
                  for (final e in statuses.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value))
                ],
                onChanged: (v) => setState(() => status = v ?? '')),
          if (!pilot && !live && !offline)
            OutlinedButton.icon(
                onPressed: progression.isEmpty
                    ? null
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => Progression(
                                    progression
                                        .where((m) =>
                                            (level.isEmpty ||
                                                m['level'] == level) &&
                                            (subject.isEmpty ||
                                                m['subject'] == subject))
                                        .toList(), onStudy: (title) {
                                  final row = samples.firstWhere((entry) =>
                                      entry['content']['title'] == title);
                                  Navigator.of(context).push(MaterialPageRoute(
                                      builder: (_) =>
                                          Lesson(row: row, store: store!)));
                                }))),
                icon: const Icon(Icons.menu_book),
                label: const Text('Progressions DPFC')),
          if (!busy && ![...rows, ...samples].any(matches))
            Text(live && rows.isEmpty && message.isEmpty
                ? 'Les cours sont en attente de validation. Les annales et le laboratoire sont accessibles depuis l’accueil.'
                : 'Aucune leçon pour cette sélection.'),
          for (final collection in [rows, samples]) ...[
            if (collection.any(matches))
              Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                      identical(collection, rows)
                          ? 'Leçons publiées'
                          : 'Cours modèles · À relire avant publication',
                      style: Theme.of(context).textTheme.titleMedium)),
            for (final row in collection.where(matches))
              Card(
                  child: ListTile(
                leading: row['reserved'] == true
                    ? const Icon(Icons.workspace_premium)
                    : null,
                title: Text(row['content']['title']),
                subtitle: Text(
                    "${row['content']['subject']} · ${row['content']['level']}\n${statuses[row['ref']?['status']] ?? 'Publié'}"),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => Lesson(row: row, store: store!))),
              )),
          ],
        ]),
      );
}

bool remembersLessons(SharedPreferences store) {
  try {
    final raw = store.getString('student.v2.guest');
    return raw != null &&
        (jsonDecode(raw)['flags'] as List).contains('rememberGuest');
  } catch (_) {
    return false;
  }
}

class Lesson extends StatefulWidget {
  final Json row;
  final SharedPreferences store;
  const Lesson({super.key, required this.row, required this.store});
  @override
  State<Lesson> createState() => _LessonState();
}

class _LessonState extends State<Lesson> {
  Json get doc => widget.row['content'];
  List<Json> get blocks => (doc['blocks'] as List).cast<Json>();
  final String? _profile = account.id;
  bool saved = false, saving = false;
  bool get remember => _profile != null
      ? _profile == account.id
      : remembersLessons(widget.store);

  Future<void> enableSaving() async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                scrollable: true,
                title: const Text('Reprendre plus tard ?'),
                content: const Text(
                    'Mémoriser mes étapes, mes essais et mes notes sur ce téléphone. Ces données locales ne sont pas chiffrées. Tu peux désactiver la mémorisation dans les préférences du profil.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Annuler')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Activer'))
                ]));
    if (yes != true || !mounted) return;
    final ok = await enableOfflineProgress();
    if (!mounted) return;
    if (ok) {
      setState(() {});
      checkpoint();
    }
    if (!ok) missionToast(context, 'Sauvegarde indisponible');
  }

  void checkpoint() {
    if (!remember) return;
    widget.store.setString(key, blocks[index]['id']);
    if (offline)
      widget.store.setString(
          '$key/attempt',
          jsonEncode({
            'checks': results,
            'saved': saved,
            'given': given,
            'seen': seen.toList(),
            'full': full,
          }));
  }

  void answer(Json block, bool correct, Object value) {
    if (saving || results.containsKey(block['id'])) return;
    FocusScope.of(context).unfocus();
    setState(() {
      results[block['id']] = correct;
      given[block['id']] = value;
      seen.add(block['id']);
      if (full) index = blocks.indexOf(block);
    });
    checkpoint();
  }

  String get key =>
      "${_profile == null ? '' : '$_profile/'}$endpoint/${widget.row['id']}/${widget.row['version']}";
  int index = 0, attempt = 0;
  bool forward = true, full = lessonFullPage, jumping = false;
  final results = <String, bool>{};
  final given = <String, Object>{};
  final seen = <String>{};
  final scroll = ScrollController();
  final viewport = GlobalKey();
  late final anchors = [for (final _ in blocks) GlobalKey()];

  @override
  void initState() {
    super.initState();
    if (live) account.addListener(_onSessionChanged);
    final resume = remember ? widget.store.getString(key) : null;
    final found = blocks.indexWhere((b) => b['id'] == resume);
    if (found >= 0) {
      index = found;
      seen.addAll(blocks.take(found).map((b) => b['id'] as String));
      if (offline) restoreAttempt();
    }
    if (!full) seen.add(blocks[index]['id']);
    scroll.addListener(track);
    if (full) openAnchor(index, animate: false);
  }

  void restoreAttempt() {
    try {
      final data = jsonDecode(widget.store.getString('$key/attempt') ?? '{}');
      if (data is! Map) return;
      final checks = data['checks'], values = data['given'];
      for (final block in blocks) {
        final id = block['id'] as String;
        if (checks is! Map || checks[id] is! bool) continue;
        results[id] = checks[id];
        final value = values is Map ? values[id] : null;
        if (value is String || value is int) given[id] = value;
      }
      saved = data['saved'] == true;
      if (data['full'] is bool) full = data['full'];
      if (data['seen'] case final List known) {
        seen
          ..clear()
          ..addAll(blocks
              .map((b) => b['id'] as String)
              .where((id) => known.contains(id)));
      }
    } on FormatException {
      /* Keep the valid step when a draft is damaged. */
    }
  }

  void _onSessionChanged() {
    if (mounted && account.id != _profile) setState(() {});
  }

  @override
  void dispose() {
    account.removeListener(_onSessionChanged);
    scroll.dispose();
    super.dispose();
  }

  void go(int position) {
    FocusScope.of(context).unfocus();
    setState(() {
      forward = position >= index;
      index = position.clamp(0, blocks.length - 1);
      if (!full) seen.add(blocks[index]['id']);
    });
    if (full) {
      openAnchor(index);
    } else if (scroll.hasClients) {
      scroll.jumpTo(0);
    }
    checkpoint();
  }

  /// En page complète, retient les parties réellement parcourues.
  void track() {
    if (!full || jumping || !mounted) return;
    final area = viewport.currentContext?.findRenderObject();
    if (area is! RenderBox || !area.hasSize) return;
    final height = area.size.height;
    int here = 0, viewed = seen.length;
    for (final (i, anchor) in anchors.indexed) {
      final box = anchor.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) continue;
      final top = box.localToGlobal(Offset.zero, ancestor: area).dy;
      final bottom = top + box.size.height;
      if (top <= 120) here = i;
      if (bottom > 0 && (bottom <= height || top < height * .4)) {
        seen.add(blocks[i]['id']);
      }
    }
    if (scroll.hasClients &&
        scroll.offset > 0 &&
        scroll.offset >= scroll.position.maxScrollExtent) {
      here = blocks.length - 1;
    }
    if (here == index && viewed == seen.length) return;
    setState(() => index = here);
    checkpoint();
  }

  void openAnchor(int position, {bool animate = true}) {
    jumping = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final target = mounted ? anchors[position].currentContext : null;
      if (target != null && position > 0) {
        await Scrollable.ensureVisible(target,
            alignment: .02,
            curve: Curves.easeInOutCubic,
            duration: !animate || MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 380));
      } else if (target != null && scroll.hasClients) {
        scroll.jumpTo(0);
      }
      jumping = false;
      if (mounted) track();
    });
  }

  void setMode(bool value) {
    if (value == full) return;
    lessonFullPage = value;
    setState(() {
      full = value;
      if (!full) seen.add(blocks[index]['id']);
    });
    if (full) {
      openAnchor(index, animate: false);
    } else if (scroll.hasClients) {
      scroll.jumpTo(0);
    }
    checkpoint();
  }

  void retry(Json block) {
    setState(() {
      results.remove(block['id']);
      given.remove(block['id']);
      saved = false;
    });
    go(blocks.indexOf(block));
  }

  Future<void> restart() async {
    if (results.isNotEmpty && !saved) {
      final yes = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
                  scrollable: true,
                  title: const Text('Recommencer la leçon ?'),
                  content: const Text(
                      'Tes réponses à cette leçon seront effacées. Tes notes sont conservées.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Garder mes réponses')),
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Effacer et recommencer'))
                  ]));
      if (yes != true || !mounted) return;
    }
    setState(() {
      results.clear();
      given.clear();
      seen.clear();
      saved = false;
      attempt++;
    });
    go(0);
  }

  Future<void> saveResult(int score, int total) async {
    setState(() => saving = true);
    final ok = await recordLiveResult(_profile, doc, score, total);
    if (!mounted) return;
    setState(() {
      saved = ok;
      saving = false;
    });
    if (offline && ok) checkpoint();
    missionToast(
        context,
        ok
            ? 'Retrouve ce score dans Mes résultats.'
            : 'Enregistrement indisponible.');
  }

  Future<void> openOutline() async {
    final target = await showModalBottomSheet<Object>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
            ? AnimationStyle.noAnimation
            : null,
        constraints: BoxConstraints(
            maxWidth: 640, maxHeight: MediaQuery.sizeOf(context).height * .86),
        builder: (ctx) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Sommaire',
                                style: Theme.of(ctx).textTheme.titleLarge),
                            const SizedBox(height: 4),
                            Text(progress),
                            const SizedBox(height: 8),
                            LessonModePicker(
                                full, (value) => Navigator.pop(ctx, value)),
                          ])),
                  const SizedBox(height: 8),
                  LessonOutline(
                      blocks: blocks,
                      seen: seen,
                      results: results,
                      current: index,
                      onOpen: (i) => Navigator.pop(ctx, i)),
                ])));
    if (!mounted || saving) return;
    if (target is bool) setMode(target);
    if (target is int) go(target);
  }

  Future<void> editNote() async {
    final noteKey = '$key/note';
    String note = widget.store.getString(noteKey) ?? '';
    final next = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (context) => SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
                22, 0, 22, MediaQuery.viewInsetsOf(context).bottom + 24),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Mes notes', style: Theme.of(context).textTheme.titleLarge),
              Text(doc['title']),
              const SizedBox(height: 16),
              TextFormField(
                  initialValue: note,
                  minLines: 4,
                  maxLines: 8,
                  maxLength: 3000,
                  decoration:
                      const InputDecoration(hintText: 'Ce que je retiens…'),
                  onChanged: (v) => note = v),
              const Text(
                  'Sur cet appareil uniquement. Évite les informations personnelles.'),
              const SizedBox(height: 12),
              FilledButton(
                  onPressed: () => Navigator.pop(context, note.trim()),
                  child: const Text('Enregistrer'))
            ])));
    if (!mounted || next == null || account.id != _profile) return;
    if (!remember) {
      missionToast(context,
          'Note non enregistrée. Active la mémorisation dans les préférences.');
      return;
    }
    final ok = next.isEmpty
        ? await widget.store.remove(noteKey)
        : await widget.store.setString(noteKey, next);
    if (mounted)
      missionToast(
          context,
          ok
              ? (next.isEmpty ? 'Note effacée' : 'Note enregistrée')
              : 'Enregistrement indisponible');
  }

  static int pointsOf(Json block) => block['settings']['points'] ?? 0;
  static bool asks(Json block) =>
      const {'choice', 'boolean', 'gap'}.contains(block['type']);
  List<Json> get questions => blocks.where(asks).toList();
  String get progress {
    final count = seen.length, right = results.values.where((r) => r).length;
    final all = questions.length;
    return [
      '$count sur ${blocks.length} ${count > 1 ? 'étapes vues' : 'étape vue'}',
      if (all > 0)
        '$right sur $all ${all > 1 ? 'questions réussies' : 'question réussie'}',
    ].join(' · ');
  }

  Widget block(Json b) => LessonBlockCard(
      block: b,
      doc: doc,
      activity: LessonActivity.types.contains(b['type'])
          ? LessonActivity(
              key: ValueKey((b['id'], attempt)),
              block: b,
              subject: doc['subject'],
              correct: results[b['id']],
              given: given[b['id']],
              onAnswer: (ok, value) => answer(b, ok, value))
          : null);

  Widget spaced(Widget child) =>
      Padding(padding: const EdgeInsets.only(bottom: 14), child: child);

  List<Widget> resources() => [
        if ((live || offline) && doc['subject'] == 'Physique-Chimie')
          spaced(OutlinedButton.icon(
              icon: const Icon(Icons.view_in_ar),
              label: const Text('Expérimenter en 3D'),
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const Lab3D())))),
        if (widget.row['ref'] case final Json ref)
          spaced(ExpansionTile(
              title: Text(statuses[ref['status']] ?? 'Référence du cours'),
              subtitle: Text(ref['scope']?.toString() ?? ''),
              children: [
                Text(ref['topic']?.toString() ?? ''),
                if (ref['urls'] is List)
                  for (final url in (ref['urls'] as List).whereType<String>())
                    SourceLink(url),
              ])),
      ];

  List<Widget> ending(int score, int total) => [
        if (questions.isNotEmpty)
          spaced(LessonReport(
              key: ValueKey(('report', attempt)),
              score: score,
              total: total,
              questions: questions.length,
              answered:
                  questions.where((q) => results.containsKey(q['id'])).length,
              right: questions.where((q) => results[q['id']] == true).length)),
        for (final item in questions)
          if (results[item['id']] != true)
            ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                leading: Icon(results.containsKey(item['id'])
                    ? Icons.refresh
                    : Icons.help_outline),
                title: Text(results.containsKey(item['id'])
                    ? 'Réessayer cette question'
                    : 'Question à compléter'),
                subtitle: Text(item['data']['text'],
                    maxLines: 2, overflow: TextOverflow.ellipsis),
                onTap: saving ? null : () => retry(item)),
        const SizedBox(height: 8),
        if ((live || offline) && total > 0) ...[
          spaced(OutlinedButton.icon(
              icon: const Icon(Icons.sports_esports_outlined),
              label: const Text('Revoir cette leçon en jouant'),
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => Practice(
                          rows: [widget.row],
                          kind: 'Jeux',
                          subject: doc['subject']))))),
          if (remember)
            spaced(FilledButton.tonalIcon(
                icon: Icon(saved
                    ? Icons.check_circle_outline
                    : Icons.bookmark_add_outlined),
                label: Text(
                    saved ? 'Résultat enregistré' : 'Enregistrer mon résultat'),
                onPressed: saved ||
                        saving ||
                        blocks.any((item) =>
                            pointsOf(item) > 0 &&
                            !results.containsKey(item['id']))
                    ? null
                    : () => saveResult(score, total)))
          else if (offline)
            spaced(TextButton.icon(
                onPressed: enableSaving,
                icon: const Icon(Icons.bookmark_add_outlined),
                label: const Text('Activer la reprise et les résultats')))
          else
            spaced(const Text(
                'Active la mémorisation dans les préférences pour conserver ce score.')),
        ],
        spaced(FilledButton.icon(
            onPressed: saving ? null : () => Navigator.maybePop(context),
            icon: const Icon(Icons.done),
            label: const Text('Terminer la séance'))),
      ];

  @override
  Widget build(BuildContext context) {
    if (live && account.id != _profile) {
      return Scaffold(
          appBar: AppBar(),
          body: const Center(
              child: Text('Session terminée. Rouvre la bibliothèque.')));
    }
    int score = 0, total = 0;
    for (final item in blocks) {
      total += pointsOf(item);
      if (results[item['id']] == true) score += pointsOf(item);
    }
    final last = index == blocks.length - 1;
    final still = MediaQuery.disableAnimationsOf(context);
    final status = [
      full ? 'Page complète' : 'Étape ${index + 1} / ${blocks.length}',
      if (total > 0) '$score / $total pts',
    ].join(' · ');
    return Scaffold(
      appBar: AppBar(title: Text(doc['title']), actions: [
        if (offline && !remember)
          IconButton(
              tooltip: 'Activer la reprise',
              onPressed: enableSaving,
              icon: const Icon(Icons.bookmark_add_outlined)),
        if (live || offline && remember)
          IconButton(
              tooltip: 'Notes du cours',
              onPressed: editNote,
              icon: const Icon(Icons.edit_note_rounded)),
        IconButton(
            tooltip: 'Sommaire de la leçon',
            onPressed: saving ? null : openOutline,
            icon: const Icon(Icons.toc_rounded)),
      ]),
      body: Center(
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: Column(children: [
                Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(status),
                          const SizedBox(height: 8),
                          TweenAnimationBuilder<double>(
                              tween: Tween(
                                  begin: 0,
                                  end: (full ? seen.length : index + 1) /
                                      blocks.length),
                              duration: still
                                  ? Duration.zero
                                  : const Duration(milliseconds: 420),
                              curve: Curves.easeOutCubic,
                              builder: (_, value, child) =>
                                  LinearProgressIndicator(
                                      value: value,
                                      semanticsLabel:
                                          'Progression dans la leçon')),
                        ])),
                Expanded(
                    child: SingleChildScrollView(
                        key: viewport,
                        controller: scroll,
                        padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                        child: full
                            ? wholePage(score, total)
                            : singleStep(score, total, still))),
              ]))),
      bottomNavigationBar: full
          ? null
          : SafeArea(
              child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 780),
                      child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                          child: Row(children: [
                            Expanded(
                                flex: 2,
                                child: OutlinedButton(
                                    onPressed: index == 0 || saving
                                        ? null
                                        : () => go(index - 1),
                                    child: const FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text('Retour')))),
                            const SizedBox(width: 12),
                            Expanded(
                                flex: 3,
                                child: last
                                    ? OutlinedButton(
                                        onPressed: saving ? null : restart,
                                        child: const FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text('Recommencer')))
                                    : FilledButton(
                                        onPressed:
                                            saving ? null : () => go(index + 1),
                                        child: const FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text('Suivant')))),
                          ]))))),
    );
  }

  Widget wholePage(int score, int total) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LessonHeader(doc),
        const SizedBox(height: 10),
        LessonModePicker(full, setMode),
        const SizedBox(height: 10),
        spaced(Card(
            child: ExpansionTile(
                leading: const Icon(Icons.toc_rounded),
                title: const Text('Aller à une partie'),
                subtitle: Text(progress),
                children: [
              LessonOutline(
                  blocks: blocks,
                  seen: seen,
                  results: results,
                  current: index,
                  onOpen: go)
            ]))),
        for (final (i, b) in blocks.indexed)
          KeyedSubtree(key: anchors[i], child: spaced(block(b))),
        ...resources(),
        ...ending(score, total),
        spaced(OutlinedButton(
            onPressed: saving ? null : restart,
            child: const Text('Recommencer'))),
      ]);

  Widget singleStep(int score, int total, bool still) {
    final current = ValueKey((index, attempt));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (index == 0) ...[
        LessonHeader(doc),
        const SizedBox(height: 10),
        LessonModePicker(full, setMode),
        const SizedBox(height: 10),
      ],
      AnimatedSwitcher(
          duration: still ? Duration.zero : const Duration(milliseconds: 240),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (child, previous) =>
              Stack(alignment: Alignment.topCenter, children: [
                for (final old in previous)
                  Positioned(top: 0, left: 0, right: 0, child: old),
                if (child != null) child
              ]),
          transitionBuilder: (child, animation) {
            final side = (child.key == current) == forward ? .08 : -.08;
            return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                    position: Tween(begin: Offset(side, 0), end: Offset.zero)
                        .animate(animation),
                    child: child));
          },
          child:
              KeyedSubtree(key: current, child: spaced(block(blocks[index])))),
      if (index == 0 || index == blocks.length - 1) ...resources(),
      if (index == blocks.length - 1) ...ending(score, total),
    ]);
  }
}
