import 'dart:math' as math;
import 'books_model.dart';
import 'practice.dart' show PracticeQuestion;
import 'workshops.dart' show inClass;

/// Les notes sont comptées en quarts de point : le barème fait 20 exactement.
const examUnits = 80;
const _mostAutomatic = 40, _mostWritten = 24, _mostOpen = 3;

enum ExamFormat {
  quiz('Interrogation', 15, 'Interrogations',
      'Des questions courtes, corrigées automatiquement.'),
  homework('Devoir', 60, 'Devoirs',
      'Des questions courtes, puis une situation à rédiger.'),
  mock('Examen blanc', 120, 'Examens blancs',
      'Un sujet long, avec une vraie partie rédigée.');

  const ExamFormat(this.title, this.minutes, this.kind, this.intro);
  final String title, intro;
  final int minutes;

  /// Type d’activité reconnu par study.record et par le serveur.
  final String kind;
}

String formatMinutes(int minutes) {
  final h = minutes ~/ 60, m = minutes % 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h ${m.toString().padLeft(2, '0')}';
}

/// Deux décimales au plus, virgule française, sans zéro inutile.
String formatMark(num value) {
  final text = value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  return text.replaceFirst('.', ',');
}

String unitsMark(int units) => formatMark(units / 4);
String unitsPoints(int units) =>
    '${unitsMark(units)} point${units >= 8 ? 's' : ''}';

class ExamQuestion {
  const ExamQuestion(
      {required this.card,
      required this.chapterId,
      required this.chapter,
      required this.level,
      this.context = '',
      this.solution = const [],
      this.units = 0});
  final PracticeQuestion card;
  final String chapterId, chapter, context;
  final int level, units;

  /// Vide pour une question corrigée automatiquement.
  final List<String> solution;
  bool get written => solution.isNotEmpty;

  ExamQuestion worth(int units, [math.Random? random]) => ExamQuestion(
      card: random == null ? card : card.shuffled(random),
      chapterId: chapterId,
      chapter: chapter,
      level: level,
      context: context,
      solution: solution,
      units: units);

  Map<String, dynamic> toJson() => {
        'lesson': card.lesson,
        'text': card.prompt,
        'options': card.options,
        'answer': card.answer,
        'feedback': card.feedback,
        'hint': card.hint,
        'points': card.points,
        'subject': card.subject,
        'fixed': card.fixed,
        'chapterId': chapterId,
        'chapter': chapter,
        'context': context,
        'level': level,
        'units': units,
        'solution': solution
      };
  factory ExamQuestion.fromJson(Map d) => ExamQuestion(
      card: PracticeQuestion(
          d['lesson'],
          d['text'],
          List<String>.of((d['options'] as List).cast<String>()),
          d['answer'],
          d['feedback'],
          d['hint'],
          d['points'],
          subject: d['subject'],
          fixed: d['fixed']),
      chapterId: d['chapterId'],
      chapter: d['chapter'],
      context: d['context'],
      level: d['level'],
      units: d['units'],
      solution: List<String>.of((d['solution'] as List).cast<String>()));
}

class ExamPaper {
  const ExamPaper(
      {required this.level,
      required this.series,
      required this.subject,
      required this.scope,
      required this.format,
      required this.minutes,
      required this.work,
      required this.questions});
  final String level, series, subject, scope;
  final ExamFormat format;

  /// Durée de l’épreuve et travail estimé pour les questions trouvées.
  final int minutes, work;
  final List<ExamQuestion> questions;
  int get automatic => questions.where((q) => !q.written).length;
  int get written => questions.length - automatic;
  int unitsOf({required bool written}) =>
      questions.fold(0, (n, q) => n + (q.written == written ? q.units : 0));

  /// Sujet nettement trop court pour la durée choisie.
  bool get short => work < minutes * .6;

  Map<String, dynamic> toJson() => {
        'level': level,
        'series': series,
        'subject': subject,
        'scope': scope,
        'format': format.name,
        'minutes': minutes,
        'work': work,
        'questions': [for (final q in questions) q.toJson()]
      };
  factory ExamPaper.fromJson(Map d) => ExamPaper(
          level: d['level'],
          series: d['series'],
          subject: d['subject'],
          scope: d['scope'],
          format: ExamFormat.values.byName(d['format']),
          minutes: d['minutes'],
          work: d['work'],
          questions: [
            for (final q in d['questions'] as List) ExamQuestion.fromJson(q)
          ]);
}

