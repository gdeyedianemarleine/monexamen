import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/study.dart';
import 'package:mission_reader/tools.dart';
import 'package:mission_reader/account.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(preloadToolLessons);
  Future<void> openTool(WidgetTester t, int id) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(760, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        home: StatefulBuilder(
      builder: (_, set) => toolsScreen(id, (next) => set(() => id = next)),
    )));
    await t.pumpAndSettle();
  }

  Future<void> press(WidgetTester t, String label) async {
    final target = find.text(label).first;
    await t.ensureVisible(target);
    await t.tap(target);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  testWidgets('Dialogue local interrompu, sans perte du texte', (t) async {
    await openTool(t, 52);
    await t.enterText(find.byType(TextField).first, 'Peux-tu me guider ?');
    await t.tap(find.textContaining('Demander une piste'));
    await t.pump(const Duration(milliseconds: 350));
    await press(t, 'Arrêter');
    expect(find.textContaining('incomplète'), findsOneWidget);
  });
  testWidgets('Examen local, conservation, remise et score', (t) async {
    await openTool(t, 63);
    await press(t, 'J’accepte les conditions de l’entraînement local.');
    await press(t, 'Confirmer mon inscription');
    await press(t, 'Consignes');
    await press(t, 'J’ai lu le règlement.');
    await press(t, 'Démarrer le chronomètre');
    await t.enterText(find.byType(TextField).first, '200');
    await press(t, 'Suivante');
    await press(t, 'Précédente');
    expect(find.text('200'), findsOneWidget);
    await press(t, 'Remise de copie');
    expect(find.text('4 sans réponse'), findsOneWidget);
    await press(t, 'Je confirme la remise définitive.');
    await press(t, 'Remettre ma copie');
    expect(find.text('4 / 20'), findsOneWidget);
    await press(t, 'Voir mes résultats');
    expect(find.text('Mes essais classés • 1'), findsOneWidget);
    expect(find.text('4 / 20'), findsOneWidget);
    await press(t, 'Composer une épreuve');
    await press(t, 'Anglais');
    final english = find.textContaining('Choisir Anglais');
    await t.ensureVisible(english);
    await t.tap(english);
    await t.pumpAndSettle();
    expect(find.text('Anglais • BEPC'), findsOneWidget);
  });
  testWidgets('Défi chronométré et seuil de récompense', (t) async {
    await openTool(t, 75);
    await press(t, 'Participer');
    for (final a in ['12', '5', '49']) {
      await t.enterText(find.byType(TextField).first, a);
      await press(t, 'Valider');
    }
    await press(t, 'Récompenses');
    await press(t, 'Confirmer l’ajout à ma vitrine');
    await press(t, 'Réclamer');
    expect(find.textContaining('Titre réclamé'), findsOneWidget);
  });
  testWidgets('Un second appui sur Valider ne fait pas échouer le défi',
      (t) async {
    clearWorkspace(account.id);
    await openTool(t, 75);
    await press(t, 'Participer');
    await t.enterText(find.byType(TextField).first, '12');
    await press(t, 'Valider');
    await press(t, 'Valider');
    expect(find.text('Écris ton résultat avant de valider.'), findsOneWidget);
    expect(find.text('25 ÷ 5'), findsOneWidget);
  });
  testWidgets('Une copie abîmée laisse une épreuve complète et ses notes',
      (t) async {
    clearWorkspace(account.id);
    await openTool(t, 75);
    SharedPreferences.setMockInitialValues({
      'mission.tools.v2.guest.exam': jsonEncode({
        'paper': 'Copie abîmée',
        'plan': null,
        'records': [
          {
            'paper': 'Anglais • BEPC',
            'grade': 12,
            'date': '2026-01-02T10:00:00.000Z',
            'receipt': 'LOCAL-1',
            'questions': <String>[],
            'answers': <String>[],
            'ticket': ''
          }
        ],
        'items': [
          ['Question', 'Réponse', '']
        ],
        'enrolled': true,
        'deadline': null,
        'receipt': '',
        'current': 4,
        'answers': <String>[],
        'flags': <bool>[],
        'ticket': ''
      })
    });
    var id = 61;
    await t.pumpWidget(MaterialApp(
        home: StatefulBuilder(
            builder: (_, set) =>
                toolsScreen(id, (next) => set(() => id = next)))));
    await t.pumpAndSettle();
    expect(find.text('Copie abîmée'), findsNothing);
    expect(find.text('15 minutes · 5 questions'), findsOneWidget);
    expect(find.textContaining('précédente inaccessible'), findsOneWidget);
    await press(t, 'Historique des notes');
    expect(find.text('12 / 20'), findsOneWidget);
  });
  testWidgets('Épreuve tirée des cours : accents et nombres tolérés',
      (t) async {
    t.view.physicalSize = const Size(760, 1800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Map<String, dynamic> gap(String text, String answer) => {
          'type': 'gap',
          'data': {'text': text, 'answer': answer, 'feedback': 'Explication'}
        };
    final docs = [
      {
        'title': 'Statistiques',
        'subject': 'Mathématiques',
        'level': 'BEPC',
        'blocks': [
          gap('Milieu', 'médiane'),
          gap('Mille', '1 000'),
          {
            'type': 'choice',
            'data': {
              'text': '2 + 2',
              'options': ['Sept', 'Quatre', 'Neuf'],
              'answer': 1,
              'feedback': 'On ajoute.'
            }
          }
        ]
      }
    ];
    study.exam = 'BEPC';
    addTearDown(study.clear);
    var id = 61;
    await t.pumpWidget(MaterialApp(
        home: StatefulBuilder(
            builder: (_, set) =>
                courseWorkspace(id, (next) => set(() => id = next), docs))));
    await t.pumpAndSettle();
    await press(t, 'Choisir Mathématiques · 3 questions');
    await press(t, 'J’accepte les conditions de l’entraînement local.');
    await press(t, 'Confirmer mon inscription');
    await press(t, 'Consignes');
    await press(t, 'J’ai lu le règlement.');
    await press(t, 'Démarrer le chronomètre');
    for (int i = 0; i < 3; i++) {
      final field = find.byType(TextField).first;
      if (find.text('Milieu').evaluate().isNotEmpty) {
        await t.enterText(field, 'Mediane');
      } else if (find.text('Mille').evaluate().isNotEmpty) {
        await t.enterText(field, '1000,0');
      } else {
        // L’ordre des options change ; le numéro attendu suit.
        final lines = t
            .widget<Text>(find.textContaining('Écris le numéro'))
            .data!
            .split('\n');
        await t.enterText(field,
            lines.singleWhere((l) => l.endsWith('. Quatre')).substring(0, 1));
      }
      if (i < 2) await press(t, 'Suivante');
    }
    await press(t, 'Remise de copie');
    await press(t, 'Je confirme la remise définitive.');
    await press(t, 'Remettre ma copie');
    expect(find.text('20 / 20'), findsOneWidget);
    await press(t, 'Correction de session');
    expect(find.textContaining('attention aux accents'), findsOneWidget);
  });
  testWidgets('Calculatrice, division impossible puis valide', (t) async {
    await openTool(t, 84);
    await press(t, '÷');
    await t.enterText(find.byType(TextField).first, '6');
    await t.enterText(find.byType(TextField).last, '0');
    await press(t, 'Calculer');
    expect(find.textContaining('Division impossible'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, '20');
    await press(t, 'Calculer');
    expect(find.text('0,3'), findsOneWidget);
    for (final (a, op, b, shown) in [
      ('270', 'cos', '', '0'),
      ('1', '÷', '300000', '3,33333 × 10^-6'),
      ('1000000000000000', '×', '1000000000000000', '1 × 10^30'),
      ('0,1', '+', '0,2', '0,3'),
    ]) {
      await press(t, op);
      await t.enterText(find.byType(TextField).first, a);
      if (b.isNotEmpty) await t.enterText(find.byType(TextField).last, b);
      await press(t, 'Calculer');
      expect(
          find.descendant(
              of: find.byWidgetPredicate((w) => w is Semantics || w is Card),
              matching: find.text(shown)),
          findsWidgets,
          reason: '$a $op $b');
    }
  });
  testWidgets('Promotion et reçu fictif sans numéro réel', (t) async {
    await openTool(t, 97);
    await t.enterText(find.byType(TextField).first, 'MISSION10');
    await press(t, 'Appliquer');
    expect(find.text('450 FCFA'), findsOneWidget);
    await press(t, 'Paiement');
    expect(find.byType(TextField), findsNothing);
    await press(t, 'Simuler une commande');
    expect(find.text('En attente'), findsOneWidget);
    await press(t, 'Confirmé');
    await press(t, 'Reçu');
    expect(find.textContaining('Aucune valeur comptable'), findsOneWidget);
  },
      skip: !const bool.fromEnvironment('MISSION_PASS_DEMO') ||
          const bool.fromEnvironment('MISSION_LIVE'));
  testWidgets('Références réelles et niveaux du catalogue', (t) async {
    await openTool(t, 52);
    await t.enterText(find.byType(TextField).first, 'équations balance');
    await t.tap(find.text('Demander une piste'));
    await t.pump(const Duration(seconds: 20));
    await t.pumpAndSettle();
    expect(find.textContaining('Guide • Équations et balance'), findsOneWidget);
    await t.ensureVisible(find.text('Sources IA').first);
    await t.tap(find.text('Sources IA').first);
    await t.pumpAndSettle();
    expect(find.textContaining('Équations et balance • BEPC'), findsOneWidget);
    expect(find.textContaining('BAC •'), findsNothing);
  });
}
