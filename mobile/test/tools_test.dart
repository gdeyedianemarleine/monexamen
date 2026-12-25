import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/tools.dart';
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
