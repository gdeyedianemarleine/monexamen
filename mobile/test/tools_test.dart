import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/tools.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> open(WidgetTester t, int id) async {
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
    await open(t, 52);
    await t.enterText(find.byType(TextField).first, 'Peux-tu me guider ?');
    await t.tap(find.textContaining('Demander une piste'));
    await t.pump(const Duration(milliseconds: 350));
    await press(t, 'Arrêter');
    expect(find.textContaining('incomplète'), findsOneWidget);
  });
  testWidgets('Examen local, conservation, remise et score', (t) async {
    await open(t, 63);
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
  });
  testWidgets('Défi chronométré et seuil de récompense', (t) async {
    await open(t, 75);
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
    await open(t, 84);
    await press(t, '÷');
    await t.enterText(find.byType(TextField).first, '6');
    await t.enterText(find.byType(TextField).last, '0');
    await press(t, 'Calculer');
    expect(find.textContaining('Division impossible'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, '20');
    await press(t, 'Calculer');
    expect(find.text('0,3'), findsOneWidget);
  });
  testWidgets('Promotion et reçu fictif sans numéro réel', (t) async {
    await open(t, 97);
    await t.enterText(find.byType(TextField).first, 'MISSION10');
    await press(t, 'Appliquer');
    expect(find.text('450 FCFA'), findsOneWidget);
    await press(t, 'Paiement');
    await press(t, 'Simuler une commande');
    expect(find.text('En attente'), findsOneWidget);
    await press(t, 'Confirmé');
    await press(t, 'Reçu');
    expect(find.textContaining('Aucune valeur comptable'), findsOneWidget);
  });
}
