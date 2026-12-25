import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/api_config.dart';
import 'package:mission_reader/learning_live.dart';
import 'package:mission_reader/study.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef Doc = Map<String, dynamic>;
Doc row({bool reserved = false}) => {
      'id': reserved ? 'paid' : 'free',
      'version': 3,
      'reserved': reserved,
      'series': ['GC2'],
      'ref': {'status': 'revision'},
      'content': {
        'schema': 1,
        'alt': '',
        'title': reserved ? 'Cours réservé' : 'Calcul de surface',
        'level': 'BAC',
        'subject': 'Construction',
        'skill': 'Calculer une aire',
        'blocks': [
          {
            'id': 's',
            'schema': 1,
            'alt': '',
            'type': 'summary',
            'data': {'text': 'Multiplie les côtés.'},
            'settings': <String, dynamic>{}
          },
          {
            'id': 'a',
            'schema': 1,
            'alt': '',
            'type': 'choice',
            'settings': {'points': 2},
            'data': {
              'text': 'Carré de côté 2',
              'options': ['Trois', 'Quatre'],
              'answer': 1,
              'feedback': 'Deux fois deux.'
            }
          },
          {
            'id': 'b',
            'schema': 1,
            'alt': '',
            'type': 'gap',
            'settings': {'points': 3},
            'data': {
              'text': 'Carré de côté 3',
              'answer': '9',
              'feedback': 'Trois fois trois.'
            }
          },
        ]
      }
    };
