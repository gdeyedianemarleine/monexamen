import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/api_config.dart';
import 'package:mission_reader/lesson_view.dart' show lessonFullPage;
import 'package:mission_reader/main.dart' as app;
import 'package:mission_reader/offline_catalog.dart';
import 'package:mission_reader/student.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'Une leçon interrompue conserve la correction et permet de rectifier une erreur',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    await restartStudentSession();
    final prefs = await SharedPreferences.getInstance();
    final rows = await t.runAsync(offlineRows);
    final row = rows!
        .firstWhere((r) => r['content']['title'] == 'Équations et balance');
    Future<void> launch() async {
      await t.pumpWidget(const SizedBox.shrink());
      await restartStudentSession();
      await t.pumpWidget(MaterialApp(home: app.Lesson(row: row, store: prefs)));
      await t.pumpAndSettle();
    }

    Future<void> press(String label) async {
      final f = find.text(label);
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await launch();
    for (int i = 0; i < 10; i++) {
      await press('Suivant');
    }
    await press('5x = 28');
    expect(prefs.getKeys().where((k) => k.endsWith('/attempt')), isEmpty);
    await t.tap(find.byTooltip('Activer la reprise'));
    await t.pumpAndSettle();
    await press('Activer');
    await launch();
    expect(find.textContaining('À revoir'), findsOneWidget);
    await press('Suivant');
    await t.enterText(find.byType(TextField), '7');
    await press('Vérifier');
    await press('Suivant');
    await press('5');
    await press('Suivant');
    await press('Suivant');
    expect(find.textContaining('2 / 4 pts'), findsOneWidget);
    await press('Réessayer cette question');
    await press('5x = 20');
    for (int i = 0; i < 4; i++) {
      await press('Suivant');
    }
    expect(find.textContaining('4 / 4 pts'), findsOneWidget);
    await press('Enregistrer mon résultat');
    await launch();
    expect(find.text('Résultat enregistré'), findsOneWidget);
    final data = jsonDecode(prefs.getString('student.v2.guest')!);
    expect(data['results'].single['points'], 4);
  }, skip: !offline);

  testWidgets('Réponses, étapes vues et page complète reprises après relance',
      (t) async {
    SharedPreferences.setMockInitialValues({
      'student.v2.guest': '{"flags":["rememberGuest"]}',
    });
    await restartStudentSession();
    final prefs = await SharedPreferences.getInstance();
    final rows = await t.runAsync(offlineRows);
    final row = rows!
        .firstWhere((r) => r['content']['title'] == 'Équations et balance');
    Future<void> launch() async {
      lessonFullPage = false;
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(MaterialApp(home: app.Lesson(row: row, store: prefs)));
      await t.pumpAndSettle();
    }

    await launch();
    await t.tap(find.text('Page complète'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('5x = 28'));
    await t.pumpAndSettle();
    await t.tap(find.text('5x = 28'));
    await t.pumpAndSettle();
    await launch();
    expect(find.textContaining('Page complète · 0 / 4 pts'), findsOneWidget);
    expect(find.text('Ton choix'), findsOneWidget);
    final top = t.getTopLeft(find.text('Ton choix')).dy;
    expect(top, inInclusiveRange(0, 600));
    final key = prefs.getKeys().singleWhere((k) => k.endsWith('/attempt'));
    // Une sauvegarde antérieure, sans les nouveaux champs, reste lisible.
    await prefs.setString(key, '{"checks":{"choice":true},"saved":false}');
    await prefs.setString(key.replaceFirst('/attempt', ''), 'choice');
    await launch();
    expect(find.textContaining('Étape 11 / 15 · 2 / 4 pts'), findsOneWidget);
    expect(find.text('Bravo !'), findsOneWidget);
    await prefs.setString(key, '{abîmé');
    await launch();
    expect(find.textContaining('Étape 11 / 15 · 0 / 4 pts'), findsOneWidget);
  }, skip: !offline);
}
