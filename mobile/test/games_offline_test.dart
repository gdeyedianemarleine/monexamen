// flutter test --dart-define=MISSION_OFFLINE=true test/games_offline_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/api_config.dart';
import 'package:mission_reader/campus.dart';
import 'package:mission_reader/design.dart';
import 'package:mission_reader/games.dart';
import 'package:mission_reader/offline_catalog.dart';
import 'package:mission_reader/study.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Hors ligne : du campus au score local, sans réseau', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(375, 812);
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final attempts = <Uri>[];
    final client = MockClient((r) async {
      attempts.add(r.url);
      throw http.ClientException('Réseau désactivé');
    });
    final previous = account.client;
    account.client = client;
    addTearDown(() {
      account.client = previous;
      client.close();
      study.clear();
    });
    Future<void> frame() async {
      for (int i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(t.takeException(), isNull);
    }

    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await t.pump();
      await t.tap(f);
      await frame();
    }

    await http.runWithClient(() async {
      await t.runAsync(offlineRows);
      await study.select('BEPC', '');
      await t
          .pumpWidget(MaterialApp(theme: missionTheme(), home: const Campus()));
      await t.runAsync(() async {});
      await frame();
      await t.tap(find.text('Jeux').last);
      await frame();
      await tap(find.text('Entrer dans la salle de jeux'));
      // Le catalogue embarqué alimente tous les jeux.
      expect(find.textContaining('Il faut au moins'), findsNothing);
      await tap(find.text('Vrai ou faux ?'));
      await tap(find.text('Commencer'));
      final dynamic s = t.state(find.byType(ClaimGame));
      final int count = s.claims.length;
      for (int i = 0; i < count; i++) {
        await tap(find.text(s.claim.truth ? 'Vrai' : 'Faux'));
        await tap(find
            .text(i + 1 == count ? 'Voir mon bilan' : 'Affirmation suivante'));
      }
      expect(find.text('Score enregistré sur cet appareil.'), findsOneWidget);
      final String subject = s.subject;
      await t.pumpWidget(const SizedBox.shrink());
      study.clear();
      await study.load();
      final saved = study.results.single;
      expect(saved['kind'], 'Jeux');
      expect(saved['subject'], subject);
      expect(saved['subject'], isNot('Toutes les matières'));
      expect([saved['score'], saved['total']], [count, count]);
      expect(attempts, isEmpty);
    }, () => client);
  }, skip: !offline);
}
