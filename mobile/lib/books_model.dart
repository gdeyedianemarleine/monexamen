import 'dart:convert';
import 'dart:typed_data' show Uint8List;
import 'series.dart' show bacSeries;

/// Un livre = une matière et un niveau, en chapitres dans l’ordre du programme.
/// Structure des leçons : habiletés, situation, cours, fixation, évaluation.
class Book {
  const Book(this.level, this.subject, this.title, this.chapters);
  final String level, subject, title;
  final List<Chapter> chapters;

  factory Book.parse(String raw) => Book._(jsonDecode(raw));
  factory Book.decode(Uint8List bytes) =>
      Book._(utf8.decoder.fuse(json.decoder).convert(bytes));

  factory Book._(dynamic d) {
    _need(d is Map && d['schema'] == 1, 'schema');
    final level = _text(d['level'], 'level');
    _need(const {'BEPC', 'BAC'}.contains(level), 'level');
    final chapters = [
      for (final c in _list(d['chapters'], 'chapters')) Chapter._(c, level)
    ];
    final ids = {for (final c in chapters) c.id};
    _need(ids.length == chapters.length, 'chapitre en double');
    return Book(level, _text(d['subject'], 'subject'),
        _text(d['title'], 'title'), List.unmodifiable(chapters));
  }

  /// Un élève inscrit en « A » sans précision voit les chapitres A1 et A2.
  List<Chapter> chaptersFor(String series) => [
        for (final c in chapters)
          if (level == 'BEPC' ||
              c.series.contains(series) ||
              series == 'A' && c.series.any(const {'A1', 'A2'}.contains))
            c
      ];
}

class Chapter {
  const Chapter(
      {required this.id,
      required this.title,
      required this.theme,
      required this.series,
      required this.refs,
      required this.lessons,
      required this.workshops,
      required this.skills,
      required this.situation,
      required this.sections,
      required this.keep,
      required this.glossary,
      required this.exercises,
      required this.evaluation,
      this.capsule});
  final String id, title, theme, situation;

  /// Vide au BEPC. Au BAC, les séries dont la progression cite ce chapitre.
  final List<String> series;

  /// Identifiants de content/dpfc/progression.json.
  final List<String> refs;

  /// Titres exacts de leçons de assets/lessons.json ou offline.json.
  final List<String> lessons;

  /// Identifiants d’ateliers tirés du Drive (assets/workshops.json). Le robot
  /// peut en retirer : un identifiant absent est ignoré à l’affichage.
  final List<String> workshops;
  final List<({String verb, String content})> skills;
  final List<Section> sections;
  final List<String> keep;
  final List<({String word, String meaning})> glossary;
  final List<Exercise> exercises;
  final Evaluation evaluation;

  /// Identifiant d’une animation de capsules.dart.
  final String? capsule;

  factory Chapter._(dynamic c, String level) {
    final id = _text(c['id'], 'id');
    _need(RegExp(r'^[a-z0-9-]+$').hasMatch(id), '$id : identifiant');
    try {
      final series = _strings(c['series'] ?? const [], 'series');
      _need(
          level == 'BEPC'
              ? series.isEmpty
              : series.isNotEmpty && series.every(bacSeries.contains),
          'series');
      final exercises = [
        for (final e in _list(c['exercices'], 'exercices')) Exercise._(e)
      ];
      _need({for (final e in exercises) e.id}.length == exercises.length,
          'exercice en double');
      return Chapter(
          id: id,
          title: _text(c['title'], 'title'),
          theme: _text(c['theme'], 'theme'),
          series: series,
          refs: _strings(c['refs'], 'refs'),
          lessons: [
            for (final t
                in _maybe(c['lessons']?.isEmpty ?? true ? null : c['lessons']))
              _exact(t, 'lessons')
          ],
          workshops: _strings(c['ateliers'] ?? const [], 'ateliers'),
          skills: [
            for (final h in _list(c['habiletes'], 'habiletes'))
              (
                verb: _text(h['verbe'], 'verbe'),
                content: _text(h['contenu'], 'contenu')
              )
          ],
          situation: _text(c['situation'], 'situation'),
          sections: [
            for (final s in _list(c['sections'], 'sections')) Section._(s)
          ],
          keep: _strings(c['retenir'], 'retenir'),
          glossary: [
            for (final g in _list(c['glossaire'], 'glossaire'))
              (word: _text(g['mot'], 'mot'), meaning: _text(g['sens'], 'sens'))
          ],
          exercises: exercises,
          evaluation: Evaluation._(c['evaluation']),
          capsule: c['capsule'] as String?);
    } on FormatException catch (e) {
      throw FormatException('$id : ${e.message}');
    }
  }
}

