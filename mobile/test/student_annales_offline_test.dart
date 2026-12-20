import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/api_config.dart';
import 'package:mission_reader/student.dart';
import 'package:mission_reader/study.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'Annales intégrées · BEPC, sessions puis disciplines et sujets distincts',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    await restartStudentSession();
    study.clear();
    await study.select('BEPC', '');
    await t.runAsync(() => preloadStudentPapers());
    t.view.physicalSize = const Size(460, 4100);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    int id = 41;
    await t.pumpWidget(MaterialApp(
        home: StatefulBuilder(
            builder: (_, update) =>
                studentScreen(id, (v) => update(() => id = v)))));
    await t.pumpAndSettle();
    expect(find.textContaining('84 références'), findsOneWidget);
    final headings = [
      'Session 2026',
      'Histoire-Géographie',
      'Session 2025',
      'Espagnol',
      'Français'
    ];
    final positions =
        headings.map((title) => t.getTopLeft(find.text(title)).dy).toList();
    expect(positions, orderedEquals([...positions]..sort()));
    expect(find.textContaining('BAC ·'), findsNothing);
    await t.enterText(find.byType(TextFormField), '2026 geographie');
    await t.pumpAndSettle();
    expect(find.textContaining('3 références'), findsOneWidget);
    expect(find.textContaining('Histoire-Géographie · zone'), findsNWidgets(3));
    final first = find.textContaining('Frise de la création');
    await t.tap(first);
    await t.pumpAndSettle();
    expect(id, 45);
    expect(find.textContaining('BEPC · 3e'), findsWidgets);
    await t.tap(find.text('Retour au catalogue'));
    await t.pumpAndSettle();
    expect(find.text('2026 geographie'), findsOneWidget);
    expect(find.textContaining('3 références'), findsOneWidget);
  }, skip: !offline);
}
