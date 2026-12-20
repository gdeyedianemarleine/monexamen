// flutter test --dart-define=MISSION_OFFLINE=true test/offline_routes_test.dart
// Optionally pass --dart-define=MISSION_TEST_SCANS=/path/to/documents to use
// the same local scan tree that the packaging step appends to the web build.
import 'dart:convert';
import 'dart:io' show File;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:mission_reader/document_reader.dart';
import 'package:mission_reader/offline_catalog.dart';
import 'package:mission_reader/series.dart';
import 'package:mission_reader/student.dart';
import 'package:mission_reader/study.dart';
import 'package:mission_reader/welcome.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _scans = String.fromEnvironment('MISSION_TEST_SCANS');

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

// Overlay only the packaged scans, leaving Flutter's other assets untouched.
void _mountScans(WidgetTester t) {
  if (_scans.isEmpty) return;
  final messenger = t.binding.defaultBinaryMessenger;
  messenger.setMockMessageHandler('flutter/assets', (message) async {
    final key = utf8.decode(Uint8List.sublistView(message!));
    const prefix = 'assets/scans/';
    if (!key.startsWith(prefix)) {
      return messenger.delegate.send('flutter/assets', message);
    }
    final relative = key.substring(prefix.length);
    if (!RegExp(
            r'^(?:(?:index|classes)\.json|[a-zA-Z0-9_-]+/[1-9][0-9]*\.(?:jpg|webp))$')
        .hasMatch(relative)) {
      throw FormatException('Chemin inattendu : $key');
    }
    return ByteData.sublistView(File('$_scans/$relative').readAsBytesSync());
  });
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
    _mountScans(t);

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
      expect(rows, hasLength(599));
      expect(rows!.map((row) => row['id']).toSet(), hasLength(599));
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

  testWidgets('Hors ligne · ouvrir un vrai scan G2 et ses pages extrêmes',
      (t) async {
    _mountScans(t);
    final rows = await fetchClassDocuments();
    final scoped = rows.where((r) => r.matches('BAC', 'G2', '', ''));
    expect(scoped, isNotEmpty);
    final ref = scoped.first.document;
    for (final n in {1, ref.pages}) {
      final bytes = await fetchDocumentPage(ref, n);
      expect(bytes.length, greaterThan(1000));
    }
    await t.pumpWidget(
        const MaterialApp(home: ClassDocumentsPage(exam: 'BAC', series: 'G2')));
    await t.pumpAndSettle();
    final tile = find.byType(ListTile).first;
    await t.ensureVisible(tile);
    await t.tap(tile);
    await t.pumpAndSettle();
    expect(find.byType(DocumentReader), findsOneWidget);
    expect(find.byType(Image), findsWidgets);
    expect(t.takeException(), isNull);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(ClassDocumentsPage), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  }, skip: !offline || _scans.isEmpty);
}
