import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/student.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(preloadStudentLessons);
  late http.Client old;
  late Map<String, dynamic> remote;
  late int version;
  late List<String> calls;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await restartStudentSession();
    old = account.client;
    remote = {};
    version = 0;
    calls = [];
    account.client = MockClient((req) async {
      http.Response reply(dynamic data, [int code = 200]) =>
          http.Response.bytes(utf8.encode(jsonEncode(data)), code,
              headers: {'Content-Type': 'application/json'});
      if (req.url.path == '/api/accounts') {
        return reply({'id': 'opaque', 'alias': 'ami', 'token': 'testtoken'});
      }
      expect(req.url.path, '/api/progress');
      expect(req.headers['Authorization'], 'Bearer testtoken');
      calls.add(req.method);
      if (req.method == 'PUT') {
        final raw = utf8.decode(req.bodyBytes);
        for (final key in [
          'testtoken',
          'test-password',
          'mon surnom',
          'texte privé',
          'notes',
          'agenda',
          'essay',
          'alias',
          'secret',
          'token'
        ]) {
          expect(raw, isNot(contains(key)));
        }
        final body = jsonDecode(raw);
        if (body['version'] != version) return reply('Conflit', 409);
        remote = body['data'];
        version++;
      } else {
        expect(req.method, 'GET');
      }
      return reply({'version': version, 'data': remote});
    });
  });
  Future<void> open(WidgetTester t, int id) async {
    await t.pumpWidget(MaterialApp(
        home: StatefulBuilder(
            builder: (context, change) =>
                studentScreen(id, (target) => change(() => id = target)))));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String label) async {
    final finder = find.text(label).first;
    await t.ensureVisible(finder);
    await t.tap(finder);
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    if (find.byType(AlertDialog).evaluate().isNotEmpty) return;
    await t.pumpAndSettle();
  }

  Future<void> run(WidgetTester t, Future<void> Function() body) async {
    t.view.physicalSize = const Size(480, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    try {
      await account.login('ami', 'test-password');
      await body();
    } finally {
      await t.pumpWidget(const SizedBox.shrink());
      await account.logout();
      account.client = old;
    }
  }

  testWidgets('Aucun transfert invité', (t) async {
    await open(t, 13);
    expect(find.text('Sauvegarder mes progrès'), findsNothing);
    expect(calls, isEmpty);
    account.client = old;
  });
  testWidgets('Transfert volontaire, reprise et suppression distante',
      (t) async {
    await run(t, () async {
      await open(t, 12);
      await t.enterText(find.byType(TextFormField).first, 'mon surnom');
      await open(t, 23);
      await tap(t, 'Suite');
      await open(t, 28);
      await t.enterText(find.byType(TextFormField).last, 'texte privé');
      await tap(t, 'Enregistrer la note');
      await open(t, 34);
      await tap(t, '12');
      await tap(t, '15');
      await tap(t, 'Vérifier');
      await open(t, 13);
      await tap(t, 'Sauvegarder mes progrès');
      await tap(t, 'Annuler');
      expect(calls, isEmpty);
      await tap(t, 'Sauvegarder mes progrès');
      await tap(t, 'Accepter et envoyer');
      expect(calls, ['PUT']);
      expect(remote['attempts'].length, 1);
      expect(remote['pages'].length, 1);
      await open(t, 23);
      await tap(t, 'Suite');
      await open(t, 13);
      await tap(t, 'Restaurer mes progrès');
      await tap(t, 'Annuler');
      await open(t, 23);
      expect(find.textContaining('Bloc 3 /'), findsOneWidget);
      await open(t, 13);
      await tap(t, 'Restaurer mes progrès');
      await tap(t, 'Remplacer mes résultats');
      expect(find.textContaining('Bonjour mon surnom'), findsOneWidget);
      await open(t, 23);
      expect(find.textContaining('Bloc 2 /'), findsOneWidget);
      await open(t, 28);
      expect(find.text('texte privé'), findsOneWidget);
      await open(t, 13);
      await tap(t, 'Supprimer la sauvegarde distante');
      await tap(t, 'Confirmer la suppression');
      expect(calls, ['PUT', 'GET', 'GET', 'GET', 'PUT']);
      expect(remote, isEmpty);
      expect(version, 2);
      await tap(t, 'Restaurer mes progrès');
      expect(find.text('Aucune sauvegarde sur ce compte.'), findsOneWidget);
      await open(t, 40);
      expect(find.textContaining('1/1'), findsOneWidget);
    });
  });
  testWidgets('Conflit, sauvegarde falsifiée et version vide', (t) async {
    await run(t, () async {
      await open(t, 13);
      version = 3;
      remote = {'schema': 5};
      await tap(t, 'Sauvegarder mes progrès');
      await tap(t, 'Accepter et envoyer');
      expect(find.textContaining('Une autre version existe'), findsOneWidget);
      expect(version, 3);
      expect(remote['schema'], 5);
      await tap(t, 'Restaurer mes progrès');
      expect(find.textContaining('Sauvegarde incompatible'), findsOneWidget);
      expect(find.text('Remplacer mes résultats'), findsNothing);
      remote = {};
      version = 4;
      await tap(t, 'Restaurer mes progrès');
      expect(find.text('Aucune sauvegarde sur ce compte.'), findsOneWidget);
      await tap(t, 'Sauvegarder mes progrès');
      await tap(t, 'Accepter et envoyer');
      expect(version, 5);
    });
  });
}
