import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/community.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('E114 · la réponse courte suit la correction des élèves',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(640, 3600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: communityScreen(114, (_) {})));
    await t.pumpAndSettle();
    Future<void> press(String label) async {
      final button = find.text(label).last;
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pumpAndSettle();
    }

    await press('QCM simple');
    await press('Réponse courte');
    await press('Tester comme élève');
    final answer = find.widgetWithText(TextField, 'Votre réponse');
    await t.enterText(answer, '801');
    await press('Vérifier');
    expect(find.text('Réessayez.'), findsWidgets);
    await t.enterText(answer, ' 800,0 ');
    await press('Vérifier');
    expect(find.text('Exact !'), findsWidgets);
  });
}
