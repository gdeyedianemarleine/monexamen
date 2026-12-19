import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/api_config.dart';
import 'package:mission_reader/learning_live_media.dart';
import 'package:mission_reader/learning_live_media_local.dart';
import 'package:mission_reader/lab3d.dart';
import 'package:mission_reader/practice.dart';
import 'package:mission_reader/study.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  int calls = 0;
  setUp(() {
    calls = 0;
    SharedPreferences.setMockInitialValues({});
    final previous = account.client;
    account.client = MockClient((request) async {
      calls++;
      throw StateError('Réseau non autorisé');
    });
    addTearDown(() {
      account.client = previous;
      study.clear();
      expect(calls, 0);
    });
  });
  Future<void> tap(WidgetTester t, String text) async {
    final f = find.text(text).first;
    await t.ensureVisible(f);
    await t.tap(f);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  testWidgets('Capsules locales sur mobile, pause et étapes calculées',
      (t) async {
    t.view.physicalSize = const Size(320, 920);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: OfflineAnimations()));
    await t.tap(find.text('Lire'));
    await t.pump();
    await t.pump(const Duration(seconds: 7));
    await t.tap(find.text('Pause'));
    await t.pumpAndSettle();
    expect(find.textContaining('y = 5,00 m'), findsOneWidget);
    await tap(t, 'Tangente');
    for (int i = 0; i < 3; i++) {
      await t.tap(find.byTooltip('Étape suivante'));
      await t.pumpAndSettle();
    }
    expect(find.textContaining('pente = 1'), findsOneWidget);
    await tap(t, 'Prix');
    await t.tap(find.text('Lire'));
    await t.pump();
    await t.pump(const Duration(seconds: 25));
    await t.pumpAndSettle();
    expect(find.text('6 × 250 = 1500 F CFA'), findsOneWidget);
    await tap(t, 'Laboratoire 3D');
    expect(find.byType(Lab3D), findsOneWidget);
  });
  testWidgets('Mouvement réduit, commandes pas à pas et trois scènes',
      (t) async {
    await t.pumpWidget(const MaterialApp(
        home: MediaQuery(
            data: MediaQueryData(disableAnimations: true), child: Lab3D())));
    for (final name in ['Tir', 'Pendule', 'Orbite']) {
      await tap(t, name);
      final before = t.widget<Slider>(find.byType(Slider).first).value;
      await tap(t, 'Pas à pas');
      expect(t.widget<Slider>(find.byType(Slider).first).value,
          greaterThan(before));
    }
  });
  if (!offline) return;
  testWidgets('Mode autonome sans bouton IA distant ni lecture externe',
      (t) async {
    expect(live, isFalse);
    t.view.physicalSize = const Size(400, 1360);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: Lab3D()));
    await tap(t, 'Créer un scénario');
    expect(find.textContaining('IA en ligne'), findsNothing);
    await tap(t, 'Générer hors ligne');
    expect(find.text('Scénario local'), findsOneWidget);
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListView(children: [
      mediaPlayer(
          Uri.parse('https://monexamen.vercel.app/media/tir.mp4'), true),
      mediaPlayer(Uri.parse('https://test.invalid/a.mp4'), true)
    ]))));
    await t.pumpAndSettle();
    expect(find.text('Le vol d’une balle'), findsOneWidget);
    expect(find.textContaining('ne fait pas partie'), findsOneWidget);
    expect(find.text('Ouvrir le film'), findsNothing);
  });
  testWidgets('Orion et les duos conservent les notes après rechargement local',
      (t) async {
    t.view.physicalSize = const Size(400, 1650);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await study.select('BEPC', '');
    await t.pumpWidget(const MaterialApp(
        home: Practice(kind: 'Jeux', subject: 'Mathématiques', rows: [
      {
        'title': 'Calcul',
        'subject': 'Mathématiques',
        'blocks': [
          {
            'type': 'card',
            'data': {'text': 'Carré de 2', 'answer': '4'}
          },
          {
            'type': 'card',
            'data': {'text': 'Carré de 3', 'answer': '9'}
          },
          {
            'type': 'choice',
            'data': {
              'text': '3 + 4',
              'answer': 0,
              'options': ['Sept', 'Huit'],
              'feedback': 'On additionne.'
            }
          }
        ]
      }
    ])));
    await tap(t, 'Associer 2 paires');
    for (final s in ['Carré de 3', '4', '9', 'Carré de 2', '4']) {
      await tap(t, s);
    }
    expect(find.text('Bilan enregistré sur cet appareil.'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    for (final s in ['Décoller', 'Sept', 'Envoyer', 'Voir mon bilan']) {
      await tap(t, s);
    }
    expect(find.text('Bilan enregistré sur cet appareil.'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
    study.clear();
    await study.load();
    expect(study.results.map((e) => e['kind']), ['Jeux', 'Jeux']);
    expect(study.results.map((e) => e['total']), [1, 2]);
    expect(study.results.map((e) => e['score']), [1, 1]);
  });
}
