import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/main.dart' as mission;

const name = 'mission_lab_qa';

Future<void> labJourney(WidgetTester tester) async {
  final data = (await tester
      .runAsync(() => rootBundle.loadString('assets/lessons.json')))!;
  final lessons = (jsonDecode(data) as List).cast<Map<String, dynamic>>();
  expect(lessons.length, greaterThanOrEqualTo(303));
  expect(lessons.map((row) => row['subject']).toSet().length, 13);
  mission.main();
  await tester.pumpAndSettle();
  expect(find.text('MISSION BEPC & BAC'), findsOneWidget);

  Future<void> press(String label) async {
    final button = find.text(label);
    expect(button, findsOneWidget, reason: label);
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pump(const Duration(milliseconds: 100));
  }

  await press('Laboratoire');
  await tester.pumpAndSettle();
  for (final entry in const {
    'Loi d’Ohm': '0,30 A',
    'Trajectoire et énergie': '45°',
    'Dérivée et tangente': '8',
    'Lentilles et foyer': '+5 δ',
    'Réseaux alimentaires': 'La chenille',
  }.entries) {
    tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(0);
    await tester.pumpAndSettle();
    await press(entry.key);
    await tester.pumpAndSettle();
    await press('Animer');
    await tester.pump(const Duration(milliseconds: 120));
    await press('Pause');
    await tester.pumpAndSettle();
    expect(
        tester.widget<Slider>(find.byType(Slider).last).value, greaterThan(0));
    await press('Réinitialiser');
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(find.byType(Slider).last).value, 0);
    await press('Teste ta compréhension');
    await tester.pumpAndSettle();
    await press(entry.value);
    await tester.pumpAndSettle();
    expect(find.textContaining('Exact !'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }
  await tester.pageBack();
  await tester.pumpAndSettle();
  expect(find.text('Explorer les parcours'), findsOneWidget);
}
