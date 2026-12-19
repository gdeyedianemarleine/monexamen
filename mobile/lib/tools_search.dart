part of 'tools.dart';

// No network client, executable markup or generated citations.
typedef _Doc = Map<String, dynamic>;
List<_Doc>? _books;
Future<void>? _loading;

Future<void> preloadToolLessons() => _loading ??= _loadBooks();
Future<void> _loadBooks() async {
  try {
    final bytes = await rootBundle.load('assets/lessons.json');
    final raw = jsonDecode(utf8.decode(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes)));
    _books = (raw as List).cast<_Doc>();
  } catch (_) {
    _loading = null;
    rethrow;
  }
}

String _normal(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[àâä]'), 'a')
    .replaceAll(RegExp('[éèêë]'), 'e')
    .replaceAll(RegExp('[ïî]'), 'i')
    .replaceAll(RegExp('[ôö]'), 'o')
    .replaceAll(RegExp('[ùûü]'), 'u')
    .replaceAll('ç', 'c')
    .replaceAll('œ', 'oe');

const _ignore = {
  'avec',
  'dans',
  'des',
  'est',
  'les',
  'lesquels',
  'sur',
  'une',
  'quel',
  'quelle',
  'quels',
  'quelles',
  'que',
  'qui',
  'pour',
  'comment',
  'faire',
  'pourquoi',
  'par',
  'pas',
  'mon',
  'moi',
  'quoi',
  'explique',
  'donne',
  'peux',
  'cours',
  'faut',
  'this',
  'the',
  'and',
  'for',
  'from',
  'sont',
  'aux',
  'tout',
  'aide',
  'deux',
  'exemple',
  'expliquer',
  'aussi',
  'sans',
  'mes',
  'nous',
  'vous',
  'ses'
};
Set<String> _terms(String s) => _normal(s)
    .split(RegExp('[^a-z0-9]+'))
    .where((w) =>
        (w.length > 2 ||
            const {'ph', 'o2', 'h2', 'po', 'co', 'fe', 'cu'}.contains(w)) &&
        !_ignore.contains(w))
    .map((w) =>
        w.length >= 5 && w.endsWith('s') ? w.substring(0, w.length - 1) : w)
    .toSet();

class LessonMatch {
  const LessonMatch(this.document, this.block, this.score);
  final _Doc document, block;
  final int score;
  String get excerpt => block['data']['text'];
  String get title => document['title'];
  String get citation =>
      '$title • ${document["level"]} · ${block["id"] ?? block['type']}';
}

List<LessonMatch> findToolLessons(
    List<Map<String, dynamic>> lessons, String query,
    {required String subject, required String level, required String mode}) {
  final keys = _terms(query);
  if (keys.isEmpty) return [];
  final preferred = switch (mode) {
    'Exemple' => ['example', 'guided'],
    'Explication' => ['text', 'definition', 'summary'],
    _ => ['remedy', 'discovery', 'guided'],
  };
  final matches = <LessonMatch>[];
  for (final doc in lessons) {
    if (doc['subject'] != subject || doc['level'] != level) continue;
    final top = _terms('${doc["title"]} ${doc["skill"]}').intersection(keys);
    int best = -1;
    _Doc? selected;
    final found = {...top};
    for (final block in (doc['blocks'] as List).cast<_Doc>()) {
      final kind = block['type'];
      if (![
        'text',
        'definition',
        'summary',
        'example',
        'guided',
        'remedy',
        'discovery',
        'situation'
      ].contains(kind)) continue;
      final words = _terms(block['data']['text']).intersection(keys);
      found.addAll(words);
      final bonus = preferred.contains(kind)
          ? (preferred.length - preferred.indexOf(kind)) * 2
          : 0;
      final value = words.length * 5 + bonus;
      if (value > best) {
        best = value;
        selected = block;
      }
    }
    if (found.isNotEmpty && selected != null) {
      matches.add(LessonMatch(
          doc, selected, found.length * 12 + top.length * 6 + best));
    }
  }
  matches.sort((a, b) => b.score.compareTo(a.score));
  return matches.take(3).toList();
}

extension _Search on _Panel {
  Future<void> initSearch() async {
    try {
      await preloadToolLessons();
      update();
    } catch (_) {
      report(
          'Impossible de lire le catalogue de cours. Réessaie ou ouvre la bibliothèque.');
    }
  }

  Widget sourceCard(LessonMatch hit) => card([
        title(hit.title),
        text(hit.citation),
        SelectableText(hit.excerpt),
        if (hit.document['source'] is String) text(hit.document['source']),
        ExpansionTile(
            title: const Text('Consulter le passage dans son contexte'),
            children: [
              for (final b in hit.document['blocks'])
                if ([
                  'situation',
                  'text',
                  'summary',
                  'example',
                  'definition',
                  'guided',
                  'remedy',
                  'discovery'
                ].contains(b['type']))
                  ListTile(
                      title: Text(b['data']['text']),
                      subtitle: Text(b['id'] ?? b['type']),
                      selected: b['id'] == hit.block['id']),
            ])
      ]);
}
