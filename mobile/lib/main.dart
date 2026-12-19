import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'directory.dart';
import 'lab.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

typedef Json = Map<String, dynamic>;
const configuredApi = String.fromEnvironment('MISSION_API');
final endpoint = configuredApi.isNotEmpty
    ? configuredApi
    : (kIsWeb
        ? Uri.base.resolve('/api/lessons').toString()
        : 'http://127.0.0.1:8765/api/lessons');

void main() => runApp(MaterialApp(
      title: 'MISSION BEPC & BAC',
      theme: ThemeData(
          fontFamily: 'Roboto',
          fontFamilyFallback: const ['DejaVu'],
          colorSchemeSeed: const Color(0xFF4338CA)),
      debugShowCheckedModeBanner: false,
      home: Directory(library: (_) => const Library()),
    ));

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
  String subject = '', level = '';
  bool matches(Json row) =>
      (subject.isEmpty || row['content']['subject'] == subject) &&
      (level.isEmpty || row['content']['level'] == level);
  bool busy = true;
  String message = '';
  SharedPreferences? store;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      busy = true;
      message = '';
    });
    try {
      store = await SharedPreferences.getInstance();
      if (samples.isEmpty) {
        final data = await rootBundle.loadString('assets/lessons.json');
        final docs = (jsonDecode(data) as List).cast<Json>();
        if (!mounted) return;
        setState(() {
          samples = [
            for (final doc in docs)
              {
                'id': "model-${doc['subject']}-${doc['title']}",
                'version': 1,
                'content': doc,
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
      if (!await store!.setString(endpoint, raw)) {
        message = 'Copie locale indisponible.';
      }
    } catch (e) {
      message = e is FormatException
          ? 'Format incompatible. Vérifie la version du lecteur.'
          : 'Synchronisation indisponible.';
      final cached = store?.getString(endpoint);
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
          if (message.isNotEmpty) Text(message),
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
          if (!busy && ![...rows, ...samples].any(matches))
            const Text('Aucune leçon pour cette sélection.'),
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
                title: Text(row['content']['title']),
                subtitle: Text(
                    "${row['content']['subject']} · ${row['content']['level']}"),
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
  String get key => "$endpoint/${widget.row['id']}/${widget.row['version']}";
  int index = 0;
  double quantity = 3;
  bool flipped = false;
  final results = <String, bool>{};
  final response = TextEditingController();

  @override
  void initState() {
    super.initState();
    final resume = widget.store.getString(key);
    final found = blocks.indexWhere((b) => b['id'] == resume);
    if (found >= 0) index = found;
  }

  @override
  void dispose() {
    response.dispose();
    super.dispose();
  }

  void go(int position) {
    setState(() {
      if (position == blocks.length) results.clear();
      index = position % blocks.length;
      quantity = 3;
      flipped = false;
      response.clear();
    });
    widget.store.setString(key, blocks[index]['id']);
  }

  Widget activity(Json b) {
    final Json d = b['data'];
    final String id = b['id'];
    final correct = results[id];
    if (correct != null) {
      final answer =
          d['options'] == null ? d['answer'] : d['options'][d['answer']];
      return Card(
          child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                  "${correct ? 'Bravo !' : 'À revoir'}\n$answer\n${d['feedback']}")));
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
              onPressed: () => setState(() {
                    results[id] = response.text.trim().toLowerCase() ==
                        (d['answer'] as String).trim().toLowerCase();
                  }),
              child: const Text('Vérifier')),
        ]);
      case 'choice':
      case 'boolean':
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final entry in (d['options'] as List).asMap().entries)
                OutlinedButton(
                    onPressed: () => setState(() {
                          results[id] = entry.key == d['answer'];
                        }),
                    child: Text(entry.value)),
            ]);
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = blocks[index];
    int score = 0, total = 0;
    for (final item in blocks) {
      final int points = item['settings']['points'] ?? 0;
      total += points;
      if (results[item['id']] == true) score += points;
    }
    return Scaffold(
      appBar: AppBar(title: Text(doc['title'])),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        Text('Étape ${index + 1} / ${blocks.length} · $score / $total pts'),
        LinearProgressIndicator(value: (index + 1) / blocks.length),
        const SizedBox(height: 24),
        AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 160),
          child: Column(
              key: ValueKey(index),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(headings[b['type']]!,
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 16),
                Text(b['data']['text'],
                    style: Theme.of(context).textTheme.bodyLarge),
                if (b['alt'] != '')
                  ExpansionTile(
                      title: const Text('Alternative'),
                      children: [Text(b['alt'])]),
                const SizedBox(height: 16),
                activity(b),
              ]),
        ),
        const SizedBox(height: 24),
        Wrap(alignment: WrapAlignment.spaceBetween, children: [
          TextButton(
              onPressed: index == 0 ? null : () => go(index - 1),
              child: const Text('Retour')),
          FilledButton(
              onPressed: () => go(index + 1),
              child:
                  Text(index + 1 == blocks.length ? 'Recommencer' : 'Suivant')),
        ]),
      ]),
    );
  }
}
