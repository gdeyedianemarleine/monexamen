import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/lab.dart' show ScienceLab;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/student.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(preloadStudentLessons);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await restartStudentSession();
  });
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

  testWidgets(
      'Résultats, notes et bloc lus après relance volontaire de l’espace invité',
      (tester) async {
    await open(tester, 13);
    await tap(tester,
        'Mémoriser mes progrès et notes en mode invité sur cet appareil');
    await open(tester, 23);
    await tap(tester, 'Suite');
    await tap(tester, 'Annotations');
    await tester.enterText(
        find.byType(TextFormField).last, 'Vérifier les deux membres');
    await tap(tester, 'Enregistrer la note');
    await open(tester, 34);
    await tap(tester, '12');
    await tap(tester, '15');
    await tap(tester, 'Vérifier');
    await tester.pumpWidget(const SizedBox.shrink());
    await restartStudentSession();
    await open(tester, 28);
    expect(find.text('Vérifier les deux membres'), findsOneWidget);
    await tap(tester, 'Revoir le bloc');
    expect(find.textContaining('Bloc 2 /'), findsOneWidget);
    await open(tester, 40);
    expect(find.textContaining('1/1'), findsOneWidget);
  });
  testWidgets('Inscription, changement de compte et cloisonnement du profil',
      (tester) async {
    final oldClient = account.client;
    final actions = <String>[];
    account.client = MockClient((req) async {
      final data = jsonDecode(req.body) as Map;
      expect(req.url.path, '/api/accounts');
      final a = data['action'] as String;
      actions.add(a);
      if (a == 'logout') return http.Response('{}', 200);
      if (data['secret'] != 'SecretDeTest-1')
        return http.Response(jsonEncode('Accès refusé'), 401);
      return http.Response(
          jsonEncode({
            'id': data['alias'] == 'eleveA' ? 'id1' : 'id2',
            'alias': data['alias'],
            'token': 'session-test',
            'code': 'recovery-test'
          }),
          200);
    });
    try {
      await open(tester, 4);
      await tester.enterText(find.byType(TextField).first, 'eleveA');
      await tester.enterText(find.byType(TextField).last, 'SecretDeTest-1');
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tap(tester, 'Créer mon compte');
      expect(find.byType(SelectableText), findsOneWidget);
      await tap(tester, 'J’ai conservé le code en lieu sûr');
      await tap(tester, 'Poursuivre');
      await open(tester, 12);
      await tester.enterText(find.byType(TextFormField).first, 'Mon surnom');
      await tap(tester, 'Enregistrer mon profil');
      expect(find.textContaining('Bonjour Mon surnom'), findsOneWidget);
      await open(tester, 12);
      await tap(tester, 'Se déconnecter');
      await tester.enterText(find.byType(TextField).first, 'eleveB');
      await tester.enterText(find.byType(TextField).last, 'SecretDeTest-1');
      await tap(tester, 'Se connecter');
      expect(find.textContaining('Mon surnom'), findsNothing);
      await open(tester, 12);
      await tap(tester, 'Se déconnecter');
      await tester.enterText(find.byType(TextField).first, 'eleveA');
      await tester.enterText(find.byType(TextField).last, 'SecretDeTest-1');
      await tap(tester, 'Se connecter');
      expect(find.textContaining('Bonjour Mon surnom'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      final snapshot = prefs.getString('student.v2.user.id1')!;
      for (final hidden in [
        'SecretDeTest-1',
        'session-test',
        'recovery-test',
        'eleveA'
      ]) {
        expect(snapshot, isNot(contains(hidden)));
      }
      expect(actions, ['register', 'logout', 'login', 'logout', 'login']);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await account.logout();
      account.client = oldClient;
    }
  });
}
