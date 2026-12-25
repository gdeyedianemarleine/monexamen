import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/lab.dart';

void main() {
  test('Foyer, vergence et diamètre de la tache', () {
    expect(LabFrame('lens', 20, 20, .5).diameter, 0);
    expect(LabFrame('lens', 20, 30, .5).diameter, 5);
    expect(LabFrame('lens', 20, 20, .5).power, 5);
  });
  test('Population de chenilles dans le modèle fictif', () {
    final few = LabFrame('foodweb', 0, 1, 1),
        many = LabFrame('foodweb', 3, 1, 1);
    expect(few.counts.first, 50);
    expect(few.day, 30);
    expect(few.counts.last, greaterThan(many.counts.last));
    for (final p in [few, many]) {
      expect(p.counts, everyElement(inInclusiveRange(0, 200)));
    }
  });
  test('Courant, pente et conservation de l’énergie', () {
    expect(LabFrame('ohm', 6, 20, 0).current, closeTo(0.3, 1e-10));
    expect(LabFrame('ohm', 0, 20, 0).current, 0);
    expect(LabFrame('derivative', 4, 4, 1).slope, 8);
    for (final angle in [15.0, 30.0, 45.0, 60.0, 75.0]) {
      final reflected = LabFrame('projectile', 24, 90 - angle, 0);
      for (final phase in [0.0, 0.25, 0.5, 0.75, 1.0]) {
        final p = LabFrame('projectile', 24, angle, phase);
        expect(p.range, closeTo(reflected.range, 1e-10));
        expect(p.kinetic + p.potential, closeTo(288, 1e-10));
        if (phase == 0.5) expect(p.y, closeTo(p.height, 1e-10));
        if (phase == 1) expect(p.y, 0);
      }
    }
  });
  for (final model in ['ohm', 'derivative', 'projectile', 'lens', 'foodweb']) {
    testWidgets('Commandes du laboratoire $model', (tester) async {
      await tester.binding.setSurfaceSize(const Size(330, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: ListView(
        children: [ScienceLab(model: model)],
      ))));
      await tester.tap(find.text('Animer'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Pause'));
      await tester.pumpAndSettle();
      expect(find.text('Animer'), findsOneWidget);
      await tester.tap(find.byType(Slider).last);
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(find.byType(Slider).last).value,
          closeTo(.5, .02));
      await tester.tap(find.text('Réinitialiser'));
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(find.byType(Slider).last).value, 0);
      await tester.tap(find.text('Teste ta compréhension'));
      await tester.pumpAndSettle();
      final choice = {
        'ohm': '0,30 A',
        'derivative': '8',
        'projectile': '45°',
        'lens': '+5 δ',
        'foodweb': 'La chenille'
      }[model]!;
      await tester.ensureVisible(find.text(choice));
      await tester.pumpAndSettle();
      await tester.tap(find.text(choice));
      await tester.pumpAndSettle();
      expect(find.textContaining('Exact !'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  test('Les valeurs négatives portent un vrai signe moins', () {
    final fall = LabFrame('projectile', 20, 30, 1);
    expect(fall.values.join(' '), contains('vᵧ = −10,00 m/s'));
    expect(LabFrame('derivative', 4, 4, 0).cursor, '−2,00');
    expect(LabFrame('derivative', 4, 4, .5).cursor, '0,00');
  });
  testWidgets('Dix pas suffisent pour finir, puis la lecture recommence',
      (t) async {
    await t.binding.setSurfaceSize(const Size(375, 1200));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(const MaterialApp(
        home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(
                body: SingleChildScrollView(
                    child: ScienceLab(model: 'foodweb'))))));
    double value() => t.widget<Slider>(find.byType(Slider).last).value;
    for (int i = 1; i <= 10; i++) {
      await t.tap(find.text('Pas à pas'));
      await t.pump();
      expect(value(), closeTo(i / 10, 1e-9));
    }
    expect(value(), 1);
    await t.tap(find.text('Pas à pas'));
    await t.pump();
    expect(value(), 0);
  });
  testWidgets('Un laboratoire masqué ou en mouvement réduit s’arrête',
      (t) async {
    await t.binding.setSurfaceSize(const Size(375, 1200));
    addTearDown(() => t.binding.setSurfaceSize(null));
    Widget page(int index, bool still) => MaterialApp(
        home: MediaQuery(
            data: MediaQueryData(disableAnimations: still),
            child: Scaffold(
                body: IndexedStack(index: index, children: const [
              SingleChildScrollView(child: ScienceLab(model: 'ohm')),
              Text('Autre onglet')
            ]))));
    double value() =>
        t.widget<Slider>(find.byType(Slider, skipOffstage: false).last).value;
    for (final (index, still) in [(1, false), (0, true)]) {
      await t.pumpWidget(page(0, false));
      await t.pump();
      await t.tap(find.text('Animer'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 700));
      expect(value(), greaterThan(0));
      await t.pumpWidget(page(index, still));
      await t.pump();
      final held = value();
      await t.pump(const Duration(seconds: 1));
      expect(value(), held);
    }
  });
}
