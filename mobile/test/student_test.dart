import 'package:mission_reader/lab.dart' show ScienceLab;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/student.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(preloadStudentLessons);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  Future<void> open(WidgetTester tester, int initial) async {
    int id = initial;
    tester.view.physicalSize = const Size(500, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: StatefulBuilder(
            builder: (context, change) =>
                studentScreen(id, (next) => change(() => id = next)))));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final button = find.text(label).first;
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('Objectif supérieur à 20 refusé', (tester) async {
    await open(tester, 9);
    await tester.enterText(find.byType(TextFormField).first, '21');
    await tap(tester, 'Valider le programme');
    expect(find.textContaining('cible de 0 à 20'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '15');
    await tap(tester, 'Valider le programme');
    expect(find.text('Diagnostic'), findsOneWidget);
  });
  testWidgets('Filtrage des matières et reprise du cours', (tester) async {
    await open(tester, 21);
    await tester.enterText(find.byType(TextFormField).first, 'mathé');
    await tester.pumpAndSettle();
    await tap(tester, 'Mathématiques');
    await tap(tester, 'Étudier');
    await tap(tester, 'Suite');
    expect(find.textContaining('Bloc 2 /'), findsOneWidget);
    await open(tester, 23);
    expect(find.textContaining('Bloc 2 /'), findsOneWidget);
  });
  testWidgets('QCM à réponses multiples puis correction', (tester) async {
    await open(tester, 31);
    await tap(tester, 'Multiples');
    await tap(tester, '12');
    await tap(tester, '15');
    await tap(tester, 'Vérifier');
    expect(find.text('Bravo !'), findsOneWidget);
    await tap(tester, 'Réessayer');
    await tap(tester, '12');
    await tap(tester, 'Vérifier');
    expect(find.text('À retravailler'), findsOneWidget);
  });
  testWidgets('Composition et calcul de la note locale', (tester) async {
    await open(tester, 49);
    await tester.enterText(find.byType(TextFormField).first, '150');
    await tester.enterText(find.byType(TextFormField).last, '1050');
    await tap(tester, 'Rendre ma copie');
    expect(find.textContaining('20/20'), findsOneWidget);
  });
  testWidgets('Loi d’Ohm · laboratoire, carte, QCM et texte à trous',
      (tester) async {
    await open(tester, 21);
    await tester.enterText(find.byType(TextFormField).first, 'Physique');
    await tester.pumpAndSettle();
    await tap(tester, 'Physique-Chimie');
    await tap(tester, 'Étudier');
    for (int i = 0; i < 6; i++) {
      await tap(tester, 'Suite');
    }
    expect(find.byType(ScienceLab), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Suite'), 300,
        scrollable: find.byType(Scrollable).first);
    await tap(tester, 'Suite');
    await tap(tester, 'Retourner la carte');
    expect(find.textContaining('divisé par deux'), findsOneWidget);
    await tap(tester, 'Quiz de leçon');
    await tap(tester, 'Elle est multipliée par 9');
    await tap(tester, 'Valider');
    await tester.enterText(find.byType(TextFormField).first, '4');
    await tap(tester, 'Valider');
    await tap(tester, '0,3 A');
    await tap(tester, 'Valider');
    expect(find.textContaining('4 / 4 points'), findsOneWidget);
  });
}
