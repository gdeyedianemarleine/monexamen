import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/campus.dart';
import 'package:mission_reader/campus_index.dart';
import 'package:mission_reader/catalog.dart';
import 'package:mission_reader/operations_live.dart';

void main() {
  test('Les 150 identifiants possèdent une destination connectée', () {
    expect(titles.length, 150);
    expect([
      for (var n = 1; n <= 150; n++)
        if (!connectedRoute(n)) n
    ], isEmpty);
    expect(connectedRoute(0), isFalse);
    expect(connectedRoute(151), isFalse);
  });
  testWidgets('Le répertoire filtre les espaces et ouvre la supervision',
      (tester) async {
    var target = 0;
    await tester
        .pumpWidget(MaterialApp(home: CampusIndex((id) => target = id)));
    await tester.enterText(find.byType(TextField), 'E150');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supervision du service'));
    expect(target, 150);
  });
  testWidgets('Les écrans réservés démarrent verrouillés', (tester) async {
    tester.view.physicalSize = const Size(320, 650);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final id in operationsRoutes) {
      await tester
          .pumpWidget(MaterialApp(home: OperationsLive(id, key: ValueKey(id))));
      await tester.pumpAndSettle();
      expect(find.text('Ouvrir cet espace'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