const source = 'https://dpfc-ci.net/test.pdf';
final paper = {
  'kind': 'annale',
  'exam': 'BAC',
  'series': 'GC2',
  'subject': 'Construction',
  'title': 'Plan et façades',
  'year': '2025',
  'session': 'Juin',
  'page': 1,
  'evidence': 'En-tête du sujet',
  'url': source,
  'format': 'pdf',
  'corrections': [
    {
      'kind': 'corrigé',
      'page': 2,
      'end': 3,
      'url': source,
      'format': 'pdf',
      'evidence': 'Grille de correction',
      'note': 'Correction et barème'
    }
  ]
};
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late http.Client previous;
  final posts = <Doc>[];
  final routes = <int>[];
  http.Response json(Object body) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
  setUp(() {
    previous = account.client;
    posts.clear();
    routes.clear();
    SharedPreferences.setMockInitialValues({});
    account.client = MockClient((request) async {
      if (request.url.path.endsWith('accounts'))
        return json({'id': 'learner', 'alias': 'Test', 'token': 'offline'});
      posts.add(jsonDecode(request.body));
      return json({'exam': 'BAC', 'series': 'GC2', 'results': []});
    });
  });
  tearDown(() {
    account.client = previous;
  });
  Future<void> show(WidgetTester t, int id, {List<Doc>? rows}) async {
    if (account.id == null) {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(365, 1030);
      addTearDown(t.view.reset);
      await account.login('Test', 'offline');
      study.exam = 'BAC';
      study.series = 'GC2';
    }
    await t.pumpWidget(MaterialApp(
        home: liveLearning(id, routes.add, rows ?? [row()],
            paperFeed: () async => [
                  paper,
                  {...paper, 'title': 'Autre série', 'series': 'D'}
                ])));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    if (account.id != null) await account.logout();
    study.clear();
  }

  Future<void> tap(WidgetTester t, String text) async {
    final f = find.text(text).first;
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  testWidgets('28 routes sur un cours technique sans URL DPFC', (t) async {
    try {
      expect(learningRoutes.length, 28);
      for (final id in learningRoutes) {
        await show(t, id);
        expect(find.textContaining('Chargement impossible'), findsNothing,
            reason: 'E$id');
        if ([47, 48, 49].contains(id)) {
          expect(find.text('Plan et façades'), findsOneWidget, reason: 'E$id');
          expect(find.text('Autre série'), findsNothing);
        }
      }
    } finally {
      await close(t);
    }
  });
  testWidgets('Copie libre disponible sans catalogue et suppression locale',
      (t) async {
    try {
      await show(t, 20, rows: [row(), row(reserved: true)]);
      expect(find.text('Cours réservé'), findsNothing);
      await tap(t, 'Calcul de surface');
      await show(t, 19);
      await show(t, 20, rows: []);
      expect(find.text('Calcul de surface'), findsOneWidget);
      await tap(t, 'Calcul de surface');
      expect(find.textContaining('Étape 1'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Retirer la copie'));
      await t.pumpAndSettle();
      expect(find.text('Calcul de surface'), findsNothing);
      await show(t, 19);
      expect(find.text('Calcul de surface'), findsOneWidget);
    } finally {
      await close(t);
    }
  });
  testWidgets('Quiz, points, erreur et correction du carnet', (t) async {
    try {
      await show(t, 29);
      await tap(t, 'Calcul de surface');
      await tap(t, 'Voir un indice');
      expect(find.text('Multiplie les côtés.'), findsOneWidget);
      await tap(t, 'Trois');
      await tap(t, 'Question suivante');
      await t.enterText(find.byType(TextField), '9');
      await tap(t, 'Vérifier');
      await tap(t, 'Voir mon résultat');
      expect(posts.single['score'], 3);
      expect(posts.single['total'], 5);
      await show(t, 30);
      expect(find.textContaining('3 / 5 pts'), findsOneWidget);
      await show(t, 38);
      expect(find.text('Carré de côté 3'), findsNothing);
      await tap(t, 'Carré de côté 2');
      await tap(t, 'Quatre');
      await tap(t, 'Voir mon résultat');
      await tap(t, 'Terminer');
      expect(find.textContaining('Aucune erreur'), findsOneWidget);
    } finally {
      await close(t);
    }
  });
  testWidgets('Un double appui ne publie le score qu’une fois', (t) async {
    try {
      await show(t, 29);
      await tap(t, 'Calcul de surface');
      await tap(t, 'Quatre');
      await tap(t, 'Question suivante');
      await t.enterText(find.byType(TextField), '9,0');
      await tap(t, 'Vérifier');
      final end = find.text('Voir mon résultat');
      await t.ensureVisible(end);
      await t.pumpAndSettle();
      await t.tap(end);
      await t.tap(end);
      await t.pumpAndSettle();
      expect(posts.map((p) => p['score']), [5]);
      expect(find.textContaining('non enregistré'), findsNothing);
      await show(t, 30);
      expect(find.textContaining('5 / 5 pts'), findsOneWidget);
    } finally {
      await close(t);
    }
  });
  testWidgets('Quitter un quiz commencé demande confirmation', (t) async {
    try {
      await show(t, 29);
      await tap(t, 'Calcul de surface');
      expect(await t.binding.handlePopRoute(), isTrue);
      await t.pumpAndSettle();
      expect(find.text('Quitter cette série ?'), findsOneWidget);
      await tap(t, 'Continuer la série');
      expect(find.text('Quatre'), findsOneWidget);
    } finally {
      await close(t);
    }
  });
  testWidgets('Diagnostic local et annotations cloisonnées par session',
      (t) async {
    try {
      await show(t, 10);
      await tap(t, 'Démarrer · 1 question');
      await tap(t, 'Quatre');
      await tap(t, 'Voir mon résultat');
      expect(posts, isEmpty);
      await show(t, 28);
      await tap(t, 'Calcul de surface');
      await t.enterText(find.byType(TextField), 'Mon rappel');
      await tap(t, 'Enregistrer');
      final store = await SharedPreferences.getInstance();
      expect(store.getString('learner/$endpoint/free/3/note'), 'Mon rappel');
      await account.logout();
      await t.pumpAndSettle();
      expect(find.text('Mon rappel'), findsNothing);
    } finally {
      await close(t);
    }
  });
  testWidgets('Autoévaluation sur annale filtrée et résultat local', (t) async {
    try {
      await show(t, 49);
      await tap(t, 'Plan et façades');
      await tap(t, 'Démarrer le chronomètre');
      await tap(t, 'Terminer et corriger');
      await t.enterText(find.byType(TextField), '15,5');
      await tap(t, 'Enregistrer mon autoévaluation');
      expect(routes.last, 50);
      await show(t, 50);
      expect(find.textContaining('15.5 / 20'), findsOneWidget);
      expect(posts, isEmpty);
    } finally {
      await close(t);
    }
  });
}
