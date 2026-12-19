import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Reprise, correction et score de la leçon du studio',
      (tester) async {
    final doc = jsonDecode(File('../web/example.json').readAsStringSync());
    final row = {'id': 'demo', 'version': 1, 'content': doc};
    final rows = decodeLibrary(jsonEncode({
      'lessons': [row]
    }));
    SharedPreferences.setMockInitialValues({
      'student.v2.guest': '{"flags":["rememberGuest"]}',
      '$endpoint/demo/1': 'choice',
    });
    final prefs = await SharedPreferences.getInstance();
    await tester
        .pumpWidget(MaterialApp(home: Lesson(row: rows.single, store: prefs)));
    await tester.tap(find.text('1 200 F CFA'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2 / 3 pts'), findsOneWidget);
    expect(find.textContaining('Bravo'), findsOneWidget);
    doc['schema'] = 2;
    expect(
        () => decodeLibrary(jsonEncode({
              'lessons': [row]
            })),
        throwsFormatException);
  });
}