String _same(String s) => s
    .toLowerCase()
    .replaceAll('’', "'")
    .replaceAll(RegExp(r'[\s\u00a0\u202f\u2009]+'), ' ')
    .trim();

/// Questions disponibles pour une matière et des chapitres.
class ExamPool {
  ExamPool._(this.automatic, this.open, this.evaluations);
  final List<ExamQuestion> automatic, open;
  final List<(Chapter, List<ExamQuestion>)> evaluations;
  bool get isEmpty => automatic.isEmpty && open.isEmpty && evaluations.isEmpty;

  /// [all] : tout le livre. Les ateliers du Drive rattachés à aucun chapitre
  /// ne servent que dans ce cas.
  factory ExamPool(
      {required Book book,
      required String series,
      required List<Chapter> chapters,
      required bool all,
      List<Map<String, dynamic>> workshops = const []}) {
    final seen = <(String, String)>{};
    bool fresh(PracticeQuestion q) =>
        seen.add((_same(q.prompt), _same(q.answer)));
    final automatic = <ExamQuestion>[], open = <ExamQuestion>[];
    final evaluations = <(Chapter, List<ExamQuestion>)>[];
    for (final c in chapters) {
      for (final e in c.exercises) {
        final card = PracticeQuestion(
            c.title, e.text, e.options, e.answer, e.feedback, e.hint, e.points,
            subject: book.subject, fixed: e.kind == 'boolean');
        if (!fresh(card)) continue;
        (e.automatic ? automatic : open).add(ExamQuestion(
            card: card,
            chapterId: c.id,
            chapter: c.title,
            level: e.level,
            solution: e.automatic ? const [] : e.solution));
      }
      evaluations.add((
        c,
        [
          for (final q in c.evaluation.questions)
            ExamQuestion(
                card: PracticeQuestion(
                    c.title, q.text, const [], '', '', '', q.points,
                    subject: book.subject),
                chapterId: c.id,
                chapter: c.title,
                level: 3,
                context: c.evaluation.context,
                solution: q.solution)
        ]
      ));
    }
    final rows = [
      for (final r in workshops)
        if (inClass(r, book.level, series) &&
            r['content']['subject'] == book.subject)
          r
    ];
    final linked = {
      for (final c in chapters)
        for (final id in c.workshops) id: c
    };
    void add(Map<String, dynamic> row, String id, String title) {
      for (final q in PracticeQuestion.read([row])) {
        if (!fresh(q)) continue;
        automatic.add(ExamQuestion(
            card: q,
            chapterId: id,
            chapter: title,
            level: q.options.isEmpty ? 2 : 1));
      }
    }

    for (final r in rows) {
      final c = linked[r['id']];
      if (c != null) add(r, c.id, c.title);
    }
    if (all) {
      for (final r in rows) {
        if (!linked.containsKey(r['id'])) {
          add(r, '', 'Ateliers complémentaires');
        }
      }
    }
    return ExamPool._(automatic, open, evaluations);
  }

