import 'dart:math' as math;
import 'answers.dart' show acceptsAnswer;
import 'book_exam_formats.dart';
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
      this.part = '',
      this.units = 0});
  final PracticeQuestion card;
  final String chapterId, chapter, context;
  final int level, units;

  /// Exercice du format publié, vide dans une composition habituelle.
  final String part;

  /// Vide pour une question corrigée automatiquement.
  final List<String> solution;
  bool get written => solution.isNotEmpty;

  ExamQuestion worth(int units, math.Random random, [String part = '']) =>
      ExamQuestion(
          card: card.shuffled(random),
          chapterId: chapterId,
          chapter: chapter,
          level: level,
          context: context,
          solution: solution,
          part: part,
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
        if (part.isNotEmpty) 'part': part,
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
      part: d['part'] ?? '',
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

  /// Vrai si le sujet suit la structure d’un format publié.
  bool get guided => questions.any((q) => q.part.isNotEmpty);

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

  /// Sujet construit sur un format publié, avec le travail estimé. Liste vide
  /// si les chapitres choisis ne fournissent pas chaque exercice.
  (List<ExamQuestion>, int) _follow(PublishedFormat f, math.Random rng) {
    const none = (<ExamQuestion>[], 0);
    final chapters = [for (final e in evaluations) e.$1]..shuffle(rng);
    final present = [
      for (var i = 0; i < f.domains.length; i++)
        if (chapters.any((c) => f.inDomain(c, i))) i
    ];
    final offset = present.isEmpty ? 0 : rng.nextInt(present.length);
    int? domain(FormatTask t) {
      final turn = t.turn;
      return turn == null || present.isEmpty
          ? t.domain
          : present[(offset + turn) % present.length];
    }

    bool suits(FormatTask t, Chapter c) {
      final d = domain(t);
      return d == null || f.inDomain(c, d);
    }

    final tasks = [for (final p in f.parts) ...p.tasks];
    Iterable<FormatTask> of(TaskKind kind) =>
        tasks.where((t) => t.kind == kind);
    final picked = <FormatTask, List<ExamQuestion>>{};
    final reserved = <String>{}, taken = <ExamQuestion>{};
    var left = f.minutes;
    void keep(FormatTask t, ExamQuestion q, int cost) {
      (picked[t] ??= []).add(q);
      taken.add(q);
      left -= cost;
    }

    /// Chapitres du bon domaine, ceux qui n’ont pas encore servi d’abord.
    List<Chapter> choices(FormatTask t) {
      final all = chapters.where((c) => suits(t, c)).toList();
      return [
        ...all.where((c) => !reserved.contains(c.id)),
        ...all.where((c) => reserved.contains(c.id)),
      ];
    }

    for (final t in of(TaskKind.situation)) {
      final c = choices(t).firstOrNull;
      if (c == null) return none;
      reserved.add(c.id);
      for (final q in evaluations.firstWhere((e) => e.$1 == c).$2) {
        keep(t, q, 0);
      }
      left -= c.evaluation.minutes;
    }

    // Renforcement : une seule leçon, réponses à construire de préférence.
    for (final t in of(TaskKind.practice)) {
      for (final c in choices(t)) {
        final list = [
          for (final q in automatic)
            if (q.chapterId == c.id && q.level == 2 && !taken.contains(q)) q
        ]..shuffle(rng);
        if (list.length < 3) continue;
        reserved.add(c.id);
        for (final q in [
          ...list.where((q) => q.card.options.isEmpty),
          ...list.where((q) => q.card.options.isNotEmpty)
        ].take(5)) {
          keep(t, q, 2);
        }
        break;
      }
      if (picked[t] == null) return none;
    }

    // Temps des tests objectifs, gardé avant les questions longues.
    final sizes = {
      for (final p in f.parts)
        for (final t in p.tasks)
          if (t.kind == TaskKind.test)
            t: int.parse(p.points) * 2 ~/ p.tasks.length
    };
    left -= sizes.values.fold(0, (a, b) => a + b) * 2;
    if (left < 0) return none;

    // Approfondissement : plusieurs leçons, en commençant par le bon domaine.
    final deep = of(TaskKind.deep).toList();
    for (final (i, t) in deep.indexed) {
      final share = left ~/ (deep.length - i), floor = left - share;
      final near = choices(t);
      final lessons = [
        ...near.where((c) => !reserved.contains(c.id)),
        ...chapters.where((c) => !near.contains(c) && !reserved.contains(c.id)),
        ...near.where((c) => reserved.contains(c.id)),
      ].take(3).map((c) => c.id).toSet();
      final long = <ExamQuestion>[];
      // Une question longue par leçon, pour que l’exercice en croise plusieurs.
      for (final id in lessons) {
        final q = open
            .where((q) =>
                q.chapterId == id &&
                !taken.contains(q) &&
                left - q.card.points * 3 >= floor)
            .firstOrNull;
        if (q == null) continue;
        long.add(q);
        taken.add(q);
        left -= q.card.points * 3;
      }
      final brief = _draw([
        for (final q in automatic)
          if (lessons.contains(q.chapterId) &&
              q.level == 3 &&
              !taken.contains(q))
            q
      ], math.min(4, (left - floor) ~/ 2), rng);
      if (long.isEmpty && brief.length < 3) return none;
      for (final q in brief) {
        keep(t, q, 2);
      }
      (picked[t] ??= []).addAll(long);
      reserved.addAll([for (final q in picked[t]!) q.chapterId]);
    }

    // Tests objectifs : d’abord les leçons absentes des autres exercices, et
    // les questions à choix avant les mots à compléter.
    for (final t in of(TaskKind.test)) {
      final names = {
        for (final c in chapters)
          if (suits(t, c)) c.id,
        if (domain(t) == null) ''
      };
      final list = <ExamQuestion>[];
      for (final (used, gap) in const [
        (false, false),
        (false, true),
        (true, false),
        (true, true)
      ]) {
        list.addAll(_draw([
          for (final q in automatic)
            if (names.contains(q.chapterId) &&
                t.levels.contains(q.level) &&
                !taken.contains(q) &&
                reserved.contains(q.chapterId) == used &&
                q.card.options.isEmpty == gap)
              q
        ], sizes[t]! - list.length, rng));
      }
      if (list.length < 3) return none;
      left += sizes[t]! * 2;
      for (final level in [1, 2, 3]) {
        for (final q in list.where((q) => q.level == level)) {
          keep(t, q, 2);
        }
      }
    }

    final questions = <ExamQuestion>[];
    for (final p in f.parts) {
      final list = [
        for (final t in p.tasks)
          for (final q in picked[t]!) (t, q)
      ];
      // Un renforcement ou une démonstration vaut plus qu’une réponse d’un mot.
      final units = shareUnits([
        for (final (t, q) in list)
          t.kind == TaskKind.practice || q.written && q.context.isEmpty
              ? q.card.points * 2
              : q.card.points
      ], int.parse(p.points) * 4);
      for (final (i, (t, q)) in list.indexed) {
        questions.add(q.worth(units[i], rng, t.label));
      }
    }
    return (questions, f.minutes - left);
  }

  ExamPaper compose(
      {required Book book,
      required String series,
      required String scope,
      required ExamFormat format,
      int? minutes,
      math.Random? random}) {
    final rng = random ?? math.Random();
    final published = format == ExamFormat.mock
        ? publishedFormat(book.level, series, book.subject)
        : null;
    final time = minutes ?? published?.minutes ?? format.minutes;
    if (published != null &&
        published.followable &&
        published.minutes == time) {
      final (questions, work) = _follow(published, rng);
      if (questions.isNotEmpty) {
        return ExamPaper(
            level: book.level,
            series: series,
            subject: book.subject,
            scope: scope,
            format: format,
            minutes: time,
            work: work,
            questions: questions);
      }
    }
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

/// Ramène un barème quelconque à [total] exactement, par quarts de point :
/// 20 points sans autre précision.
List<int> shareUnits(List<int> points, [int total = examUnits]) {
  if (points.isEmpty) return const [];
  assert(points.length <= total);
  final sum = points.fold(0, (a, b) => a + b);
  final units = [
    for (final p in points) math.max(1, p * total ~/ sum),
  ];
  final order = [for (var i = 0; i < points.length; i++) i];
  int rest(int i) => points[i] * total % sum;
  order.sort((a, b) =>
      rest(a) == rest(b) ? a.compareTo(b) : rest(b).compareTo(rest(a)));
  var missing = total - units.fold(0, (a, b) => a + b);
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
  bool correct(int i) {
    final q = paper.questions[i], card = q.card;
    if (q.written) return false;
    return card.options.isEmpty
        ? acceptsAnswer(answers[i], card.answer,
            subject: card.subject.isEmpty ? null : card.subject,
            question: card.prompt)
        : card.correct(answers[i]);
  }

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

/// Le résultat enregistré d’une activité. Une épreuve de la bibliothèque,
/// comptée en quarts de point, se lit sur 20.
String scoreLabel(Map<String, dynamic> r) =>
    r['kind'] != 'Jeux' && r['total'] == examUnits
        ? '${unitsMark(r['score'])} / 20'
        : '${r['score']} / ${r['total']}';
