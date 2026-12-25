import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/practice.dart';
import 'package:mission_reader/study.dart';

Map<String, dynamic> item(String type, String text, Object answer,
        {List<String>? options, int points = 1}) =>
    {
      'type': type,
      'data': {
        'text': text,
        'answer': answer,
        'feedback': 'Explication de $text',
        if (options != null) 'options': options
      },
      'settings': {'points': points}
    };
final choice = item('choice', 'Deux plus deux', 1,
    options: ['Sept', 'Quatre', 'Neuf'], points: 3);
final binary = item('boolean', 'Six est pair', 0, options: ['Vrai', 'Faux']);
final gap = item('gap', 'Complète la somme', 'douze', points: 2);
Map<String, dynamic> lesson(
        String title, List<Map<String, dynamic>> questions) =>
    {
      'content': {
        'title': title,
        'subject': 'Mathématiques',
        'level': 'BEPC',
        'blocks': [
          {
            'type': 'summary',
            'data': {'text': 'Rappel du cours'}
          },
          ...questions
        ]
      }
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late http.Client previous;
  late List<Map<String, dynamic>> posted;
  late int code;
  setUp(() {
    previous = account.client;
    posted = [];
    code = 200;
    account.client = MockClient((req) async {
      http.Response json(Object data) => http.Response.bytes(
          utf8.encode(jsonEncode(data)),
          req.url.path.endsWith('accounts') ? 200 : code);
      if (req.url.path == '/api/accounts')
        return json({'id': 'profil', 'alias': 'pseudonyme', 'token': 'jeton'});
      expect(req.url.path, '/api/study');
      expect(req.method, 'POST');
      expect(req.headers['Authorization'], 'Bearer jeton');
      posted
          .add(jsonDecode(utf8.decode(req.bodyBytes)) as Map<String, dynamic>);
      return json({'exam': 'BEPC', 'series': '', 'results': posted});
    });
  });
  Future<void> open(
      WidgetTester t, String kind, List<Map<String, dynamic>> blocks,
      {double width = 410, double scale = 1}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = Size(width, 1400);
    addTearDown(t.view.reset);
    await account.login('pseudonyme', 'synthétique');
    await t.pumpWidget(MaterialApp(
        home: MediaQuery(
            data: MediaQueryData(
                size: Size(width, 1400), textScaler: TextScaler.linear(scale)),
            child: Practice(
                rows: [lesson('Calcul', blocks)],
                kind: kind,
                subject: 'Mathématiques'))));
    await t.pumpAndSettle();
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    await account.logout();
    study.clear();
    account.client = previous;
  }

  Future<void> tap(WidgetTester t, String text) async {
    final f = find.text(text).first;
    await t.ensureVisible(f);
    await t.tap(f);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  testWidgets('Exercices • correction immédiate et reprise ciblée', (t) async {
    try {
      await open(t, 'Exercices', [choice, choice]);
      await tap(t, 'Commencer');
      await tap(t, 'Voir un rappel');
      expect(find.text('Rappel du cours'), findsOneWidget);
      await tap(t, 'Sept');
      await tap(t, 'Vérifier');
      expect(find.text('Réponse · Quatre'), findsOneWidget);
      await tap(t, 'Voir mon bilan');
      expect(posted.single, {
        'action': 'result',
        'kind': 'Exercices',
        'subject': 'Mathématiques',
        'score': 0,
        'total': 3
      });
      await tap(t, 'Revoir mes erreurs (1)');
      await tap(t, 'Quatre');
      await tap(t, 'Vérifier');
      await tap(t, 'Voir mon bilan');
      expect(posted.last['score'], 3);
      expect(posted, hasLength(2));
    } finally {
      await close(t);
    }
  });
  testWidgets('Devoirs • modification, relecture et barème pondéré', (t) async {
    try {
      await open(t, 'Devoirs', [binary, gap, choice]);
      await tap(t, 'Commencer');
      await tap(t, 'Faux');
      await tap(t, 'Question suivante');
      await t.enterText(find.byType(TextField), '  DOUZE ');
      await t.pump();
      await tap(t, 'Précédente');
      await tap(t, 'Vrai');
      await tap(t, 'Question suivante');
      expect(t.widget<TextField>(find.byType(TextField)).controller!.text,
          'DOUZE');
      await tap(t, 'Question suivante');
      await tap(t, 'Relire ma copie');
      expect(find.text('Sans réponse'), findsOneWidget);
      expect(posted, isEmpty);
      await tap(t, 'Rendre malgré les blancs');
      expect(posted.single['score'], 3);
      expect(posted.single['total'], 6);
      expect(find.text('Corrigé détaillé'), findsOneWidget);
    } finally {
      await close(t);
    }
  });
  testWidgets('Interrogations • temps écoulé même pendant la relecture',
      (t) async {
    try {
      await open(t, 'Interrogations', [binary]);
      await tap(t, '30 s');
      await tap(t, 'Commencer');
      await tap(t, 'Vrai');
      await tap(t, 'Relire ma copie');
      await t.pump(const Duration(seconds: 31));
      await t.pumpAndSettle();
      expect(posted.single['score'], 1);
      expect(find.textContaining('Temps écoulé'), findsOneWidget);
      await t.pump(const Duration(seconds: 10));
      expect(posted, hasLength(1));
    } finally {
      await close(t);
    }
  });
  testWidgets(
      'Duos • cartes non ambiguës, correction et score au premier essai',
      (t) async {
    try {
      final a = item('card', 'Carré de 4', '16');
      final b = item('card', 'Carré de 5', '25');
      await open(t, 'Jeux',
          [a, b, a, item('card', 'Ambigu', 'x'), item('card', 'Ambigu', 'y')],
          width: 320);
      await tap(t, 'Associer 2 paires');
      expect(find.text('Ambigu'), findsNothing);
      await tap(t, 'Carré de 4');
      await tap(t, '25');
      expect(find.textContaining('Essaie encore'), findsOneWidget);
      expect(posted, isEmpty);
      await tap(t, '16');
      await tap(t, 'Carré de 5');
      await tap(t, '25');
      expect(find.text('1 / 2 du premier coup'), findsOneWidget);
      expect(posted.single, {
        'action': 'result',
        'kind': 'Jeux',
        'subject': 'Mathématiques',
        'score': 1,
        'total': 2
      });
      await tap(t, 'Mélanger et rejouer');
      expect(find.text('0 / 2 paires retrouvées'), findsOneWidget);
      expect(posted, hasLength(1));
    } finally {
      await close(t);
    }
  });

  testWidgets('Jeux • étoiles, indice et note scolaire indépendante',
      (t) async {
    try {
      final second =
          item('choice', '2 + 2', 1, options: ['Sept', 'Quatre', 'Neuf']);
      await open(t, 'Jeux', [choice, second], width: 320, scale: 1.2);
      await tap(t, 'Décoller');
      await tap(t, 'Quatre');
      await tap(t, 'Envoyer');
      await tap(t, 'Question suivante');
      await tap(t, 'Indice · 1 ★');
      // Les options sont mélangées : la piste retirée peut être l’une ou l’autre.
      expect(
          find.text('Sept').evaluate().length +
              find.text('Neuf').evaluate().length,
          1);
      await tap(t, 'Quatre');
      await tap(t, 'Envoyer');
      await tap(t, 'Voir mon bilan');
      expect(find.text('Orion atteint !'), findsOneWidget);
      expect(find.text('Meilleure série · 2'), findsOneWidget);
      expect(posted.single['score'], 4);
    } finally {
      await close(t);
    }
  });
  testWidgets(
      'Un catalogue sans question exploitable ne produit pas de résultat',
      (t) async {
    try {
      await open(t, 'Devoirs', [
        item('choice', 'Incomplet', 4, options: ['A', 'B']),
        item('card', 'Carte', 'Verso')
      ]);
      expect(find.text('Aucune question disponible'), findsOneWidget);
      expect(posted, isEmpty);
    } finally {
      await close(t);
    }
  });
  testWidgets('Interruption de session sans publication', (t) async {
    try {
      await open(t, 'Interrogations', [choice]);
      await tap(t, 'Commencer');
      await account.logout();
      await t.pump(const Duration(seconds: 60));
      expect(find.text('Session terminée'), findsOneWidget);
      expect(posted, isEmpty);
    } finally {
      await close(t);
    }
  });
  testWidgets('Un échec de sauvegarde conserve la correction', (t) async {
    try {
      await open(t, 'Exercices', [gap], width: 960);
      code = 503;
      await tap(t, 'Commencer');
      await t.enterText(find.byType(TextField), 'douze');
      await t.pump();
      await tap(t, 'Vérifier');
      await tap(t, 'Voir mon bilan');
      expect(
          find.textContaining('Enregistrement non confirmé'), findsOneWidget);
      expect(find.text('Réponse · douze'), findsOneWidget);
      expect(posted.single['score'], 2);
    } finally {
      await close(t);
    }
  });
}
