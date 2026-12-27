import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/book_exam_engine.dart';
import 'package:mission_reader/books_model.dart';
import 'package:mission_reader/practice.dart' show PracticeQuestion;
import 'book_exam_support.dart';

ExamPaper paper(Book book,
        {ExamFormat format = ExamFormat.quiz,
        int? minutes,
        int seed = 1,
        String series = '',
        List<Map<String, dynamic>> workshops = const []}) =>
    ExamPool(
            book: book,
            series: series,
            chapters: book.chaptersFor(series),
            all: true,
            workshops: workshops)
        .compose(
            book: book,
            series: series,
            scope: 'Tout le livre',
            format: format,
            minutes: minutes,
            random: Random(seed));

void main() {
  final start = DateTime.utc(2026, 5, 4, 8);

  test('Le tirage équilibre chapitres et niveaux, sans doublon', () {
    for (var seed = 0; seed < 30; seed++) {
      final p = paper(sampleBook(chapters: 5), seed: seed);
      expect(p.questions, hasLength(10));
      expect(p.written, 0);
      expect({for (final q in p.questions) q.card.prompt}, hasLength(10));
      final chapters = <String, int>{}, levels = <int, int>{};
      for (final q in p.questions) {
        chapters.update(q.chapterId, (n) => n + 1, ifAbsent: () => 1);
        levels.update(q.level, (n) => n + 1, ifAbsent: () => 1);
      }
      expect(chapters.values, everyElement(2));
      expect(levels.values.reduce(max) - levels.values.reduce(min),
          lessThanOrEqualTo(1));
      final order = [for (final q in p.questions) q.level];
      expect(order, List.of(order)..sort());
    }
  });

  test('Le hasard fourni rend le sujet reproductible', () {
    String text(int seed) => jsonEncode(
        paper(sampleBook(), format: ExamFormat.mock, seed: seed).toJson());
    expect(text(4), text(4));
    expect(text(4), isNot(text(5)));
  });

  test('Le barème fait toujours 20 points', () {
    for (final format in ExamFormat.values) {
      for (final minutes in [60, 90, 120, 180, 240]) {
        for (final chapters in [1, 3, 12]) {
          final p = paper(sampleBook(chapters: chapters),
              format: format, minutes: minutes);
          expect(p.unitsOf(written: false) + p.unitsOf(written: true), 80);
          expect(p.questions.every((q) => q.units >= 1), isTrue);
          expect(p.written, format == ExamFormat.quiz ? 0 : greaterThan(0));
        }
      }
    }
    expect(shareUnits([1, 1, 1]), [27, 27, 26]);
    final uneven = shareUnits([1, for (var i = 0; i < 20; i++) 10]);
    expect(uneven.first, 1);
    expect(uneven.reduce((a, b) => a + b), 80);
    expect(shareUnits([]), isEmpty);
  });

  test('Le travail estimé tient dans la durée', () {
    for (final minutes in [60, 90, 120, 180, 240]) {
      final p = paper(sampleBook(chapters: 12),
          format: ExamFormat.mock, minutes: minutes);
      expect(p.work, lessThanOrEqualTo(minutes));
      expect(p.short, isFalse, reason: '$minutes');
    }
    expect(
        paper(sampleBook(chapters: 12), format: ExamFormat.homework).work, 60);
    expect(
        paper(sampleBook(chapters: 1), format: ExamFormat.mock).short, isTrue);
  });

  test('Les ateliers du Drive respectent niveau, matière et série', () {
    final book = sampleBook(
        chapters: 2,
        level: 'BAC',
        series: (c) => c == 0 ? ['C', 'D'] : ['C'],
        workshops: (c) => ['lien$c', 'disparu']);
    final rows = [
      sampleWorkshop('lien0', level: 'BAC', series: ['C']),
      sampleWorkshop('libre', level: 'BAC', series: ['C']),
      sampleWorkshop('autre-serie', level: 'BAC', series: ['A1']),
      sampleWorkshop('bepc'),
      sampleWorkshop('physique',
          level: 'BAC', series: ['C'], subject: 'Physique-Chimie'),
      sampleWorkshop('double',
          level: 'BAC', series: ['C'], choice: 'QUESTION  0 du chapitre 0'),
    ];
    List<String> drive(bool all) => [
          for (final q in ExamPool(
                  book: book,
                  series: 'C',
                  chapters: all ? book.chaptersFor('C') : [book.chapters.first],
                  all: all,
                  workshops: rows)
              .automatic)
            if (q.card.prompt.contains(' de ')) q.card.prompt
        ];
    expect(drive(false), ['Choix de lien0', 'Trou de lien0']);
    expect(drive(true), [
      'Choix de lien0',
      'Trou de lien0',
      'Choix de libre',
      'Trou de libre',
      'Trou de double'
    ]);
    // Un atelier sans chapitre compte dans la note, pas dans les relectures.
    final copy = ExamCopy(
        ExamPool(
                book: book,
                series: 'C',
                chapters: book.chaptersFor('C'),
                all: true,
                workshops: rows)
            .compose(
                book: book,
                series: 'C',
                scope: '',
                format: ExamFormat.quiz,
                random: Random(1)),
        start);
    expect(copy.chapters.map((c) => c.id), contains(''));
    expect(copy.urgent.map((c) => c.id),
        unorderedEquals(['chapitre-0', 'chapitre-1']));
    expect(book.chaptersFor('D'), hasLength(1));
    expect(book.chaptersFor('A1'), isEmpty);
  });

  test('Un livre sans question courte reste composable', () {
    final data = sampleBook(chapters: 1);
    final c = data.chapters.single;
    final bare = Book(data.level, data.subject, data.title, [
      Chapter(
          id: c.id,
          title: c.title,
          theme: c.theme,
          series: c.series,
          refs: c.refs,
          lessons: c.lessons,
          workshops: c.workshops,
          skills: c.skills,
          situation: c.situation,
          sections: c.sections,
          keep: c.keep,
          glossary: c.glossary,
          exercises: const [],
          evaluation: c.evaluation)
    ]);
    expect(paper(bare).questions, isEmpty);
    final p = paper(bare, format: ExamFormat.homework);
    expect(p.written, 4);
    expect(p.unitsOf(written: true), 80);
    final copy = ExamCopy(p, start)..seal();
    expect(copy.automaticMark, 0);
    expect(copy.total, 0);
  });

  test('Note, accents, réponses vides et chapitres fragiles', () {
    final copy = ExamCopy(
        paper(sampleBook(), format: ExamFormat.homework, seed: 3), start);
    final all = copy.paper.questions;
    expect(copy.blanks, all.length);
    var expected = 0, lost = 0;
    for (final (i, q) in all.indexed) {
      if (q.written) continue;
      if (q.chapterId == 'chapitre-0') {
        copy.answers[i] = q.card.options.isEmpty ? '12' : '  ';
        lost++;
      } else {
        // « ete » vaut « été » en mathématiques.
        copy.answers[i] = q.card.options.isEmpty ? ' ETE ' : q.card.answer;
        expected += q.units;
      }
    }
    copy.seal();
    expect(copy.automaticScore, expected);
    expect(
        copy.automaticMark, closeTo(expected * 20 / copy.automaticTotal, 1e-9));
    expect(copy.unmarked, 0);
    expect(copy.writtenScore, 0);
    expect(copy.chapters.first.score, 0);
    expect(copy.urgent, isNotEmpty);
    expect(copy.missed, hasLength(lost));
  });

  test('L’unité demandée ne coûte pas de point, une autre unité si', () {
    const card = PracticeQuestion(
        'Pythagore', 'Combien mesure MN en cm ?', [], '4,5', 'Calcul', '', 1,
        subject: 'Mathématiques');
    const paper = ExamPaper(
        level: 'BEPC',
        series: '',
        subject: 'Mathématiques',
        scope: 'Tout le livre',
        format: ExamFormat.quiz,
        minutes: 15,
        work: 2,
        questions: [
          ExamQuestion(
              card: card, chapterId: 'a', chapter: 'A', level: 1, units: 80)
        ]);
    final copy = ExamCopy(paper, DateTime(2026));
    for (final own in ['4,5 cm', '4.5cm', '4,50 centimètres']) {
      copy.answers[0] = own;
      expect(copy.automaticMark, 20, reason: own);
    }
    for (final own in ['4,5 m', '4,5 cm²', '45 cm']) {
      copy.answers[0] = own;
      expect(copy.automaticMark, 0, reason: own);
    }
  });
  test('Les accents comptent dans une matière de langue', () {
    final copy = ExamCopy(paper(sampleBook(subject: 'Français')), start);
    final i = copy.paper.questions.indexWhere((q) => q.card.options.isEmpty);
    copy.answers[i] = 'ete';
    expect(copy.correct(i), isFalse);
    copy.answers[i] = 'Été';
    expect(copy.correct(i), isTrue);
  });

  test('La partie rédigée est bornée et attend l’élève', () {
    final copy =
        ExamCopy(paper(sampleBook(), format: ExamFormat.homework), start);
    final all = copy.paper.questions;
    final w = [
      for (final (i, q) in all.indexed)
        if (q.written) i
    ];
    copy.onPaper.add(w[0]);
    copy.answers[w[1]] = 'Ma démonstration';
    copy.seal();
    expect(copy.unmarked, 2);
    copy.mark(w[0], 999);
    copy.mark(w[1], -4);
    copy.mark(0, 5);
    expect(copy.unmarked, 0);
    expect(copy.writtenScore, all[w[0]].units);
    expect(copy.marks.containsKey(0), isFalse);
  });

  test('L’échéance fait foi et les alertes suivent le temps', () {
    final copy = ExamCopy(paper(sampleBook()), start);
    int left(Duration d) => copy.left(start.add(d));
    expect(left(Duration.zero), 900);
    expect(left(const Duration(seconds: 1, milliseconds: 1)), 899);
    expect(left(const Duration(minutes: 15)), 0);
    expect(left(const Duration(days: 3)), 0);
    expect(left(const Duration(hours: -2)), 900);
    expect(ExamAlert.at(451, 900), ExamAlert.none);
    expect(ExamAlert.at(450, 900), ExamAlert.half);
    expect(ExamAlert.at(300, 900), ExamAlert.five);
    expect(ExamAlert.at(60, 900), ExamAlert.one);
  });

  test('Les notes s’écrivent avec une virgule et deux décimales au plus', () {
    expect(formatMark(15.3333), '15,33');
    expect(formatMark(12.5), '12,5');
    expect(formatMark(20.0), '20');
    expect(formatMark(10), '10');
    expect(formatMark(0), '0');
    expect(formatMark(19.75), '19,75');
    expect(unitsPoints(5), '1,25 point');
    expect(unitsPoints(8), '2 points');
    expect(formatMinutes(90), '1 h 30');
    expect(formatMinutes(65), '1 h 05');
    expect(formatMinutes(15), '15 min');
    // Aucune copie incomplète ne peut s’afficher « 20 ».
    expect(formatMark(79 * 20 / 80), '19,75');
  });

  test('Une copie mémorisée revient intacte, une copie abîmée est refusée', () {
    final copy = ExamCopy(paper(sampleBook(), format: ExamFormat.mock), start)
      ..answers[0] = 'réponse'
      ..flags.add(2)
      ..onPaper.add(3)
      ..index = 4;
    final raw = jsonEncode(copy.toJson());
    expect(jsonEncode(ExamCopy.fromJson(jsonDecode(raw)).toJson()), raw);
    for (final edit in <void Function(Map)>[
      (d) => d['index'] = 999,
      (d) => d['answers'] = {'88': 'x'},
      (d) => d['schema'] = 2,
      (d) => d['paper']['questions'] = [],
      (d) => d['paper']['questions'][0]['units'] = 60,
    ]) {
      final d = jsonDecode(raw) as Map;
      edit(d);
      expect(() => ExamCopy.fromJson(d), throwsFormatException);
    }
  });

  test('Les livres embarqués donnent des sujets dans les trois formats', () {
    final rows =
        (jsonDecode(File('assets/workshops.json').readAsStringSync())['lessons']
                as List)
            .cast<Map<String, dynamic>>();
    for (final file in Directory('assets/livres')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))) {
      final book = Book.parse(file.readAsStringSync());
      final tracks = book.level == 'BEPC'
          ? {''}
          : {for (final c in book.chapters) ...c.series};
      for (final series in tracks) {
        for (final format in ExamFormat.values) {
          final p =
              paper(book, series: series, format: format, workshops: rows);
          expect(p.automatic, greaterThanOrEqualTo(5), reason: file.path);
          expect(p.unitsOf(written: false) + p.unitsOf(written: true), 80);
          final keys = {
            for (final q in p.questions)
              (q.context, q.card.prompt, q.card.answer)
          };
          expect(keys, hasLength(p.questions.length), reason: file.path);
          final copy = ExamCopy(p, start);
          for (final (i, q) in p.questions.indexed) {
            if (!q.written) copy.answers[i] = q.card.answer;
          }
          expect(copy.automaticScore, copy.automaticTotal, reason: file.path);
        }
      }
    }
  });

  test('Une épreuve enregistrée se lit sur 20', () {
    String label(String kind, int score, int total) =>
        scoreLabel({'kind': kind, 'score': score, 'total': total});
    expect(label('Examens blancs', 35, examUnits), '8,75 / 20');
    expect(label('Examens blancs', 7, 10), '7 / 10');
    expect(label('Jeux', 35, 80), '35 / 80');
  });
}
