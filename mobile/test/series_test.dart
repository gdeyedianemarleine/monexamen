import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/series.dart';

typedef Row = Map<String, dynamic>;

dynamic _read(String path) => jsonDecode(File(path).readAsStringSync());

void main() {
  test('G1, G2 et F3 filtrent les leçons et les sujets sans amalgame', () {
    for (final key in ['G1', 'G2', 'F3']) {
      expect(bacSeries, contains(key));
      final row = {
        'content': {'level': 'BAC'},
        'series': [key]
      };
      final paper = {'exam': 'BAC', 'series': key};
      expect(bacSeries.where((s) => matchesSeries(row, 'BAC', s)), [key]);
      expect(bacSeries.where((s) => matchesPaper(paper, 'BAC', s)), [key]);
    }
  });
  final release = _read('../content/release.json') as Row;
  final lessons = _read('assets/lessons.json') as List;
  final refs = _read('assets/curriculum.json')['lessons'] as Row;
  final variants = _read('../content/recentrage.json') as Row;
  final rows = <Row>[
    for (final meta in release.values)
      {
        'order': meta['number'],
        'ref': meta['ref'],
        'content': {
          'title': meta['title'],
          'level': lessons[meta['number'] - 1]['level'],
        },
      },
  ];

  test('Les 303 titres publiables suivent les niveaux et séries documentés',
      () {
    expect(rows, hasLength(303));
    expect(rows.map((row) => row['order']).toSet(), hasLength(303));
    expect(rows.where((row) => matchesSeries(row, 'BEPC', '')), hasLength(118));
    expect(rows.where((row) => matchesSeries(row, 'BAC', '')), hasLength(185));
    for (final row in rows) {
      final original = lessons[row['order'] - 1];
      final title = original['title'];
      final variant = variants[title];
      expect(row['content']['title'], variant?['title'] ?? title);
      expect(matchesSeries(row, '', ''), isTrue);
      final actual = bacSeries.where((s) => matchesSeries(row, 'BAC', s));
      if (original['level'] == 'BEPC') {
        expect(actual, isEmpty, reason: title);
        expect(matchesSeries(row, 'BEPC', 'D'), isTrue);
        continue;
      }
      // Independent of the URL mapping. Compare with the original scope,
      // except for the activities replaced during editorial review.
      final scope = switch (title) {
        'Lire une courbe de photosynthèse' => 'Tle C',
        'Imagining another past' || 'Reporting an interview' => 'Tle A',
        _ => variant != null ? 'Tle' : refs[title]['scope'] as String,
      };
      final labels = RegExp(r'\b(A1|A2|A|C|D|E)\b')
          .allMatches(scope)
          .map((m) => m[1]!)
          .toSet();
      if (labels.contains('A')) labels.addAll(['A1', 'A2']);
      expect(actual, unorderedEquals(labels.isEmpty ? bacSeries : labels),
          reason: '$title · $scope');
    }
  });

  test('Une référence inconnue ou non repérée ne crée pas de série', () {
    final row = <String, dynamic>{
      'content': {'title': 'Terminale A1', 'level': 'BAC'},
      'order': 135,
    };
    expect(matchesSeries(row, 'BAC', ''), isTrue);
    expect(matchesSeries(row, 'BAC', 'A1'), isFalse);
    row['ref'] = {
      'urls': [null, 7, 'https://example.org/math.pdf#page=13']
    };
    expect(matchesSeries(row, 'BAC', 'A1'), isFalse);
    row['ref'] = {
      ...rows.firstWhere((r) => r['order'] == 135)['ref'],
      'status': 'non_repere'
    };
    expect(matchesSeries(row, 'BAC', 'A1'), isFalse);
    expect(matchesSeries({}, 'BAC', ''), isFalse);
    expect(matchesSeries(row, 'BTS', ''), isFalse);
  });

  test('Le ciblage du serveur accepte les nouveaux cours techniques', () {
    final row = <String, dynamic>{
      'content': {'level': 'BAC'},
      'series': ['F2', 'GC2']
    };
    expect(matchesSeries(row, 'BAC', 'GC2'), isTrue);
    expect(matchesSeries(row, 'BAC', 'F'), isFalse);
    expect(matchesSeries(row, 'BEPC', ''), isFalse);
  });

  test('Les sujets suivent exclusivement la série de chaque fiche', () {
    final papers = (_read('assets/epreuves.json') as List).cast<Row>();
    expect(papers, isNotEmpty);
    for (final paper in papers) {
      final exam = paper['exam'];
      expect(matchesPaper(paper, exam, ''), isTrue);
      expect(matchesPaper(paper, exam == 'BAC' ? 'BEPC' : 'BAC', ''), isFalse);
      if (exam == 'BEPC') {
        expect(matchesPaper(paper, 'BEPC', 'F2'), isTrue);
      } else {
        final matching = [...bacSeries, 'Non précisée']
            .where((s) => matchesPaper(paper, 'BAC', s));
        expect(matching, [paper['series']], reason: paper['title']);
      }
    }
    expect(matchesPaper({'exam': 'BAC', 'series': 'F'}, 'BAC', 'F1'), isFalse);
    expect(matchesPaper({'exam': 'BAC', 'series': 'A1'}, 'BAC', 'A'), isFalse);
    expect(
        matchesPaper({'exam': 'BAC', 'series': 'GC2'}, 'BAC', 'GC2'), isTrue);
    expect(matchesPaper({'exam': 'BAC'}, 'BAC', 'E'), isFalse);
  });
}