  /// Tirage équilibré : un chapitre après l’autre, et dans chaque chapitre le
  /// niveau le moins servi.
  static List<ExamQuestion> _draw(
      List<ExamQuestion> from, int count, math.Random random) {
    final chapters = <String, List<ExamQuestion>>{};
    for (final q in from) {
      (chapters[q.chapterId] ??= []).add(q);
    }
    final order = chapters.keys.toList()..shuffle(random);
    for (final list in chapters.values) {
      list.shuffle(random);
    }
    final picked = <ExamQuestion>[];
    final used = <(String, int), int>{}, global = <int, int>{};
    while (picked.length < count && chapters.values.any((l) => l.isNotEmpty)) {
      for (final id in order) {
        final list = chapters[id]!;
        if (list.isEmpty || picked.length >= count) continue;
        var best = list.first;
        for (final q in list.skip(1)) {
          final gap =
              (used[(id, q.level)] ?? 0) - (used[(id, best.level)] ?? 0);
          final wide = (global[q.level] ?? 0) - (global[best.level] ?? 0);
          if (gap < 0 || gap == 0 && wide < 0) best = q;
        }
        list.remove(best);
        picked.add(best);
        used.update((id, best.level), (n) => n + 1, ifAbsent: () => 1);
        global.update(best.level, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    return picked;
  }

  ExamPaper compose(
      {required Book book,
      required String series,
      required String scope,
      required ExamFormat format,
      int? minutes,
      math.Random? random}) {
    final rng = random ?? math.Random();
    final time = minutes ?? format.minutes;
    final written = <ExamQuestion>[];
    var spent = 0;
    if (format != ExamFormat.quiz) {
      final budget = time * 2 ~/ 3;
      final tasks = List.of(evaluations)..shuffle(rng);
      void take((Chapter, List<ExamQuestion>) task) {
        written.addAll(task.$2);
        spent += task.$1.evaluation.minutes;
      }

      for (final task in tasks) {
        if (spent + task.$1.evaluation.minutes <= budget &&
            written.length + task.$2.length <= _mostWritten) take(task);
      }
      if (written.isEmpty && tasks.isNotEmpty) {
        tasks.sort((a, b) =>
            a.$1.evaluation.minutes.compareTo(b.$1.evaluation.minutes));
        if (tasks.first.$1.evaluation.minutes <= time * 5 ~/ 6) {
          take(tasks.first);
        }
      }
      var free = _mostOpen;
      for (final q in _draw(open, open.length, rng)) {
        final cost = q.card.points * 3;
        if (free == 0 || spent + cost > budget) continue;
        written.add(q);
        spent += cost;
        free--;
      }
    }
    final wanted = format == ExamFormat.quiz
        ? 10
        : ((time - spent) ~/ 2).clamp(5, _mostAutomatic);
    final short = _draw(automatic, wanted, rng);
    // Du plus simple au plus difficile, dans l’ordre du tirage.
    final sorted = [
      for (final level in [1, 2, 3]) ...short.where((q) => q.level == level)
    ];
    final all = [...sorted, ...written];
    final units = shareUnits([for (final q in all) q.card.points]);
    return ExamPaper(
        level: book.level,
        series: series,
        subject: book.subject,
        scope: scope,
        format: format,
        minutes: time,
        work: spent +
            (short.length * (format == ExamFormat.quiz ? 1.5 : 2)).round(),
        questions: [
          for (final (i, q) in all.indexed) q.worth(units[i], rng),
        ]);
  }
}

/// Ramène un barème quelconque à 20 points exactement, par quarts de point.
List<int> shareUnits(List<int> points) {
  if (points.isEmpty) return const [];
  assert(points.length <= examUnits);
  final sum = points.fold(0, (a, b) => a + b);
  final units = [
    for (final p in points) math.max(1, p * examUnits ~/ sum),
  ];
  final order = [for (var i = 0; i < points.length; i++) i];
  int rest(int i) => points[i] * examUnits % sum;
  order.sort((a, b) =>
      rest(a) == rest(b) ? a.compareTo(b) : rest(b).compareTo(rest(a)));
  var missing = examUnits - units.fold(0, (a, b) => a + b);
  for (var i = 0; missing > 0; i = (i + 1) % order.length, missing--) {
    units[order[i]]++;
  }
  while (missing < 0) {
    var top = 0;
    for (var i = 1; i < units.length; i++) {
      if (units[i] > units[top]) top = i;
    }
    units[top]--;
    missing++;
  }
  return units;
}

enum ExamAlert {
  none(''),
  half('Mi-temps passée'),
  five('Moins de 5 minutes'),
  one('Dernière minute');

  const ExamAlert(this.text);
  final String text;
  static ExamAlert at(int left, int total) => left <= 60
      ? one
      : left <= 300
          ? five
          : left * 2 <= total
              ? half
              : none;
}

typedef ChapterMark = ({String id, String title, int score, int total});

/// Une copie : réponses, repères et points que l’élève s’attribue.
class ExamCopy {
  ExamCopy(this.paper, DateTime start)
      : deadline = start.toUtc().add(Duration(minutes: paper.minutes));
  ExamCopy._(this.paper, this.deadline);
  final ExamPaper paper;
  final DateTime deadline;
  final answers = <int, String>{}, marks = <int, int>{};
  final flags = <int>{}, onPaper = <int>{};
  int index = 0;

  /// L’échéance fait foi : le temps passé hors de l’application compte.
  int left(DateTime now) =>
      (deadline.difference(now.toUtc()).inMilliseconds / 1000)
          .ceil()
          .clamp(0, paper.minutes * 60);

  bool answered(int i) =>
      (answers[i] ?? '').trim().isNotEmpty || onPaper.contains(i);
  int get blanks => [
        for (var i = 0; i < paper.questions.length; i++)
          if (!answered(i)) i
      ].length;
  bool correct(int i) =>
      !paper.questions[i].written &&
      paper.questions[i].card.correct(answers[i]);

  int get automaticScore => paper.questions.indexed
      .fold(0, (n, q) => n + (correct(q.$1) ? q.$2.units : 0));
  int get automaticTotal => paper.unitsOf(written: false);
  int get writtenTotal => paper.unitsOf(written: true);
  int get writtenScore => marks.values.fold(0, (a, b) => a + b);

  /// Note sur 20 de la seule partie corrigée automatiquement.
  double get automaticMark =>
      automaticTotal == 0 ? 0 : automaticScore * 20 / automaticTotal;

  /// Une réponse rédigée vide vaut zéro ; les autres attendent l’élève.
  void seal() {
    for (final (i, q) in paper.questions.indexed) {
      if (q.written && !answered(i)) marks[i] = 0;
    }
  }

  void mark(int i, int units) {
    final q = paper.questions[i];
    if (q.written) marks[i] = units.clamp(0, q.units);
  }

  int get unmarked => paper.written - marks.length;
  int get total => automaticScore + writtenScore;

  List<PracticeQuestion> get missed => [
        for (final (i, q) in paper.questions.indexed)
          if (!q.written && !correct(i)) q.card
      ];

  /// Du chapitre le plus fragile au plus solide. Les réponses rédigées non
  /// notées ne comptent pas encore.
  List<ChapterMark> get chapters {
    final rows = <String, ChapterMark>{};
    for (final (i, q) in paper.questions.indexed) {
      if (q.written && !marks.containsKey(i)) continue;
      final old = rows[q.chapterId];
      rows[q.chapterId] = (
        id: q.chapterId,
        title: q.chapter,
        score: (old?.score ?? 0) +
            (q.written ? marks[i]! : (correct(i) ? q.units : 0)),
        total: (old?.total ?? 0) + q.units
      );
    }
    final order = rows.values.toList().indexed.toList()
      ..sort((a, b) {
        final gap = a.$2.score * b.$2.total - b.$2.score * a.$2.total;
        return gap == 0 ? a.$1 - b.$1 : gap;
      });
    return [for (final r in order) r.$2];
  }

  /// Chapitres du livre sous 14/20, trois au plus.
  List<ChapterMark> get urgent => [
        for (final c in chapters)
          if (c.id.isNotEmpty && c.score * 10 < c.total * 7) c
      ].take(3).toList();

  Map<String, dynamic> toJson() => {
        'schema': 1,
        'paper': paper.toJson(),
        'deadline': deadline.toIso8601String(),
        'index': index,
        'answers': {for (final e in answers.entries) '${e.key}': e.value},
        'flags': flags.toList(),
        'onPaper': onPaper.toList()
      };

  /// Tout est vérifié avant usage : une copie abîmée lève une erreur.
  factory ExamCopy.fromJson(Map d) {
    if (d['schema'] != 1) throw const FormatException('Copie illisible.');
    final paper = ExamPaper.fromJson(d['paper']);
    final count = paper.questions.length;
    final copy =
        ExamCopy._(paper, DateTime.parse(d['deadline'] as String).toUtc())
          ..index = d['index']
          ..flags.addAll((d['flags'] as List).cast<int>())
          ..onPaper.addAll((d['onPaper'] as List).cast<int>());
    for (final e in (d['answers'] as Map).entries) {
      copy.answers[int.parse(e.key)] = e.value;
    }
    bool known(int i) => i >= 0 && i < count;
    if (count == 0 ||
        paper.minutes < 1 ||
        paper.unitsOf(written: true) + paper.unitsOf(written: false) !=
            examUnits ||
        ![copy.index, ...copy.answers.keys, ...copy.flags, ...copy.onPaper]
            .every(known)) throw const FormatException('Copie illisible.');
    return copy;
  }
}