class Section {
  const Section(this.title, this.blocks);
  final String title;
  final List<BookBlock> blocks;
  factory Section._(dynamic s) => Section(_text(s['title'], 'section'),
      [for (final b in _list(s['blocks'], 'blocks')) BookBlock._(b)]);
}

const bookBlockTypes = {
  'p', // paragraphe
  'definition',
  'propriete',
  'formule', // text = formule, title = nom, items = unités ou légende
  'methode', // items = étapes
  'exemple', // text = énoncé, items = étapes de la solution
  'attention', // erreur fréquente
  'liste', // items
  'tableau', // rows, première ligne = en-têtes
  'figure', // figure + text (légende qui décrit entièrement la figure)
};

class BookBlock {
  const BookBlock(
      this.type, this.title, this.text, this.items, this.rows, this.figure);
  final String type, title, text;
  final List<String> items;
  final List<List<String>> rows;
  final BookFigure? figure;
  factory BookBlock._(dynamic b) {
    final type = _text(b['type'], 'type');
    _need(bookBlockTypes.contains(type), 'bloc $type');
    final items = _strings(b['items'] ?? const [], 'items');
    if (const {'methode', 'exemple', 'liste'}.contains(type)) {
      _need(items.isNotEmpty, '$type sans items');
    }
    final rows = [
      for (final r in _maybe(b['rows'])) _strings(r, 'rows'),
    ];
    if (type == 'tableau') {
      _need(rows.length > 1 && rows.every((r) => r.length == rows.first.length),
          'tableau');
    }
    return BookBlock(
        type,
        b['title'] == null ? '' : _text(b['title'], 'titre de bloc'),
        const {'tableau', 'liste', 'methode'}.contains(type) &&
                b['text'] == null
            ? ''
            : _text(b['text'], 'text de $type'),
        items,
        rows,
        type == 'figure' ? BookFigure._(b['figure']) : null);
  }
}

/// Figures décrites par des données et dessinées par le lecteur.
/// frise : items [{date, label}] · barres : items [{label, value}], unit
/// courbe : curves [{label, points [[x, y]…], nuage}], x, y (noms des axes) ;
/// nuage (booléen) : les points ne sont pas reliés
/// etapes : items [{label}] reliés par des flèches, cycle (booléen)
/// geometrie : points {A: [x, y]}, segments ["AB"], droits ["ABC"] (angle
/// droit en B), mesures [{segment, text}], cercles [{centre, rayon}],
/// noms {G: "F′"} (étiquette affichée à la place de la lettre du point),
/// fleches ["AB"] (vecteur ou force, la pointe en B)
class BookFigure {
  const BookFigure(this.kind, this.data);
  final String kind;
  final Map<String, dynamic> data;
  factory BookFigure._(dynamic f) {
    _need(f is Map<String, dynamic>, 'figure');
    final kind = _text(f['kind'], 'kind');
    switch (kind) {
      case 'frise':
        for (final i in _list(f['items'], 'items')) {
          _text(i['date'], 'date');
          _text(i['label'], 'label');
        }
      case 'barres':
        for (final i in _list(f['items'], 'items')) {
          _text(i['label'], 'label');
          _need(i['value'] is num && i['value'] >= 0, 'value');
        }
      case 'etapes':
        for (final i in _list(f['items'], 'items')) {
          _text(i['label'], 'label');
        }
      case 'courbe':
        _text(f['x'], 'x');
        _text(f['y'], 'y');
        for (final c in _list(f['curves'], 'curves')) {
          final points = _list(c['points'], 'points');
          _need(
              points.length > 1 &&
                  points.every((p) =>
                      p is List && p.length == 2 && p.every((v) => v is num)),
              'points');
          _need(c['nuage'] == null || c['nuage'] is bool, 'nuage');
        }
      case 'geometrie':
        final points = f['points'];
        _need(
            points is Map &&
                points.isNotEmpty &&
                points.entries.every((p) =>
                    RegExp(r"^[A-Z]$").hasMatch('${p.key}') &&
                    p.value is List &&
                    p.value.length == 2 &&
                    p.value.every((v) => v is num)),
            'points');
        void known(String names, int length) => _need(
            names.length == length && names.split('').every(points.containsKey),
            'point inconnu dans $names');
        for (final s in _strings(f['segments'] ?? const [], 'segments')) {
          known(s, 2);
        }
        for (final s in _strings(f['droits'] ?? const [], 'droits')) {
          known(s, 3);
        }
        for (final s in _strings(f['fleches'] ?? const [], 'fleches')) {
          known(s, 2);
          _need(s[0] != s[1], 'fleches');
        }
        final names = f['noms'] ?? const {};
        _need(names is Map, 'noms');
        for (final e in (names as Map).entries) {
          known('${e.key}', 1);
          _need(_text(e.value, 'noms').length <= 8, 'noms');
        }
        for (final m in _maybe(f['mesures'])) {
          known(_text(m['segment'], 'segment'), 2);
          _text(m['text'], 'text');
        }
        for (final c in _maybe(f['cercles'])) {
          known(_text(c['centre'], 'centre'), 1);
          _need(c['rayon'] is num && c['rayon'] > 0, 'rayon');
        }
      default:
        throw FormatException('figure $kind');
    }
    return BookFigure(kind, f);
  }
}

