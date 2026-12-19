import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/tools.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late http.Client old;
  late List<Map<String, dynamic>> calls;
  late List<Map<String, dynamic>> rows;
  late int createStatus;
  late int? route;
  late Completer<http.Response>? lateList, lateCreate;
  final subject = find.byKey(const ValueKey('supportSubject'));
  final message = find.byKey(const ValueKey('supportMessage'));
  http.Response json(Object body, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'Content-Type': 'application/json'});
  Map<String, dynamic> ticket(String title, String content) => {
        'id': '0123456789abcdef0123456789abcdef',
        'subject': title,
        'message': content,
        'status': 'open',
        'reply': '',
        'createdAt': '2026-01-18T12:30:00.000000+00:00',
        'updatedAt': '2026-01-18T12:30:00.000000+00:00',
      };
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    old = account.client;
    createStatus = 201;
    calls = [];
    rows = [];
    lateList = null;
    lateCreate = null;
    route = null;
    account.client = MockClient((req) async {
      final data =
          jsonDecode(utf8.decode(req.bodyBytes)) as Map<String, dynamic>;
      if (req.url.path == '/api/accounts') {
        if (data['action'] == 'logout') return json({});
        return json({
          'id': data['alias'],
          'alias': data['alias'],
          'token': 'test-token'
        });
      }
      expect(req.url.path, '/api/support');
      expect(req.method, 'POST');
      expect(req.headers['Authorization'], 'Bearer test-token');
      expect(req.followRedirects, isFalse);
      calls.add(data);
      switch (data['action']) {
        case 'list':
          if (lateList != null) return lateList!.future;
          return json({'tickets': rows, 'more': false});
        case 'create':
          if (lateCreate != null) return lateCreate!.future;
          if (createStatus != 201) return json({}, createStatus);
          final row = ticket(data['subject'], data['message']);
          rows.add(row);
          return json({'ticket': row}, 201);
        case 'delete':
          rows.removeWhere((row) => row['id'] == data['id']);
          return json({'deleted': true});
        default:
          throw StateError('Action inattendue');
      }
    });
  });
  Future<void> open(WidgetTester t, {bool guest = false}) async {
    t.view.physicalSize = const Size(420, 1650);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    if (!guest) await account.login('A', 'password');
    await t.pumpWidget(MaterialApp(home: toolsScreen(100, (id) => route = id)));
    await t.pump();
    if (lateList == null) await t.pumpAndSettle();
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    await account.logout();
    account.client = old;
  }

  Future<void> tap(WidgetTester t, String text) async {
    final finder = find.text(text).first;
    await t.ensureVisible(finder);
    await t.tap(finder);
    await t.pumpAndSettle();
  }

  testWidgets('E100 invité, aucun transfert et lien de connexion', (t) async {
    try {
      await open(t, guest: true);
      expect(calls, isEmpty);
      expect(find.byType(TextField), findsNothing);
      await tap(t, 'Se connecter');
      expect(route, 3);
    } finally {
      await close(t);
    }
  });
  testWidgets('E100 validation, création, réponse et suppression confirmée',
      (t) async {
    try {
      await open(t);
      expect(calls, [
        {'action': 'list'}
      ]);
      await tap(t, 'Envoyer ma demande');
      expect(calls, hasLength(1));
      expect(find.textContaining('Indique un sujet'), findsOneWidget);
      await t.enterText(subject, ' Accès ');
      await t.enterText(message, ' Où retrouver ma leçon ? ');
      await tap(t, 'Envoyer ma demande');
      expect(calls.last, {
        'action': 'create',
        'subject': 'Accès',
        'message': 'Où retrouver ma leçon ?'
      });
      expect(find.textContaining('Demande transmise'), findsOneWidget);
      expect(find.textContaining('En attente'), findsOneWidget);
      expect(t.widget<TextField>(message).controller!.text, isEmpty);
      rows.single
          .addAll({'status': 'closed', 'reply': 'Ouvre la bibliothèque.'});
      await tap(t, 'Actualiser');
      expect(find.textContaining('Clôturée'), findsOneWidget);
      await tap(t, 'Accès');
      expect(find.text('Ouvre la bibliothèque.'), findsOneWidget);
      await tap(t, 'Supprimer');
      await tap(t, 'Annuler');
      expect(calls, hasLength(3));
      await tap(t, 'Supprimer');
      await tap(t, 'Confirmer la suppression');
      expect(calls.last,
          {'action': 'delete', 'id': '0123456789abcdef0123456789abcdef'});
      expect(find.text('Aucune demande pour le moment.'), findsOneWidget);
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    } finally {
      await close(t);
    }
  });
  testWidgets('E100 requête refusée ou réponse invalide, texte conservé',
      (t) async {
    try {
      await open(t);
      await t.enterText(subject, 'Abonnement');
      await t.enterText(message, 'Question privée');
      for (final status in [409, 401, 500, 200]) {
        createStatus = status;
        await tap(t, 'Envoyer ma demande');
        expect(
            t.widget<TextField>(message).controller!.text, 'Question privée');
        expect(find.textContaining('Demande transmise'), findsNothing);
        expect(find.textContaining('En attente'), findsNothing);
      }
      await account.logout();
      await t.pumpAndSettle();
      expect(find.text('Question privée'), findsNothing);
      expect(find.byType(TextField), findsNothing);
    } finally {
      await close(t);
    }
  });
  testWidgets('E100 les réponses tardives du compte précédent sont ignorées',
      (t) async {
    try {
      lateList = Completer<http.Response>();
      await open(t);
      final pending = lateList!;
      lateList = null;
      await account.logout();
      await account.login('B', 'password');
      await t.pump();
      pending.complete(json({
        'tickets': [ticket('Ancien compte', 'Confidentiel')],
        'more': false
      }));
      await t.pumpAndSettle();
      expect(calls, hasLength(2));
      expect(find.text('Ancien compte'), findsNothing);
      expect(find.text('Aucune demande pour le moment.'), findsOneWidget);
    } finally {
      await close(t);
    }
  });

  testWidgets('E100 double appui et panne réseau sans fausse confirmation',
      (t) async {
    try {
      await open(t);
      lateCreate = Completer<http.Response>();
      await t.enterText(subject, 'Accès');
      await t.enterText(message, 'Question sur un pass');
      final send = find.text('Envoyer ma demande');
      await t.tap(send);
      await t.tap(send);
      await t.pump();
      expect(calls.where((c) => c['action'] == 'create'), hasLength(1));
      expect(find.textContaining('Demande transmise'), findsNothing);
      lateCreate!.completeError(http.ClientException('offline'));
      await t.pumpAndSettle();
      expect(find.textContaining('Opération non confirmée'), findsOneWidget);
      expect(t.widget<TextField>(message).controller!.text,
          'Question sur un pass');
      expect(find.textContaining('En attente'), findsNothing);
    } finally {
      await close(t);
    }
  });
}
