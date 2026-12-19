import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/design.dart';
import 'package:mission_reader/study.dart';
import 'package:mission_reader/welcome.dart';
import 'package:shared_preferences/shared_preferences.dart';

const password = 'test-password';
const privateCode = 'new-recovery-code';
const alias = 'cleo_abc';

class _Home extends StatelessWidget {
  const _Home();
  @override
  Widget build(BuildContext context) => Scaffold(
      body: TextButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                  body: TextButton(
                      onPressed: account.logout,
                      child: const Text('Déconnexion'))))),
          child: const Text('Mon profil')));
}

Future<void> press(WidgetTester t, String label) async {
  final item = find.text(label).first;
  await t.ensureVisible(item);
  await t.pumpAndSettle();
  await t.tap(item);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Future<void> fill(WidgetTester t, int n, String value) async {
  final field = find.byType(TextField).at(n);
  await t.ensureVisible(field);
  await t.enterText(field, value);
}

class _Backend {
  final calls = <String>[];
  String exam = '', series = '';
  bool unavailable = false;
  Future<http.Response> reply(http.Request request) async {
    final data = jsonDecode(utf8.decode(request.bodyBytes));
    final action = data['action'];
    calls.add(action);
    expect(request.followRedirects, isFalse);
    if (request.url.path == '/api/accounts') {
      if (action == 'logout') return http.Response('{}', 200);
      expect(data['secret'], password);
      expect(data['alias'], alias);
      if (action == 'recover') expect(data['code'], 'old-recovery-code');
      return http.Response(
          jsonEncode({
            'id': 'user',
            'alias': alias,
            'token': 'token',
            if (action != 'login') 'code': privateCode
          }),
          200);
    }
    expect(request.url.path, '/api/study');
    expect(request.headers['Authorization'], 'Bearer token');
    if (unavailable) return http.Response('"indisponible"', 503);
    if (action == 'set') {
      exam = data['exam'];
      series = data['series'];
    }
    return http.Response(
        jsonEncode({'exam': exam, 'series': series, 'results': []}), 200);
  }
}

Future<void> withFlow(WidgetTester t, Future<void> Function(_Backend) steps,
    {bool seen = true, Size size = const Size(375, 812)}) async {
  final backend = _Backend();
  SharedPreferences.setMockInitialValues(
      {if (seen) 'mission.welcome.v1': true});
  final original = account.client;
  account.client = MockClient(backend.reply);
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  try {
    await t.pumpWidget(MaterialApp(
        theme: missionTheme(), home: const WelcomeFlow(child: _Home())));
    await t.pump();
    await t.pump();
    expect(find.text('MISSION'), findsNothing,
        reason: 'Aucune durée de splash imposée');
    expect(backend.calls, isEmpty);
    await t.pumpAndSettle();
    await steps(backend);
  } finally {
    await t.pumpWidget(const SizedBox.shrink());
    if (account.id != null) await account.logout();
    account.client = original;
    study.clear();
  }
}

void main() {
  testWidgets('Visite au premier lancement, balayage, puis accès direct',
      (t) async {
    await withFlow(t, (backend) async {
      expect(find.text('Apprends à ton rythme'), findsOneWidget);
      await t.drag(find.byType(PageView), const Offset(-345, 0));
      await t.pumpAndSettle();
      expect(find.text('Fais parler les sciences'), findsOneWidget);
      await press(t, 'Suivant');
      await press(t, 'Commencer');
      expect(find.text('Se connecter'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(MaterialApp(
          theme: missionTheme(), home: const WelcomeFlow(child: _Home())));
      await t.pumpAndSettle();
      expect(find.text('Se connecter'), findsOneWidget);
      expect(backend.calls, isEmpty);
    }, seen: false);
  });

  testWidgets(
      'Inscription, sauvegarde explicite, choix BAC et fermeture depuis une route enfant',
      (t) async {
    await withFlow(t, (backend) async {
      await press(t, 'Créer un compte');
      await fill(t, 0, alias);
      await fill(t, 1, password);
      await fill(t, 2, 'différent');
      await press(t, 'Créer mon compte');
      expect(find.textContaining('différents'), findsOneWidget);
      expect(backend.calls, isEmpty);
      await fill(t, 2, password);
      await press(t, 'Créer mon compte');
      expect(find.text(privateCode), findsOneWidget);
      expect(backend.calls, ['register']);
      expect(
          t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
      await press(t, 'J’ai conservé mon code en lieu sûr.');
      await press(t, 'Continuer');
      expect(find.text(privateCode), findsNothing);
      await press(t, 'BAC');
      expect(
          t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
      await press(t, 'GC2');
      await press(t, 'Enregistrer mon choix');
      expect(study.label, 'BAC GC2');
      expect(backend.calls, ['register', 'get', 'set']);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), {'mission.welcome.v1'});
      await press(t, 'Mon profil');
      await press(t, 'Déconnexion');
      expect(study.exam, isEmpty);
      expect(find.text('Se connecter'), findsOneWidget);
    });
  });

  testWidgets(
      'Compte connu, profil indisponible puis reprise sans nouvelle connexion',
      (t) async {
    await withFlow(t, (backend) async {
      backend.exam = 'BEPC';
      backend.unavailable = true;
      await fill(t, 0, 'é');
      await press(t, 'Se connecter');
      expect(backend.calls, isEmpty);
      await fill(t, 0, alias);
      await fill(t, 1, password);
      await press(t, 'Se connecter');
      expect(find.text('Ton profil est indisponible'), findsOneWidget);
      backend.unavailable = false;
      await press(t, 'Réessayer');
      expect(backend.calls, ['login', 'get', 'get']);
      expect(find.text('Mon profil'), findsOneWidget);
    }, size: const Size(1200, 720));
  });

  testWidgets('Récupération et BEPC sans série sur petit écran', (t) async {
    await withFlow(t, (backend) async {
      await press(t, 'Passer');
      await press(t, 'Mot de passe oublié ?');
      await fill(t, 0, alias);
      await fill(t, 1, 'old-recovery-code');
      await fill(t, 2, password);
      await fill(t, 3, password);
      await press(t, 'Changer mon mot de passe');
      expect(find.text(privateCode), findsOneWidget);
      await press(t, 'J’ai conservé mon code en lieu sûr.');
      await press(t, 'Continuer');
      await press(t, 'BEPC');
      await press(t, 'Enregistrer mon choix');
      expect(study.label, 'BEPC');
      expect(backend.series, '');
      expect(backend.calls, ['recover', 'get', 'set']);
    }, seen: false, size: const Size(320, 565));
  });
}
