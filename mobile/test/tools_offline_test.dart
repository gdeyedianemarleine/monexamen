import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/api_config.dart' show offline;
import 'package:mission_reader/billing.dart';
import 'package:mission_reader/community.dart';
import 'package:mission_reader/community_api.dart';
import 'package:mission_reader/community_live.dart';
import 'package:mission_reader/student.dart';
import 'package:mission_reader/study.dart';
import 'package:mission_reader/tools.dart';
import 'package:mission_reader/help_labels.dart';
import 'package:mission_reader/offline_catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  if (!offline) return;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    study.clear();
  });
  Future<void> open(WidgetTester t, Widget screen) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(380, 1500);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: screen));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  test('Aucun compte, droit simulé ni transfert distant', () async {
    final local = Account();
    var sent = false;
    local.client = MockClient((_) async {
      sent = true;
      throw StateError('Unexpected request');
    });
    await expectLater(local.register('offline', 'secret'), throwsStateError);
    await expectLater(local.support(), throwsStateError);
    await expectLater(local.billing(), throwsStateError);
    expect(local.id, isNull);
    expect(sent, isFalse);
    final gateway = LessonGateway(Uri.https('example.org', '/api/lessons'));
    await expectLater(gateway.request('dummy'), throwsA(isA<LessonFailure>()));
    expect(passDemo, isFalse);
    expect(passWeb, isFalse);
    final pass = PassSnapshot.fromJson(
        {'enabled': true, 'active': true, 'orders': [], 'expires': 2100000000});
    expect(pass.active, isFalse);
    await expectLater(PassSnapshot.request(plan: '7 jours'), throwsStateError);
  });

  testWidgets('Profil, accès et aide ne sollicitent pas de connexion',
      (t) async {
    await open(t, studentScreen(3, (_) {}));
    expect(find.text('Choisir mon examen'), findsOneWidget);
    expect(find.text('Identifiant'), findsNothing);
    await open(t, toolsScreen(91, (_) {}));
    expect(find.text('Bibliothèque de cet appareil'), findsOneWidget);
    expect(find.textContaining('FCFA'), findsNothing);
    await open(t, toolsScreen(100, (_) {}));
    final field = find.byKey(const ValueKey('localHelp'));
    await t.enterText(field, 'Besoin de relire la question 2');
    await t.pumpAndSettle();
    expect(find.text('Copier le brouillon'), findsOneWidget);
    await t.ensureVisible(find.text('Effacer le brouillon'));
    await t.tap(find.text('Effacer le brouillon'));
    await t.pumpAndSettle();
    expect(find.textContaining('Besoin de relire'), findsNothing);
  });

  testWidgets('Chaque entrée locale possède une activité et un titre distinct',
      (t) async {
    await study.select('BEPC', '');
    await t.runAsync(offlineRows);
    expect(helpLabels.values.toSet().length, 10);
    for (final id in [92, 93, 94, 95, 96, 97, 98, 99]) {
      await open(t, toolsScreen(id, (_) {}));
      expect(find.text(helpLabels[id]!), findsOneWidget);
      if (id == 93) expect(find.text('Lancer le quiz'), findsOneWidget);
      if (id == 94) expect(find.text('Choisir un jeu'), findsOneWidget);
      if (id == 98) {
        final reveal = find.text('Révéler la réponse');
        await t.ensureVisible(reveal);
        await t.tap(reveal);
        await t.pumpAndSettle();
        final win = find.text('Réponse juste · +1');
        await t.ensureVisible(win);
        await t.tap(win);
        await t.pumpAndSettle();
        expect(find.textContaining('Joueur 1 · 1'), findsOneWidget);
      }
    }
  });

  testWidgets('Le bilan dévoile uniquement le parcours choisi sur demande',
      (t) async {
    await study.select('BAC', 'G2');
    await study.record('Exercices', 'Comptabilité', 4, 5);
    await study.select('BEPC', '');
    await study.record('Exercices', 'Anglais', 3, 5);
    await open(t, communityLive(101, (_) {}));
    expect(find.textContaining('Anglais'), findsNothing);
    await t.tap(find.text('Afficher mon bilan'));
    await t.pumpAndSettle();
    expect(find.textContaining('Anglais'), findsOneWidget);
    expect(find.textContaining('Comptabilité'), findsNothing);
    await t.tap(find.text('Masquer le bilan'));
    await t.pumpAndSettle();
    expect(find.textContaining('Anglais'), findsNothing);
  });

  testWidgets('Le studio et les groupes fonctionnent sans clés ni identité',
      (t) async {
    for (final id in [
      111,
      112,
      113,
      114,
      115,
      116,
      117,
      118,
      119,
      120,
      121,
      131,
      150
    ]) {
      await open(t, communityScreen(id, (_) {}));
      expect(find.textContaining('Clé auteur'), findsNothing);
      expect(find.textContaining('Clé de relecture'), findsNothing);
      if (id == 120)
        expect(find.text('Copier le brouillon JSON'), findsOneWidget);
      if (id == 121) {
        await t.enterText(find.byKey(const ValueKey('localHeadcount')), '29');
        await t.pumpAndSettle();
        expect(find.textContaining('8 groupes de 4'), findsOneWidget);
      }
    }
  });
}
