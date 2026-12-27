import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/book_exam_engine.dart';
import 'package:mission_reader/book_exam_formats.dart';
import 'package:mission_reader/books_model.dart';

void main() {
  final books = [
    for (final f in Directory('assets/livres').listSync().whereType<File>())
      if (f.path.endsWith('.json')) Book.parse(f.readAsStringSync())
  ];
  final rows =
      (jsonDecode(File('assets/workshops.json').readAsStringSync())['lessons']
              as List)
          .cast<Map<String, dynamic>>();
  Book bookOf(PublishedFormat f) =>
      books.firstWhere((b) => b.level == f.level && b.subject == f.subject);
  ExamPaper compose(Book book, String series, int seed,
          {ExamFormat format = ExamFormat.mock,
          int? minutes,
          bool drive = false,
          List<Chapter>? chapters}) =>
      ExamPool(
              book: book,
              series: series,
              chapters: chapters ?? book.chaptersFor(series),
              all: chapters == null,
              workshops: drive ? rows : const [])
          .compose(
              book: book,
              series: series,
              scope: '',
              format: format,
              minutes: minutes,
              random: Random(seed));

  test('Durées et coefficients relevés dans les formats', () {
    final found = {
      for (final f in publishedFormats)
        '${f.level}${f.series} ${f.subject}': (f.minutes, f.coefficient)
    };
    expect(found, {
      'BEPC Mathématiques': (120, null),
      'BEPC Physique-Chimie': (120, 1),
      'BEPC Sciences de la Vie et de la Terre': (90, null),
      'BEPC Histoire-Géographie': (90, null),
      'BEPC EDHC': (90, null),
      'BEPC Français': (120, 1),
      'BEPC Anglais': (120, 1),
      'BEPC Allemand': (90, null),
      'BEPC Espagnol': (90, null),
      'BEPC Arts plastiques': (90, null),
      'BEPC Éducation musicale': (90, null),
      'BACA1 Mathématiques': (180, 3),
      'BACA2 Mathématiques': (120, 2),
      'BACC Mathématiques': (240, 5),
      'BACD Mathématiques': (240, 4),
    });
    for (final series in ['', 'A', 'B', 'E', 'G2']) {
      expect(publishedFormat('BAC', series, 'Mathématiques'), isNull);
    }
    expect(publishedFormat('BAC', 'C', 'Philosophie'), isNull);
    expect(publishedFormat('BEPC', '', 'EPS'), isNull);
  });

  for (final f in publishedFormats) {
    final name = '${f.level} ${f.series} ${f.subject}';
    test('$name : points publiés sur 20', () {
      if (f.subject == 'Français') {
        // Trois sujets possibles, chacun noté sur 20.
        expect(f.parts.map((p) => p.points), everyElement('20'));
      } else {
        final ends = [
          for (final p in f.parts)
            [for (final n in p.points.split(' à ')) int.parse(n)]
        ];
        expect(ends.fold(0, (n, e) => n + e.first), lessThanOrEqualTo(20));
        expect(ends.fold(0, (n, e) => n + e.last), greaterThanOrEqualTo(20));
      }
      expect(f.followable || f.missing.isNotEmpty, isTrue);
      expect(f.parts.map((p) => p.tasks.isEmpty).toSet(), hasLength(1));
    });

    test('$name : sujets composés avec le livre', () {
      final book = bookOf(f);
      final chapters = book.chaptersFor(f.series);
      for (var i = 0; i < f.domains.length; i++) {
        for (final key in f.domains[i]) {
          expect(
              book.chapters.any((c) => c.theme == key || c.id == key), isTrue,
              reason: key);
        }
      }
      for (var seed = 0; seed < 300; seed++) {
        final p = compose(book, f.series, seed, drive: seed.isOdd);
        final why = '$name, tirage $seed';
        expect(p.minutes, f.minutes);
        expect(p.guided, f.followable, reason: why);
        expect(p.unitsOf(written: false) + p.unitsOf(written: true), 80);
        expect(p.work, lessThanOrEqualTo(p.minutes), reason: why);
        if (!f.followable) continue;
        expect(p.short, isFalse, reason: '$why : ${p.work}');
        expect(p.questions.map((q) => (q.context, q.card.prompt)).toSet(),
            hasLength(p.questions.length));
        expect({for (final q in p.questions) q.part}.toList(), [
          for (final part in f.parts)
            for (final t in part.tasks) t.label
        ]);
        final themes = {for (final c in chapters) c.id: c};
        for (final part in f.parts) {
          final labels = {for (final t in part.tasks) t.label};
          expect(
              p.questions
                  .where((q) => labels.contains(q.part))
                  .fold(0, (n, q) => n + q.units),
              int.parse(part.points) * 4,
              reason: '$why ${part.name}');
          for (final t in part.tasks) {
            final list = p.questions.where((q) => q.part == t.label).toList();
            final lessons = {for (final q in list) q.chapterId};
            if (t.domain != null) {
              expect(lessons.every((id) => f.inDomain(themes[id]!, t.domain!)),
                  isTrue,
                  reason: '$why ${t.label}');
            }
            switch (t.kind) {
              case TaskKind.test:
                // Un demi-point par question, comme dans les exemples.
                expect(list,
                    hasLength(int.parse(part.points) * 2 ~/ part.tasks.length),
                    reason: why);
                expect(
                    list.every((q) => !q.written && t.levels.contains(q.level)),
                    isTrue);
              case TaskKind.practice:
                expect(lessons, hasLength(1));
                expect(list.every((q) => q.level == 2), isTrue);
                expect(list.length, inInclusiveRange(3, 5));
              case TaskKind.deep:
                expect(lessons.length, greaterThan(1), reason: why);
                expect(list.every((q) => q.level == 3), isTrue);
                expect(list.any((q) => q.written), isTrue, reason: why);
              case TaskKind.situation:
                expect(lessons, hasLength(1));
                expect(list.every((q) => q.context.isNotEmpty), isTrue);
            }
          }
        }
        // Les exercices liés aux compétences les couvrent toutes.
        final tied = {
          for (final part in f.parts)
            for (final t in part.tasks)
              if (t.turn != null || t.domain != null) t.label
        };
        for (var i = 0; i < f.domains.length; i++) {
          expect(
              p.questions.any((q) =>
                  tied.contains(q.part) && f.inDomain(themes[q.chapterId]!, i)),
              isTrue,
              reason: '$why, domaine $i');
        }
        // Reprise : l’exercice de chaque question est conservé.
        final copy = ExamCopy(p, DateTime.utc(2026));
        expect(
            jsonEncode(
                ExamCopy.fromJson(jsonDecode(jsonEncode(copy))).toJson()),
            jsonEncode(copy.toJson()));
      }
    });
  }

  test('Autre durée, peu de chapitres, Interrogation et Devoir', () {
    final f = publishedFormat('BEPC', '', 'Physique-Chimie')!;
    final book = bookOf(f);
    expect(compose(book, '', 1, minutes: 60).guided, isFalse);
    final physics = book.chapters.where((c) => f.inDomain(c, 0)).toList();
    expect(compose(book, '', 1, chapters: physics).guided, isFalse);
    for (final format in [ExamFormat.quiz, ExamFormat.homework]) {
      final p = compose(book, '', 1, format: format);
      expect(p.guided, isFalse);
      expect(p.minutes, format.minutes);
    }
    // Un seul chapitre : jamais de sujet vide ni de barème faux.
    for (final f in publishedFormats) {
      final book = bookOf(f);
      for (final c in book.chaptersFor(f.series)) {
        final p = compose(book, f.series, 3, chapters: [c]);
        expect(p.unitsOf(written: false) + p.unitsOf(written: true), 80,
            reason: c.id);
        expect(p.work, lessThanOrEqualTo(p.minutes));
      }
    }
  });
}
