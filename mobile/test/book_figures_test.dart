import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/book_figures.dart';
import 'package:mission_reader/books_model.dart';
import 'package:mission_reader/design.dart';

Book read(String path) => Book.parse(File(path).readAsStringSync());
Iterable<BookFigure> figuresOf(Book b) => [
      for (final c in b.chapters)
        for (final s in c.sections)
          for (final x in s.blocks)
            if (x.figure != null) x.figure!
    ];

void main() {
  final book = read('test/fixtures/livre-essai.json');

  test('Nombres et graduations', () {
    expect(frenchNumber(1960), '1960');
    expect(frenchNumber(12500), '12\u00a0500');
    expect(frenchNumber(7300.5, group: 4), '7\u00a0300,5');
    expect(frenchNumber(-.25), '−0,25');
    expect(frenchNumber(.1 + .2), '0,3');
    expect(frenchNumber(1234567), '1\u00a0234\u00a0567');
    expect(axisTicks(0, 9, 5), [0, 2, 4, 6, 8, 10]);
    expect(axisTicks(-2, 3, 6), [-2, -1, 0, 1, 2, 3]);
    expect(axisTicks(.1, .3, 4), [.1, .15, .2, .25, .3]);
    expect(axisTicks(5, 5, 4).length, greaterThan(1));
  });

  test('Le texte alternatif contient toutes les données', () {
    final all = figuresOf(book).map(describeFigure).toList();
    expect(all[1], contains('7 août 1960 : Indépendance de la Côte d’Ivoire'));
    expect(all[2], contains('Cacao : 12\u00a0500\u00a0t'));
    expect(all[3], contains('y = 2x + 3 passe par (−2 ; −1), (3 ; 9)'));
    expect(all[4], contains('retour à l’étape 1'));
    expect(all[5], contains('Angle droit en A, noté BAC.'));
    expect(all[5], contains('BC : 5 cm.'));
    expect(all[6], contains('Cercle de centre O, de rayon 5'));
    expect(all[0], contains('Flèche de G vers F′.'));
    expect(all[0], isNot(contains('Points A, B, G, P, R')));
  });

  test('Flèches et noms de points sont validés', () {
    Book parse(Map<String, dynamic> extra) {
      final raw =
          jsonDecode(File('test/fixtures/livre-essai.json').readAsStringSync())
              as Map;
      final figure = raw['chapters'][0]['sections'][1]['blocks'][0]['figure'];
      (figure as Map).addAll(extra);
      return Book.parse(jsonEncode(raw));
    }

    expect(parse({}).chapters, isNotEmpty);
    for (final bad in <Map<String, dynamic>>[
      {
        'fleches': ['GZ']
      },
      {
        'fleches': ['GG']
      },
      {
        'fleches': ['GPA']
      },
      {
        'noms': {'Z': 'F'}
      },
      {
        'noms': {'P': ''}
      },
      {
        'noms': {'P': 'beaucoup trop long'}
      },
      {
        'noms': ['P']
      },
    ]) {
      expect(() => parse(bad), throwsFormatException, reason: '$bad');
    }
  });

  test('Un nuage de points n’est pas décrit comme une courbe', () {
    final cloud = BookFigure('courbe', {
      'x': 'rang',
      'y': 'valeur',
      'curves': [
        {
          'label': 'Points de la série',
          'nuage': true,
          'points': [
            [1, 2],
            [3, 5]
          ]
        }
      ]
    });
    expect(describeFigure(cloud),
        contains('Points de la série a pour points non reliés (1 ; 2)'));
  });

  test('Les angles codés droits le sont dans tous les livres', () {
    for (final f in Directory('assets/livres')
        .listSync()
        .where((f) => f.path.endsWith('.json'))
        .map((f) => f.path)
        .followedBy(['test/fixtures/livre-essai.json'])) {
      for (final figure in figuresOf(read(f))) {
        if (figure.kind != 'geometrie') continue;
        Offset at(String name) {
          final p = figure.data['points'][name] as List;
          return Offset((p[0] as num).toDouble(), (p[1] as num).toDouble());
        }

        for (final a in (figure.data['droits'] ?? const []) as List) {
          final u = at(a[0]) - at(a[1]), v = at(a[2]) - at(a[1]);
          expect((u.dx * v.dx + u.dy * v.dy) / (u.distance * v.distance),
              closeTo(0, .03),
              reason: '$f : $a dans ${jsonEncode(figure.data['points'])}');
        }
      }
    }
  });

  for (final (width, scale) in [(320.0, 1.6), (375.0, 1.0), (1280.0, 1.0)]) {
    testWidgets('Figures à $width, texte × $scale', (t) async {
      final handle = t.ensureSemantics();
      t.view.physicalSize = Size(width, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (final figure in figuresOf(book)) {
        await t.pumpWidget(MaterialApp(
            theme: missionTheme(),
            home: MediaQuery(
                data: MediaQueryData(
                    size: Size(width, 800),
                    textScaler: TextScaler.linear(scale)),
                child: Scaffold(
                    body: SingleChildScrollView(
                        child: BookFigureView(figure))))));
        expect(t.takeException(), isNull, reason: figure.kind);
        expect(find.bySemanticsLabel(describeFigure(figure)), findsOneWidget);
      }
      // Données limites : valeurs nulles, courbe plate, points alignés.
      for (final (kind, data) in <(String, Map<String, dynamic>)>[
        (
          'barres',
          {
            'items': [
              {'label': 'Rien', 'value': 0}
            ]
          }
        ),
        (
          'courbe',
          {
            'x': 'temps',
            'y': 'valeur',
            'curves': [
              {
                'points': [
                  [1960, 5],
                  [2020, 5]
                ]
              }
            ]
          }
        ),
        (
          'geometrie',
          {
            'points': {
              'A': [0, 0],
              'B': [4, 0]
            },
            'segments': ['AB']
          }
        ),
        (
          'geometrie',
          {
            'points': {
              'A': [1, 1]
            }
          }
        ),
      ]) {
        await t.pumpWidget(MaterialApp(
            home: Scaffold(body: BookFigureView(BookFigure(kind, data)))));
        expect(t.takeException(), isNull, reason: kind);
      }
      handle.dispose();
    });
  }
}
