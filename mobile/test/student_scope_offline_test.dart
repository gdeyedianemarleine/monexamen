import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/api_config.dart';
import 'package:mission_reader/offline_catalog.dart';
import 'package:mission_reader/student.dart';
import 'package:mission_reader/study.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'Changer de parcours masque les favoris, l’historique et les scores de l’autre niveau',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(450, 1900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    study.clear();
    await restartStudentSession();
    await t.runAsync(offlineRows);
    await study.select('BEPC', '');
    await enableOfflineProgress();
    Future<void> open(int id) async {
      await t.pumpWidget(MaterialApp(home: studentScreen(id, (_) {})));
      await t.pumpAndSettle();
    }

    await open(23);
    final favorite = find.text('Ajouter aux favoris');
    await t.ensureVisible(favorite);
    await t.tap(favorite);
    await t.pumpAndSettle();
    final math = (await offlineDocuments())
        .firstWhere((doc) => doc['subject'] == 'Mathématiques');
    final title = math['title'] as String;
    expect(await recordLiveResult(null, math, 1, 2), isTrue);
    for (final page in [18, 19, 16]) {
      await open(page);
      expect(find.textContaining(title), findsWidgets);
    }
    await t.pumpWidget(const SizedBox.shrink());
    await restartStudentSession();
    await study.select('BAC', 'C');
    for (final page in [18, 19, 16]) {
      await open(page);
      expect(find.textContaining(title), findsNothing);
    }
    await study.select('BEPC', '');
    for (final page in [18, 19, 16]) {
      await open(page);
      expect(find.textContaining(title), findsWidgets);
    }
  }, skip: !offline);

  testWidgets('Ne plus mémoriser efface les pages lues de l’appareil',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(450, 1900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    study.clear();
    await restartStudentSession();
    await study.select('BEPC', '');
    await enableOfflineProgress();
    final store = await SharedPreferences.getInstance();
    await store.setString('$endpoint/livres', '{}');
    await t.pumpWidget(MaterialApp(home: studentScreen(13, (_) {})));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Mémoriser aussi mes notes'));
    await t.pumpAndSettle();
    expect(store.containsKey('$endpoint/livres'), isFalse);
  }, skip: !offline);
}
