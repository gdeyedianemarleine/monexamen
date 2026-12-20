import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/api_config.dart';
import 'package:mission_reader/bank.dart';
import 'package:mission_reader/offline_catalog.dart';
import 'package:mission_reader/study.dart';
import 'package:mission_reader/practice.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Banque privée · partiel, jeux et changement de niveau',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    study.clear();
    await study.select('BEPC', '');
    await t.runAsync(() async {
      await bankSources();
      await offlineRows();
    });
    final rows = await bankSources();
    expect(rows.where((r) => r['kind'] == 'Annale' && bankVisible(r)).length,
        greaterThanOrEqualTo(64));
    expect(rows.where(bankVisible).every((r) => r['level'] == 'BEPC'), isTrue);
    const title = 'Partiel du 14 décembre 2026 · Sujet';
    final partiel = rows.singleWhere((r) => r['title'] == title);
    t.view.physicalSize = const Size(370, 950);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: BankPage()));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'partiel 14 sujet');
    await t.pumpAndSettle();
    await t.tap(find.text(title));
    await t.pump();
    await t.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await t.pumpAndSettle();
    expect(find.textContaining('Sommaire ·'), findsOneWidget);
    await t.tap(find.text('Jeux'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(Practice), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Masquer pour mémoriser'));
    await t.tap(find.text('Masquer pour mémoriser'));
    await t.pumpAndSettle();
    expect(find.text('Revoir le passage'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).first, 'Un essai');
    await t.tap(find.byTooltip('Relire ma copie'));
    await t.pumpAndSettle();
    expect(find.text('Ma copie'), findsOneWidget);
    await t.tap(find.text('Section 1'));
    await t.pumpAndSettle();
    expect(find.text('Modifier ma réponse'), findsOneWidget);
    Navigator.of(t.element(find.text('Ma copie'))).pop();
    await t.pumpAndSettle();
    await study.select('BAC', 'D');
    await t.pumpAndSettle();
    expect(find.text('Parcours modifié.'), findsOneWidget);
    expect(rows.where(bankVisible), isNotEmpty);
    expect(
        rows
            .where(bankVisible)
            .every((r) => r['level'] == 'BAC' && r['series'].contains('D')),
        isTrue);
    await expectLater(bankText(partiel), throwsFormatException);
  }, skip: !offline || !File('assets/bank/index.json').existsSync());
}
