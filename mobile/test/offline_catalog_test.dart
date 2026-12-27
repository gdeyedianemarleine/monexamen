import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/api_config.dart';
import 'package:mission_reader/campus.dart';
import 'package:mission_reader/campus_index.dart';
import 'package:mission_reader/main.dart' as app;
import 'package:mission_reader/offline_catalog.dart';
import 'package:mission_reader/series.dart';
import 'package:mission_reader/study.dart';
import 'package:mission_reader/welcome.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    study.clear();
  });
  test('Cours et ateliers accessibles et profils isolés par série', () async {
    final all = await offlineRows();
    expect(all.where((r) => r['order'] != null), hasLength(599));
    expect(all.length, greaterThan(599));
    final keys = <Object>{};
    for (final track in ['', ...bacSeries]) {
      final exam = track.isEmpty ? 'BEPC' : 'BAC';
      await study.select(exam, track);
      final filtered = await offlineDocuments();
      expect(filtered, isNotEmpty);
      expect(filtered.every((d) => d['level'] == exam), isTrue);
      for (final r in all.where((r) => matchesSeries(r, exam, track))) {
        keys.add(r['id']);
        if (exam == 'BAC' && r['series'] is List)
          expect(r['series'], contains(track));
      }
    }
    expect(all.where((r) => !keys.contains(r['id'])).map((r) => r['order']),
        isEmpty);
    expect(keys, hasLength(all.length));
    await study.record('Jeux', 'Mathématiques', 2, 3);
    study.clear();
    await study.load();
    expect(study.label, 'BAC GC2');
    expect(study.results.single['score'], 2);
    expect(study.results.single['series'], 'GC2');
  }, skip: !offline);

  testWidgets('Démarrage local, série, index et lecteur sans réseau',
      (t) async {
    await t.runAsync(offlineRows);
    t.view.physicalSize = const Size(360, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final calls = <Uri>[];
    final old = account.client;
    final client = MockClient((request) async {
      calls.add(request.url);
      return http.Response('', 503);
    });
    account.client = client;
    addTearDown(() {
      account.client = old;
      client.close();
    });
    await http.runWithClient(() async {
      app.main();
      await t.pumpAndSettle();
      expect(find.byType(StudyChoice), findsOneWidget);
      for (final value in ['BAC', 'F4', 'Enregistrer mon choix']) {
        final f = find.text(value);
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }
      expect(account.id, isNull);
      expect(study.label, 'BAC F4');
      expect(find.byType(Campus), findsOneWidget);
      await t.tap(find.text('Profil'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Tous les espaces'));
      await t.tap(find.text('Tous les espaces'));
      await t.pumpAndSettle();
      expect(find.byType(CampusIndex), findsOneWidget);
      await t.tap(find.byTooltip('Retour'));
      await t.pumpAndSettle();
      await t.tap(find.text('Explorer'));
      await t.pumpAndSettle();
      final first = (await offlineDocuments()).first;
      await t.enterText(find.byType(TextField), first['title']);
      await t.pumpAndSettle();
      await t.ensureVisible(find.widgetWithText(ListTile, first['title']));
      await t.tap(find.widgetWithText(ListTile, first['title']));
      await t.pumpAndSettle();
      expect(find.byType(app.Lesson), findsOneWidget);
      await t.tap(find.byTooltip('Activer la reprise'));
      await t.pumpAndSettle();
      await t.tap(find.text('Activer'));
      await t.pumpAndSettle();
      expect(find.byTooltip('Notes du cours'), findsOneWidget);
      await t.ensureVisible(find.text('Suivant'));
      await t.tap(find.text('Suivant'));
      await t.pumpAndSettle();
      expect(find.textContaining('Étape 2 /'), findsOneWidget);
      await t.tap(find.byTooltip('Retour'));
      await t.pumpAndSettle();
      await t.tap(find.text('Accueil'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Reprendre'));
      await t.tap(find.text('Reprendre'));
      await t.pumpAndSettle();
      expect(find.textContaining('Étape 2 /'), findsOneWidget);
      await t.tap(find.byTooltip('Retour'));
      await t.pumpAndSettle();
      final dynamic campus = t.state(find.byType(Campus));
      campus.go(13);
      await t.pumpAndSettle();
      final erase = find.text('Effacer mes données élève locales');
      await t.scrollUntilVisible(erase, 200,
          scrollable: find.byType(Scrollable).first);
      await t.pumpAndSettle();
      await t.tap(erase);
      await t.pumpAndSettle();
      await t.tap(find.text('Effacer').last);
      await t.pumpAndSettle();
      expect(find.byType(StudyChoice), findsOneWidget);
      await study.load();
      expect(study.exam, isEmpty);
      expect(calls, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    }, () => client);
  }, skip: !offline);
}
