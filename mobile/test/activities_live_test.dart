import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/activities_live.dart';
import 'package:mission_reader/study.dart';
import 'package:mission_reader/tools.dart' show clearWorkspace;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final rows = <Map<String, dynamic>>[
    for (final level in ['BAC', 'BEPC'])
      {
        'content': {
          'level': level,
          'title': 'Grammaire $level',
          'subject': 'Anglais',
          'skill': 'Reconnaître le futur',
          'source': 'Atelier $level',
          'blocks': [
            {
              'id': 'rappel',
              'type': 'summary',
              'data': {'text': 'Le futur avec will.'}
            },
            {
              'id': 'exemple',
              'type': 'example',
              'data': {'text': 'She will play.'}
            },
            {
              'id': 'choix',
              'type': 'choice',
              'data': {
                'text': 'Choisis le futur.',
                'options': ['will', 'was'],
                'answer': 0,
                'feedback': 'Will exprime le futur.'
              }
            }
          ]
        }
      }
  ];
  late http.Client client;
  late List<Map<String, dynamic>> sent;
  setUp(() {
    client = account.client;
    clearWorkspace(null);
    study.exam = 'BEPC';
    study.series = '';
    study.results = [
      for (final note in [4, 4, 5])
        {
          'kind': 'Jeux',
          'subject': 'Anglais',
          'score': note,
          'total': 5,
          'date': '2026-07-14',
          'exam': 'BEPC',
          'series': ''
        },
      {
        'kind': 'Jeux',
        'subject': 'Allemand',
        'score': 0,
        'total': 2,
        'date': '2026-07-13',
        'exam': 'BAC',
        'series': 'D'
      },
    ];
    sent = [];
    account.client = MockClient((request) async {
      if (request.url.path == '/api/accounts')
        return http.Response(
            jsonEncode({'id': 'student1', 'alias': 'demo', 'token': 'abc'}),
            200);
      if (request.url.path == '/api/study') {
        final data =
            jsonDecode(utf8.decode(request.bodyBytes)) as Map<String, dynamic>;
        sent.add(data);
        return http.Response.bytes(
            utf8.encode(jsonEncode({
              'exam': 'BEPC',
              'series': '',
              'results': [
                {
                  ...data,
                  'exam': 'BEPC',
                  'series': '',
                  'date': '2026-07-16T00:00:00Z'
                }
              ]
            })),
            200);
      }
      expect(request.url.path, '/api/support');
      expect(request.headers['Authorization'], 'Bearer abc');
      sent.add(jsonDecode(utf8.decode(request.bodyBytes)));
      return http.Response('{"ticket":{"id":"ticket1"}}', 201);
    });
  });
  tearDown(() {
    study.clear();
    account.client = client;
    clearWorkspace(null);
  });
  Future<void> open(WidgetTester t, int id, {double width = 390}) async {
    t.view.physicalSize = Size(width, 1700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        home: StatefulBuilder(
            builder: (_, set) =>
                liveActivity(id, (next) => set(() => id = next), rows))));
    await t.pumpAndSettle();
  }

  Future<void> press(WidgetTester t, String label) async {
    final found = find.text(label).first;
    await t.ensureVisible(found);
    await t.tap(found);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  // Les options sont mélangées à chaque épreuve : lire leur numéro à l’écran.
  String rank(WidgetTester t, String option) => t
      .widget<Text>(find.textContaining('Écris le numéro'))
      .data!
      .split('\n')
      .singleWhere((line) => line.endsWith('. $option'))
      .split('.')
      .first;

  testWidgets(
      '30 écrans actifs sur mobile étroit, sans appel externe automatique',
      (t) async {
    expect(activityRoutes.length, 30);
    for (final id in activityRoutes) {
      await open(t, id, width: 320);
      expect(t.takeException(), isNull, reason: 'E$id');
      await t.pumpWidget(const SizedBox.shrink());
    }
    expect(sent, isEmpty);
  });
  testWidgets('Catalogue vide • aucune reprise de la bibliothèque pilote',
      (t) async {
    await t.pumpWidget(MaterialApp(home: liveActivity(52, (_) {}, [])));
    await t.pumpAndSettle();
    expect(find.textContaining('Aucun cours disponible'), findsOneWidget);
    await t.pumpWidget(MaterialApp(home: liveActivity(61, (_) {}, [])));
    await t.pumpAndSettle();
    expect(find.textContaining('Aucune question disponible'), findsOneWidget);
    expect(find.textContaining('Calcul numérique'), findsNothing);
  });
  testWidgets('Guide • extraits et exercices de la seule leçon autorisée',
      (t) async {
    await open(t, 52);
    await t.enterText(find.byType(TextField).first, 'Explique le futur');
    await press(t, 'Demander une piste');
    expect(find.textContaining('Le futur avec will.'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Un exemple ?');
    await press(t, 'Demander une piste');
    expect(find.textContaining('She will play.'), findsOneWidget);
    await press(t, 'Consulter les extraits et sources');
    expect(find.text('Atelier BAC'), findsNothing);
    expect(find.text('Atelier BEPC'), findsOneWidget);
    await press(t, 'Pratiquer · Grammaire BEPC');
    expect(find.text('Commencer'), findsOneWidget);
    expect(sent, isEmpty);
  });
  testWidgets(
      'Épreuve privée • remise et demande explicite au support sans réponse de l’élève',
      (t) async {
    await account.login('demo', 'synthetique');
    try {
      await open(t, 61);
      expect(find.textContaining('Calcul numérique'), findsNothing);
      await press(t, 'Choisir Anglais · 1 question');
      await press(t, 'J’accepte les conditions de l’entraînement local.');
      await press(t, 'Confirmer mon inscription');
      await press(t, 'Consignes');
      await press(t, 'J’ai lu le règlement.');
      await press(t, 'Démarrer le chronomètre');
      await t.enterText(find.byType(TextField).first, rank(t, 'will'));
      await press(t, 'Remise de copie');
      await press(t, 'Je confirme la remise définitive.');
      await press(t, 'Remettre ma copie');
      expect(find.text('20 / 20'), findsOneWidget);
      await press(t, 'Correction de session');
      expect(find.textContaining('Will exprime le futur.'), findsOneWidget);
      await press(t, 'Signaler');
      await t.enterText(find.byType(TextField).first, 'Préciser le contexte');
      await t.pumpAndSettle();
      expect(sent, isEmpty);
      await press(t, 'Envoyer à l’assistance');
      expect(sent.single['message'], 'Choisis le futur.\nPréciser le contexte');
      expect(find.textContaining('ticket1'), findsOneWidget);
    } finally {
      await t.pumpWidget(const SizedBox.shrink());
      await account.logout();
    }
  });
  testWidgets('Examen • score privé sur demande et entraînement des erreurs',
      (t) async {
    await account.login('demo', 'synthetique');
    try {
      await open(t, 61);
      await press(t, 'Choisir Anglais · 1 question');
      await press(t, 'J’accepte les conditions de l’entraînement local.');
      await press(t, 'Confirmer mon inscription');
      await press(t, 'Consignes');
      await press(t, 'J’ai lu le règlement.');
      await press(t, 'Démarrer le chronomètre');
      final wrong = rank(t, 'was');
      await press(t, wrong);
      expect(t.widget<TextField>(find.byType(TextField).first).controller!.text,
          wrong);
      await press(t, 'Remise de copie');
      await press(t, 'Je confirme la remise définitive.');
      await press(t, 'Remettre ma copie');
      expect(find.text('0 / 20'), findsOneWidget);
      expect(sent, isEmpty);
      await press(t, 'Enregistrer ma note');
      expect(sent.single, {
        'action': 'result',
        'kind': 'Examens blancs',
        'subject': 'Anglais',
        'score': 0,
        'total': 1
      });
      expect(find.text('Enregistrer ma note'), findsNothing);
      await press(t, 'Retravailler mes erreurs');
      await press(t, 'Commencer');
      expect(find.text('Choisis le futur.'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await press(t, 'Quitter sans terminer');
      await press(t, 'Voir mes copies');
      expect(find.text('Mes notes enregistrées · BEPC'), findsOneWidget);
      expect(sent, hasLength(1));
    } finally {
      await t.pumpWidget(const SizedBox.shrink());
      await account.logout();
    }
  });
  testWidgets('Jeux • seuils de récompense sur le seul parcours actif',
      (t) async {
    await open(t, 77);
    expect(find.text('Obtenu'), findsOneWidget);
    expect(find.text('3 / 5'), findsOneWidget);
    await press(t, 'Défis');
    expect(find.text('3 défi(s) réussi(s) sur 3'), findsOneWidget);
    expect(find.textContaining('Allemand'), findsNothing);
    await press(t, 'Anglais');
    expect(find.text('Décoller'), findsOneWidget);
  });
}
