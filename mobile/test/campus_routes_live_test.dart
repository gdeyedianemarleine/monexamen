// Complement the compiled browser run with a narrow layout and route assertions.
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/api_config.dart';
import 'package:mission_reader/campus.dart';
import 'package:mission_reader/campus_index.dart';
import 'package:mission_reader/design.dart';
import 'package:mission_reader/document_reader.dart';
import 'package:mission_reader/study.dart';
import 'package:mission_reader/welcome.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Visits extends NavigatorObserver {
  final List<Route<dynamic>> stack = [];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      stack.add(route);
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      stack.remove(route);
}

void main() {
  testWidgets(
      'BAC GC2 · recherche, destination et retour des 150 entrées à 320 px',
      (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final raw =
        await t.runAsync(() => rootBundle.loadString('assets/lessons.json'));
    final docs =
        (jsonDecode(raw!) as List).where((d) => d['level'] == 'BAC').take(4);
    final data = utf8.encode(jsonEncode({
      'role': null,
      'lessons': [
        for (final (i, d) in docs.indexed)
          {
            'id': 'doc$i',
            'version': 1,
            'content': d,
            'series': ['GC2']
          }
      ]
    }));
    final old = account.client;
    final client = MockClient((r) async {
      switch (r.url.path) {
        case '/documents/classes.json':
          return http.Response(
              jsonEncode([
                {
                  'id': '1' * 64,
                  'pages': 2,
                  'series': ['GC2'],
                  'level': 'BAC',
                  'title': 'Dessin de construction',
                  'subject': 'Construction',
                  'kind': 'Exercice'
                }
              ]),
              200);
        case '/api/accounts':
          return http.Response(
              '{"id":"learner","alias":"tester","token":"local"}', 200);
        case '/api/study':
          return http.Response(
              '{"exam":"BAC","series":"GC2","results":[]}', 200);
        case '/api/lessons':
          return http.Response.bytes(data, 200);
        case '/api/community':
          return http.Response(
              '{"parents":[],"children":[],"classes":[]}', 200);
        default:
          return http.Response('"Non disponible"', 403);
      }
    });
    account.client = client;
    addTearDown(() async {
      await account.logout();
      study.clear();
      account.client = old;
      client.close();
    });
    await account.login('tester', 'local-tests');
    final visits = _Visits();
    Future<void> frame() async {
      for (int n = 0; n < 6; n++) {
        await t.pump(const Duration(milliseconds: 120));
      }
      expect(t.takeException(), isNull);
    }

    await http.runWithClient(() async {
      await t.pumpWidget(MaterialApp(
          theme: missionTheme(),
          navigatorObservers: [visits],
          home: const WelcomeFlow(child: Campus())));
      await t.pumpAndSettle();
      final dynamic campus = t.state(find.byType(Campus));
      expect(campus.rows.length, 4);
      for (int i = 1; i <= 150; i++) {
        final label = 'E${i.toString().padLeft(3, '0')}';
        if (find.byType(CampusIndex).evaluate().isEmpty) {
          campus.go(153);
          await frame();
        }
        await t.enterText(find.byType(TextField), label);
        await frame();
        expect(find.byType(ListTile), findsOneWidget, reason: label);
        await t.tap(find.byType(ListTile));
        await frame();
        if ([1, 11, 12, 90].contains(i)) {
          expect(visits.stack.length, 1, reason: label);
          expect(campus.tab, {12: 2, 90: 1}[i] ?? 0, reason: label);
          if (i == 12 || i == 90) {
            final docs = find.text('Documents de classe');
            expect(docs, findsOneWidget);
            await t.ensureVisible(docs);
            await frame();
            final bounds = t.getRect(docs);
            expect(bounds.left, greaterThanOrEqualTo(0));
            expect(bounds.right, lessThanOrEqualTo(320));
            await t.tap(docs);
            await frame();
            expect(find.byType(ClassDocumentsPage), findsOneWidget);
            final reader =
                t.widget<ClassDocumentsPage>(find.byType(ClassDocumentsPage));
            expect(reader.exam, 'BAC');
            expect(reader.series, 'GC2');
            expect(find.text('Documents de classe'), findsOneWidget);
            await t.binding.handlePopRoute();
            await frame();
            expect(campus.tab, i == 12 ? 2 : 1);
            expect(visits.stack.length, 1);
          }
          continue;
        }
        expect(visits.stack.length, 3, reason: label);
        if (i >= 3 && i <= 6) {
          expect(find.text('Quitter la session ?'), findsOneWidget);
          await t.tap(find.text('Annuler'));
        } else {
          if (![2, 7, 8, 89].contains(i))
            expect(visits.stack.last.settings.name, '/$i', reason: label);
          if (i == 2) expect(find.text('Passer'), findsOneWidget);
          if (i == 7 || i == 8)
            expect(find.byType(StudyChoice), findsOneWidget);
          await t.binding.handlePopRoute();
        }
        await frame();
        expect(visits.stack.length, 2, reason: label);
        expect(find.byType(CampusIndex), findsOneWidget, reason: label);
        expect(
            t.widget<TextField>(find.byType(TextField)).controller?.text ??
                t
                    .widget<EditableText>(find.byType(EditableText))
                    .controller
                    .text,
            label);
        expect(account.alias, 'tester');
      }
      await t.pumpWidget(const SizedBox.shrink());
      await account.logout();
    }, () => client);
  }, skip: !live, timeout: const Timeout(Duration(minutes: 4)));
}