class Exercise {
  const Exercise(this.id, this.level, this.kind, this.text, this.options,
      this.answer, this.feedback, this.hint, this.solution, this.points);
  final String id, text, feedback, hint;

  /// 1 fixation, 2 renforcement, 3 approfondissement.
  final int level;

  /// choice et boolean : [answer] est l’option exacte ; gap : la réponse
  /// attendue ; open : rédaction, corrigée avec [solution].
  final String kind, answer;
  final List<String> options, solution;
  final int points;
  bool get automatic => kind != 'open';
  factory Exercise._(dynamic e) {
    final id = _text(e['id'], 'id exercice'), kind = _text(e['kind'], 'kind');
    _need(const {'choice', 'boolean', 'gap', 'open'}.contains(kind), id);
    _need(const {1, 2, 3}.contains(e['niveau']), '$id : niveau');
    final points = e['points'];
    _need(points is int && points >= 1 && points <= 10, '$id : points');
    var options = _strings(e['options'] ?? const [], 'options');
    if (kind == 'boolean') options = const ['Vrai', 'Faux'];
    var answer = '';
    if (options.isNotEmpty) {
      final i = e['answer'];
      _need(
          options.length >= 2 &&
              options.length <= 5 &&
              options.toSet().length == options.length &&
              i is int &&
              i >= 0 &&
              i < options.length,
          '$id : options');
      answer = options[i];
    } else {
      _need(kind != 'choice', '$id : options');
      if (kind == 'gap') answer = _text(e['answer'], '$id : answer');
    }
    final solution = _strings(e['solution'] ?? const [], 'solution');
    if (kind == 'open') _need(solution.isNotEmpty, '$id : solution');
    return Exercise(
        id,
        e['niveau'],
        kind,
        _text(e['text'], '$id : text'),
        options,
        answer,
        kind == 'open' ? '' : _text(e['feedback'], '$id : feedback'),
        e['indice'] == null ? '' : _text(e['indice'], '$id : indice'),
        solution,
        points);
  }
}

/// Situation d’évaluation rédigée, notée avec le barème de chaque question.
class Evaluation {
  const Evaluation(this.context, this.minutes, this.questions);
  final String context;
  final int minutes;
  final List<({String text, List<String> solution, int points})> questions;
  int get total => questions.fold(0, (n, q) => n + q.points);
  factory Evaluation._(dynamic e) {
    _need(e is Map, 'evaluation');
    final minutes = e['minutes'];
    _need(minutes is int && minutes >= 5 && minutes <= 240, 'minutes');
    return Evaluation(_text(e['contexte'], 'contexte'), minutes, [
      for (final q in _list(e['questions'], 'questions'))
        (
          text: _text(q['text'], 'question'),
          solution: _strings(_list(q['solution'], 'solution'), 'solution'),
          points: _points(q['points'])
        )
    ]);
  }
}

int _points(dynamic v) {
  _need(v is int && v >= 1 && v <= 20, 'points');
  return v;
}

void _need(bool ok, String what) {
  if (!ok) throw FormatException(what);
}

/// Un guillemet ou une ponctuation double ne passe jamais seul à la ligne.
String _text(dynamic v, String what) => _exact(v, what)
    .replaceAll('« ', '«\u00a0')
    .replaceAll(_beforeMark, '\u00a0');
final _beforeMark = RegExp(r' (?=[»?!:;%])');

String _exact(dynamic v, String what) {
  _need(v is String && v.trim().isNotEmpty && v == v.trim(), what);
  return v;
}

List _list(dynamic v, String what) {
  _need(v is List && v.isNotEmpty, what);
  return v;
}

List _maybe(dynamic v) => v == null ? const [] : _list(v, 'liste vide');
List<String> _strings(dynamic v, String what) {
  _need(v is List, what);
  return List.unmodifiable([for (final s in v) _text(s, what)]);
}
