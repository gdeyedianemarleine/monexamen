import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/api_config.dart';
import 'package:mission_reader/study.dart';
import 'package:mission_reader/welcome.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    study.clear();
  });

  test('Deux bilans enregistrés en même temps sont conservés', () async {
    await study.select('BAC', 'C');
    await Future.wait([
      study.record('quiz', 'Mathématiques', 3, 4),
      study.record('quiz', 'Physique-Chimie', 1, 4),
    ]);
    expect(study.results.map((r) => r['subject']),
        ['Physique-Chimie', 'Mathématiques']);
    study.clear();
    await study.load();
    expect(study.results, hasLength(2));
    expect(study.label, 'BAC C');
  }, skip: !offline);

  test('Un bilan enregistré pendant un chargement est conservé', () async {
    await study.select('BAC', 'C');
    await Future.wait(
        [study.record('quiz', 'Mathématiques', 3, 4), study.load()]);
    expect(study.results, hasLength(1));
  }, skip: !offline);

  test('Un parcours refusé ne bloque pas les enregistrements suivants',
      () async {
    await expectLater(study.select('BAC', 'Z'), throwsFormatException);
    await study.select('BEPC', '');
    await study.record('quiz', 'Anglais', 2, 2);
    expect(study.results.single['subject'], 'Anglais');
  }, skip: !offline);

  testWidgets('Le premier choix hors ligne ne propose pas de déconnexion',
      (t) async {
    await t.pumpWidget(MaterialApp(home: StudyChoice(onDone: () {})));
    await t.pumpAndSettle();
    expect(find.text('Enregistrer mon choix'), findsOneWidget);
    expect(find.text('Se déconnecter'), findsNothing);
  }, skip: !offline);
}
