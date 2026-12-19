import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/campus_feed.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<Map<String, dynamic>> lessons;
  setUpAll(() async {
    final data =
        jsonDecode(await rootBundle.loadString('assets/lessons.json')) as List;
    final subjects = <String>{};
    lessons = [
      for (final row in data)
        if (subjects.add(row['subject'])) {'content': row}
    ];
    final fonts = FontLoader('Roboto')
      ..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await Future.wait([fonts.load(), icons.load()]);
  });
  final actions = <String>[];
  final opened = <Map<String, dynamic>>[];
  final subjects = <String>[];
  setUp(() {
    actions.clear();
    subjects.clear();
    opened.clear();
  });
  Future<void> show(WidgetTester tester, double width,
      {double scale = 1, bool empty = false}) async {
    tester.view.physicalSize = Size(width, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
            body: MediaQuery(
                data: MediaQueryData(
                    size: Size(width, 850),
                    textScaler: TextScaler.linear(scale),
                    disableAnimations: scale > 1),
                child: CampusFeed(
                    rows: empty ? [] : lessons,
                    onOpen: actions.add,
                    onLesson: opened.add,
                    onSubject: subjects.add,
                    exam: 'BAC',
                    series: 'D')))));
    await tester.pumpAndSettle();
  }

  testWidgets('Matières, sélection du cours et accès rapides', (tester) async {
    await show(tester, 390);
    await tester.tap(find.text('Maths').first);
    expect(subjects.single, 'Mathématiques');
    await tester.tap(find.byTooltip('Cours suivant'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Commencer'));
    expect(opened.single, same(lessons[1]));
    for (final tool in ['Recherche', 'Agenda', 'Profil']) {
      await tester.tap(find.byTooltip(tool));
    }
    for (final name in [
      'Exercices',
      'Devoirs',
      'Interros',
      'Jeux',
      'Labo',
      'Annales',
      'Outils',
      'Progression',
      'Tous les cours'
    ]) {
      final target = find.text(name);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
    }
    expect(actions, [
      'Recherche',
      'Agenda',
      'Profil',
      'Exercices',
      'Devoirs',
      'Interrogations',
      'Jeux',
      'Labo',
      'Annales',
      'Outils',
      'Progression',
      'Cours'
    ]);
  });
  testWidgets('Ouvrir une carte du fil et glisser sur la couverture',
      (tester) async {
    await show(tester, 1100);
    final first = lessons.first['content']['title'];
    expect(find.text(first), findsOneWidget);
    await tester.fling(find.text('Commencer'), const Offset(-150, 0), 700);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Commencer'));
    expect(opened.single, same(lessons[1]));
    await tester.tap(find.text(first));
    expect(opened.last, same(lessons.first));
    await tester.tap(find.byTooltip('Matières suivantes'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Catalogue vide sans cours inventé', (tester) async {
    await show(tester, 320, empty: true);
    expect(find.text('Commencer'), findsNothing);
    await tester.tap(find.text('Explorer'));
    expect(actions.last, 'Labo');
  });
  for (final size in [
    (320.0, 2.0),
    (375.0, 1.0),
    (740.0, 1.0),
    (1150.0, 1.0)
  ]) {
    testWidgets('Fil ${size.$1} et échelle ${size.$2}', (tester) async {
      await show(tester, size.$1, scale: size.$2);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
          find.text(lessons.last['content']['title']), 400,
          scrollable: find.byType(Scrollable).first);
      expect(tester.takeException(), isNull);
    });
  }
}
