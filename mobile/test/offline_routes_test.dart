// flutter test --dart-define=MISSION_OFFLINE=true test/offline_routes_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/api_config.dart';
import 'package:mission_reader/campus.dart';
import 'package:mission_reader/campus_feed.dart';
import 'package:mission_reader/campus_index.dart';
import 'package:mission_reader/catalog.dart';
import 'package:mission_reader/design.dart';
import 'package:mission_reader/workshops.dart';
import 'package:mission_reader/main.dart' show Lesson;
import 'package:mission_reader/offline_catalog.dart';
import 'package:mission_reader/series.dart';
import 'package:mission_reader/student.dart';
import 'package:mission_reader/study.dart';
import 'package:mission_reader/welcome.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Observer extends NavigatorObserver {
  final stack = <Route<dynamic>>[];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    stack.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    stack.remove(route);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Hors ligne · catalogue, 150 recherches, ouvertures et retours',
      (t) async {
    expect(live, isFalse);
    expect(titles, hasLength(150));
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 690);
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});

    final attempts = <Uri>[];
    final client = MockClient((request) async {
      attempts.add(request.url);
      throw http.ClientException('Réseau désactivé');
    });
    final original = account.client;
    account.client = client;
    addTearDown(() {
      account.client = original;
      client.close();
      study.clear();
    });

    await http.runWithClient(() async {
      final rows = await t.runAsync(() => offlineRows());
      expect(rows!.length, greaterThan(599));
      expect(rows.map((row) => row['id']).toSet(), hasLength(rows.length));
      await study.select('BAC', 'G2');
      await t.runAsync(() async {
        await preloadStudentLessons();
        await preloadStudentPapers();
      });
      study.clear(); // Simulate relaunch with the locally stored profile.
      expect(account.id, isNull);
      final observer = _Observer();
      await t.pumpWidget(MaterialApp(
        theme: missionTheme(),
        navigatorObservers: [observer],
        home: const WelcomeFlow(child: Campus()),
      ));

      String step = 'Accueil';
      Future<void> frame() async {
        // Repeating animations make pumpAndSettle unreliable here.
        await t.pump();
        // Flush the cached asset future created outside fake time.
        await t.runAsync(() async {});
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 350));
        expect(t.takeException(), isNull, reason: step);
        expect(attempts, isEmpty, reason: step);
      }

      await frame();
      await frame();
      expect(study.label, "BAC G2");
      expect(find.byType(CampusFeed), findsOneWidget);
      final feed = t.widget<CampusFeed>(find.byType(CampusFeed));
      final scoped = rows.where((row) => matchesSeries(row, 'BAC', 'G2'));
      expect(feed.rows.map((r) => r['id']),
          unorderedEquals(scoped.map((r) => r['id'])));
      expect(feed.rows.any((r) => r['content']['subject'] == 'Comptabilité'),
          isTrue);

      Future<void> enterIndex() async {
        final profile = find.descendant(
            of: find.byType(NavigationBar), matching: find.text('Profil'));
        await t.tap(profile);
        await frame();
        final index = find.text('Tous les espaces');
        await t.ensureVisible(index);
        await frame();
        await t.tap(index);
        await frame();
        expect(find.byType(CampusIndex), findsOneWidget, reason: step);
      }

      final indexTitles = <String, String>{};
      for (int id = 1; id <= titles.length; id++) {
        step = 'E${id.toString().padLeft(3, '0')}';
        if (find.byType(CampusIndex).evaluate().isEmpty) {
          await enterIndex();
        }
        final search = find.byType(TextField);
        await t.enterText(search, step);
        await frame();
        expect(find.byType(ListTile), findsOneWidget, reason: step);
        final tile = find.byKey(ValueKey(step));
        final title = (t.widget<ListTile>(tile).title! as Text).data!.trim();
        expect(title, isNotEmpty, reason: step);
        expect(indexTitles[title], isNull,
            reason: '$step · titre dupliqué « $title »');
        indexTitles[title] = step;
        expect(find.text('Accès réservé'), findsNothing, reason: step);
        await t.tap(tile);
        await frame();
        expect(find.byType(CampusIndex), findsNothing, reason: step);
        expect(find.byType(Scaffold), findsWidgets, reason: step);
        expect(find.byType(ErrorWidget), findsNothing, reason: step);
        if (id == 11 || id == 12) {
          expect(observer.stack, hasLength(1), reason: step);
          final bar = t.widget<NavigationBar>(find.byType(NavigationBar));
          expect(bar.selectedIndex, id == 11 ? 0 : 4, reason: step);
          continue;
        }
        expect(observer.stack, hasLength(3), reason: step);
        if (id == 7 || id == 8) {
          expect(find.byType(StudyChoice), findsOneWidget, reason: step);
        } else {
          expect(observer.stack.last.settings.name, '/$id', reason: step);
        }
        await t.binding.handlePopRoute();
        await frame();
        expect(observer.stack, hasLength(2), reason: step);
        expect(find.byType(CampusIndex), findsOneWidget, reason: step);
        expect(
            t.widget<EditableText>(find.byType(EditableText)).controller.text,
            step,
            reason: step);
      }
      expect(indexTitles, hasLength(150));
      expect(study.label, 'BAC G2');
      expect(account.id, isNull);
      await t.pumpWidget(const SizedBox.shrink());
      await frame();
    }, () => client);
  }, skip: !offline, timeout: const Timeout(Duration(minutes: 4)));

  testWidgets('Ateliers interactifs et changement de classe', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(offlineRows);
    await study.select('BEPC', '');
    await t.pumpWidget(const MaterialApp(home: Workshops()));
    await t.pumpAndSettle();
    final first = find.text('Pourquoi un objet flotte-t-il ?');
    expect(first, findsOneWidget);
    await t.tap(first);
    await t.pumpAndSettle();
    expect(find.byType(Lesson), findsOneWidget);
    await t.ensureVisible(find.text('Suivant'));
    await t.tap(find.text('Suivant'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Retourner la carte'));
    await t.tap(find.text('Retourner la carte'));
    await t.pumpAndSettle();
    expect(find.textContaining('Une balle flotte'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await study.select('BAC', 'D');
    await t.pumpAndSettle();
    expect(first, findsNothing);
    await t.enterText(find.byType(TextField), 'flotte-t-il');
    await t.pumpAndSettle();
    expect(find.text('Aucune notion trouvée'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'équation horaire');
    await t.pumpAndSettle();
    expect(find.text('Lire une équation horaire'), findsOneWidget);
    await study.select('BEPC', '');
    await t.pumpAndSettle();
    expect(find.text('Lire une équation horaire'), findsNothing);
  }, skip: !offline);
}
