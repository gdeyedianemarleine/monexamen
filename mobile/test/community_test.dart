import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/community.dart';

void main() {
  SharedPreferences.setMockInitialValues({});
  Future<void> open(WidgetTester tester, int id) async {
    tester.view.physicalSize = const Size(640, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: communityScreen(id, (_) {})));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).first);
    await tester.pumpAndSettle();
  }

  testWidgets('E101 · Un changement de profil remplace les métriques',
      (tester) async {
    await open(tester, 101);
    expect(find.textContaining('130 min'), findsOneWidget);
    await tap(tester, 'Profil B');
    expect(find.textContaining('90 min'), findsOneWidget);
    expect(find.textContaining('130 min'), findsNothing);
  });

  testWidgets('E118 · Une note excessive ne ferme pas la copie',
      (tester) async {
    await open(tester, 118);
    await tester.enterText(find.byKey(const ValueKey('note')), '3');
    await tap(tester, 'Transmettre');
    expect(find.textContaining('comprise entre 0 et 2'), findsWidgets);
    expect(find.text('Copie 017'), findsOneWidget);
  });

  testWidgets('E128 · L’import CSV est idempotent', (tester) async {
    await open(tester, 128);
    await tap(tester, 'Simuler');
    await tap(tester, 'Confirmer');
    expect(find.textContaining('2 nouvelle'), findsWidgets);
    await tap(tester, 'Confirmer');
    expect(find.textContaining('0 nouvelle'), findsWidgets);
  });

  testWidgets('E137 · La somme des demandes est plafonnée', (tester) async {
    await open(tester, 137);
    await tester.enterText(find.byKey(const ValueKey('refund')), '900');
    await tap(tester, 'Soumettre à approbation');
    await tap(tester, 'Soumettre à approbation');
    expect(find.textContaining('supérieur au solde'), findsWidgets);
    expect(find.textContaining('600 FCFA'), findsOneWidget);
  });

  testWidgets('E149 · Échec de restauration isolée', (tester) async {
    await open(tester, 149);
    await tap(tester, 'Simuler une corruption');
    await tap(tester, 'Tester la restauration');
    expect(find.textContaining('Données source intactes'), findsWidgets);
  });

  testWidgets('E112 et E113 · Deux brouillons conservent des blocs distincts',
      (tester) async {
    await open(tester, 112);
    await tap(tester, 'Dupliquer');
    await tester.tap(find.text('Éditer').last);
    await tester.pumpAndSettle();
    await open(tester, 113);
    await tester.enterText(
        find.byKey(
            const ValueKey('body/La proportionnalité · copie 1/Situation')),
        'Situation modifiée');
    await open(tester, 112);
    await tap(tester, 'Éditer');
    await open(tester, 113);
    expect(find.text('Situation modifiée'), findsNothing);
    expect(find.text('Trois mangues coûtent 600 F CFA.'), findsOneWidget);
  });

  testWidgets('E149 · sauvegarde locale réelle et restauration isolée',
      (tester) async {
    await open(tester, 149);
    final toggle = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
    if (toggle.value) await tap(tester, 'Simuler une corruption');
    await tap(tester, 'Créer une sauvegarde locale');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('mission.community.v1.backup'), isTrue);
    await tap(tester, 'Tester la restauration');
    expect(find.textContaining('Restauration isolée vérifiée.'), findsWidgets);
  });
}
