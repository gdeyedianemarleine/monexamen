import 'dart:async' show unawaited;
import 'bank_sync.dart' show startBankSync;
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
import 'api_config.dart';
import 'offline_catalog.dart';
export 'api_config.dart' show endpoint;
import 'directory.dart';
import 'lab.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

typedef Json = Map<String, dynamic>;
const pilot = bool.fromEnvironment('MISSION_PILOT');
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (offline) unawaited(startBankSync());
  runApp(MaterialApp(
    title: 'MISSION BEPC & BAC',
    theme: missionTheme(),
    debugShowCheckedModeBanner: false,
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
          '$key/attempt', jsonEncode({'checks': results, 'saved': saved}));
  }

  void answer(String id, bool correct) {
    setState(() => results[id] = correct);
    if (offline) checkpoint();
  }

  String get key =>
      "${_profile == null ? '' : '$_profile/'}$endpoint/${widget.row['id']}/${widget.row['version']}";
  int index = 0;
  double quantity = 3;
  bool flipped = false;
  final results = <String, bool>{};
  final response = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (live) account.addListener(_onSessionChanged);
    final resume = remember ? widget.store.getString(key) : null;
    final found = blocks.indexWhere((b) => b['id'] == resume);
    if (found >= 0) {
      index = found;
      if (offline) {
        try {
          final data =
              jsonDecode(widget.store.getString('$key/attempt') ?? '{}');
          final checks = data is Map ? data['checks'] : null;
          if (checks is Map) {
            for (final block in blocks) {
              final answer = checks[block['id']];
              if (answer is bool) results[block['id']] = answer;
            }
            saved = data['saved'] == true;
          }
        } on FormatException {
          /* Keep the valid step when a draft is damaged. */
        }
      }
    }
  }

  void _onSessionChanged() {
    if (mounted && account.id != _profile) setState(() {});
  }

  @override
  void dispose() {
    account.removeListener(_onSessionChanged);
    response.dispose();
    super.dispose();
  }

  void go(int position) {
    setState(() {
      if (position == blocks.length) {
        results.clear();
        saved = false;
      }
      index = position % blocks.length;
      quantity = 3;
      flipped = false;
      response.clear();
    });
    checkpoint();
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
    if (!mounted || next == null || account.id != _profile || !remember) return;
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

  Widget activity(Json b) {
    final Json d = b['data'];
    final String id = b['id'];
    final correct = results[id];
    if (correct != null) {
      final answer =
          d['options'] == null ? d['answer'] : d['options'][d['answer']];
      return Reveal(
          child: Card(
              color:
                  correct ? const Color(0xffdaf6ec) : const Color(0xffffeed1),
              child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                      "${correct ? 'Bravo !' : 'À revoir'}\n$answer\n${d['feedback']}"))));
    }
    switch (b['type']) {
      case 'lab':
        return ScienceLab(model: b['settings']['model']);
      case 'card':
        return OutlinedButton(
            onPressed: () => setState(() => flipped = !flipped),
            child: Text(flipped ? d['answer'] : 'Retourner la carte'));
      case 'scale':
        final int factor = b['settings']['factor'];
        return Column(children: [
          Slider(
              min: 1,
              max: 10,
              divisions: 9,
              value: quantity,
              onChanged: (v) => setState(() => quantity = v)),
          Text('${quantity.round()} × $factor = ${quantity.round() * factor}'),
        ]);
      case 'gap':
        return Column(children: [
          TextField(
              controller: response,
              decoration: const InputDecoration(labelText: 'Ta réponse')),
          FilledButton(
              onPressed: () => answer(
                  id,
                  response.text.trim().toLowerCase() ==
                      (d['answer'] as String).trim().toLowerCase()),
              child: const Text('Vérifier')),
        ]);
      case 'choice':
      case 'boolean':
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final entry in (d['options'] as List).asMap().entries)
                OutlinedButton(
                    onPressed: () => answer(id, entry.key == d['answer']),
                    child: Row(children: [
                      CircleAvatar(
                          radius: 15,
                          child: Text(String.fromCharCode(65 + entry.key))),
                      const SizedBox(width: 12),
                      Expanded(child: Text(entry.value))
                    ])),
            ]);
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (live && account.id != _profile) {
      return Scaffold(
          appBar: AppBar(),
          body: const Center(
              child: Text('Session terminée. Rouvre la bibliothèque.')));
    }
    final b = blocks[index];
    int score = 0, total = 0;
    for (final item in blocks) {
      final int points = item['settings']['points'] ?? 0;
      total += points;
      if (results[item['id']] == true) score += points;
    }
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
      ]),
      body: Center(
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: ListView(
                  key: ValueKey(index),
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(
                        'Étape ${index + 1} / ${blocks.length} · $score / $total pts'),
                    const SizedBox(height: 10),
                    TweenAnimationBuilder<double>(
                        tween:
                            Tween(begin: 0, end: (index + 1) / blocks.length),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 420),
                        curve: Curves.easeOutCubic,
                        builder: (_, value, child) =>
                            LinearProgressIndicator(value: value)),
                    const SizedBox(height: 24),
                    AnimatedSwitcher(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 160),
                      child: Card(
                          key: ValueKey(index),
                          child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Icon(
                                        switch (b['type']) {
                                          'summary' =>
                                            Icons.emoji_events_rounded,
                                          'gap' ||
                                          'choice' ||
                                          'boolean' =>
                                            Icons.quiz_rounded,
                                          'card' => Icons.style_rounded,
                                          _ => Icons.auto_stories_rounded
                                        },
                                        color: iris,
                                        size: 34),
                                    const SizedBox(height: 12),
                                    Text(headings[b['type']]!,
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineSmall),
                                    const SizedBox(height: 16),
                                    Text(b['data']['text'],
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyLarge),
                                    if (b['alt'] != '')
                                      ExpansionTile(
                                          title: const Text('Alternative'),
                                          children: [Text(b['alt'])]),
                                    const SizedBox(height: 16),
                                    activity(b),
                                  ]))),
                    ),
                    if ((live || offline) &&
                        doc['subject'] == 'Physique-Chimie')
                      OutlinedButton.icon(
                          icon: const Icon(Icons.view_in_ar),
                          label: const Text('Expérimenter en 3D'),
                          onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const Lab3D()))),
                    if (widget.row['ref'] case final Json ref)
                      ExpansionTile(
                          title: Text(
                              statuses[ref['status']] ?? 'Référence du cours'),
                          subtitle: Text(ref['scope']?.toString() ?? ''),
                          children: [
                            Text(ref['topic']?.toString() ?? ''),
                            if (ref['urls'] is List)
                              for (final url
                                  in (ref['urls'] as List).whereType<String>())
                                SourceLink(url),
                          ]),
                    const SizedBox(height: 24),
                    if ((live || offline) &&
                        index == blocks.length - 1 &&
                        total > 0) ...[
                      OutlinedButton.icon(
                          icon: const Icon(Icons.sports_esports_outlined),
                          label: const Text('Revoir cette leçon en jouant'),
                          onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => Practice(
                                      rows: [widget.row],
                                      kind: 'Jeux',
                                      subject: doc['subject'])))),
                      if (remember)
                        FilledButton.tonalIcon(
                            icon: Icon(saved
                                ? Icons.check_circle_outline
                                : Icons.bookmark_add_outlined),
                            label: Text(saved
                                ? 'Résultat enregistré'
                                : 'Enregistrer mon résultat'),
                            onPressed: saved ||
                                    saving ||
                                    blocks.any((item) =>
                                        (item['settings']['points'] ?? 0) > 0 &&
                                        !results.containsKey(item['id']))
                                ? null
                                : () async {
                                    setState(() => saving = true);
                                    final ok = await recordLiveResult(
                                        _profile, doc, score, total);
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
                                  })
                      else if (offline)
                        TextButton.icon(
                            onPressed: enableSaving,
                            icon: const Icon(Icons.bookmark_add_outlined),
                            label: const Text(
                                'Activer la reprise et les résultats'))
                      else
                        const Text(
                            'Active la mémorisation dans les préférences pour conserver ce score.'),
                      const SizedBox(height: 12),
                    ],
                    if (offline && index == blocks.length - 1) ...[
                      for (final item in blocks)
                        if ((item['settings']['points'] ?? 0) > 0 &&
                            results[item['id']] != true)
                          ListTile(
                              leading: Icon(results.containsKey(item['id'])
                                  ? Icons.refresh
                                  : Icons.help_outline),
                              title: Text(results.containsKey(item['id'])
                                  ? 'Réessayer cette question'
                                  : 'Question à compléter'),
                              subtitle: Text(item['data']['text'],
                                  maxLines: 2, overflow: TextOverflow.ellipsis),
                              onTap: saving
                                  ? null
                                  : () {
                                      results.remove(item['id']);
                                      saved = false;
                                      go(blocks.indexOf(item));
                                    }),
                      FilledButton.icon(
                          onPressed:
                              saving ? null : () => Navigator.maybePop(context),
                          icon: const Icon(Icons.done),
                          label: const Text('Terminer la séance')),
                    ],
                    Wrap(alignment: WrapAlignment.spaceBetween, children: [
                      TextButton(
                          onPressed: index == 0 ? null : () => go(index - 1),
                          child: const Text('Retour')),
                      FilledButton(
                          onPressed: saving ? null : () => go(index + 1),
                          child: Text(index + 1 == blocks.length
                              ? 'Recommencer'
                              : 'Suivant')),
                    ]),
                  ]))),
    );
  }
}
