import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/capsules.dart';
import 'package:mission_reader/lesson_view.dart';
import 'package:mission_reader/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('L’animation du cours apparaît avec son explication',
      (tester) async {
    lessonIllustration = capsuleForLesson;
    addTearDown(() {
      lessonIllustration = null;
      lessonFullPage = false;
    });
    lessonFullPage = true;
    SharedPreferences.setMockInitialValues({});
    final store = await SharedPreferences.getInstance();
    final doc =
        (jsonDecode(File('assets/lessons.json').readAsStringSync()) as List)
            .cast<Map<String, dynamic>>()
            .firstWhere((d) => d['title'] == 'Équations et balance');
    await tester.pumpWidget(MaterialApp(
        home: Lesson(
            row: {'id': 'x', 'version': 1, 'content': doc}, store: store)));
    await tester.pump(const Duration(seconds: 1));
    await tester.scrollUntilVisible(find.byType(CapsuleView), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.byType(CapsuleView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
