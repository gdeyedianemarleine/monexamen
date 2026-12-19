import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/lab3d.dart';
import 'package:mission_reader/lab3d_model.dart';
import 'package:mission_reader/lab3d_scenario.dart';

const sample = {
  'scene': 'projectile',
  'goal': 'compare',
  'light': 'aurore',
  'camera': 'right',
  'low': 10,
  'high': 21,
  'angle': 40,
  'descending': false,
  'context': 'Le ballon survole le terrain virtuel.',
};

void main() {
  test(
      'Les scénarios locaux sont réalisables, sans cible initialement atteinte',
      () {
    final seed = Random(33);
    for (final s in LabScene.values) {
      for (final mode in LabScenario.goals.keys) {
        for (int i = 0; i < 30; i++) {
          final x = LabScenario.local(s, mode, seed: seed);
          expect(x.reached(x.start), isFalse);
          expect(x.reached(x.end), isTrue);
          expect(x.start.b, x.end.b);
          expect(x.start.stats.first.$2, isNot(x.end.stats.first.$2));
          expect(x.online, isFalse);
        }
      }
    }
  });
  test('Format, plages et limites du moteur', () {
    for (final invalid in [
      {'low': -1},
      {'goal': 'target'},
      {'scene': 'other'},
      {'high': 18},
      {'angle': 44},
      {'context': 'Visiter https://test.invalid.'},
      {'context': 'texte privé 0123456789.'},
      {'code': 'html'},
      {'camera': 'other'},
      {'descending': 1},
    ]) {
      expect(
          () => LabScenario.parse(
              {...sample, ...invalid}, LabScene.projectile, 'compare'),
          throwsFormatException);
    }
  });
  testWidgets('Création sans réseau et scénario de réglage', (t) async {
    await t.pumpWidget(const MaterialApp(home: Lab3D(initialModel: 'orbit')));
    await t.pumpAndSettle();
    await t.tap(find.text('Créer un scénario'));
    await t.pumpAndSettle();
    await t.tap(find.text('Retrouver un réglage'));
    await t.pumpAndSettle();
    await t.tap(find.text('Générer hors ligne'));
    await t.pumpAndSettle();
    expect(find.text('Scénario local'), findsOneWidget);
    expect(find.textContaining('Ajuste le premier curseur'), findsWidgets);
    await t.ensureVisible(find.byTooltip('Quitter le scénario'));
    await t.tap(find.byTooltip('Quitter le scénario'));
    await t.pumpAndSettle();
    expect(find.text('Scénario local'), findsNothing);
  });
  testWidgets('Accord ponctuel, envoi minimal et résultat vérifiable',
      (t) async {
    final old = account.client;
    int calls = 0;
    account.client = MockClient((r) async {
      if (r.url.path == '/api/accounts') {
        if (jsonDecode(r.body)['action'] == 'logout')
          return http.Response('{}', 200);
        return http.Response(
            jsonEncode({'id': 'id', 'alias': 'alias', 'token': 'token'}), 200);
      }
      calls++;
      expect(r.url.path, '/api/lab-ai');
      expect(jsonDecode(r.body),
          {'scene': 'projectile', 'goal': 'compare', 'consent': true});
      expect(r.headers['Authorization'], 'Bearer token');
      return http.Response.bytes(
          utf8.encode(jsonEncode({'scenario': sample})), 200);
    });
    try {
      await account.login('alias', 'unit-test-password');
      await t.pumpWidget(const MaterialApp(home: Lab3D()));
      await t.pumpAndSettle();
      await t.tap(find.text('Créer un scénario'));
      await t.pumpAndSettle();
      await t.tap(find.text('Générer avec l’IA en ligne'));
      await t.pumpAndSettle();
      await t.tap(find.text('Annuler'));
      await t.pumpAndSettle();
      expect(calls, 0);
      await t.tap(find.text('Générer avec l’IA en ligne'));
      await t.pumpAndSettle();
      await t.tap(find.text('Autoriser une fois'));
      await t.pumpAndSettle();
      expect(calls, 1);
      expect(
          find.text('Le ballon survole le terrain virtuel.'), findsOneWidget);
      await t.ensureVisible(find.text('Elle augmente'));
      await t.tap(find.text('Elle augmente'));
      await t.pumpAndSettle();
      expect(find.text('Défi réussi !'), findsOneWidget);
      expect(find.text('Essai B'), findsOneWidget);
    } finally {
      await account.logout();
      account.client = old;
    }
  });
}
