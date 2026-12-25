import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/design.dart';
import 'package:mission_reader/lesson_view.dart';
import 'package:mission_reader/main.dart' as app;
import 'package:mission_reader/student.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<LessonDoc> _content(String file) {
  final raw = jsonDecode(File('assets/$file').readAsStringSync());
  final rows = raw is List ? raw : raw['lessons'] as List;
  return [
    for (final row in rows) (row['content'] ?? row) as LessonDoc,
  ];
}

final documents = [
  for (final file in ['lessons.json', 'offline.json', 'workshops.json'])
    ..._content(file)
];

LessonDoc block(String type, Map<String, dynamic> data,
        {String? id, Map<String, dynamic> settings = const {}}) =>
    {
      'id': id ?? type,
      'type': type,
      'schema': 1,
      'alt': '',
      'settings': settings,
      'data': data,
    };

LessonDoc lesson({String subject = 'Mathématiques'}) => {
      'schema': 1,
      'subject': subject,
      'level': 'BEPC',
      'title': 'Le prix des cahiers',
      'skill': 'Isoler l’inconnue.',
      'blocks': [
        block('situation', {
          'text': 'Trois cahiers coûtent 900 F. Quel est le prix d’un cahier ?'
        }),
        block('text', {'text': 'On divise les deux membres par trois.'}),
        block('example', {
          'text': '3x = 900. On divise par 3. Vérification, 3 × 300 = 900.'
        }),
        block('card', {'text': 'Que vaut 6 × 7 ?', 'answer': 'Quarante-deux'}),
        block('choice', {
          'text': 'Combien vaut x ?',
          'options': ['300 F', '903 F'],
          'answer': 0,
          'feedback': '900 ÷ 3 = 300.'
        }, settings: {
          'points': 2
        }),
        block('gap', {
          'text': 'Nomme le résultat d’une multiplication.',
          'answer': 'équivalent',
          'feedback': 'Relis l’explication.'
        }, settings: {
          'points': 1
        }),
        block('summary', {'text': 'Diviser puis vérifier.'}),
      ],
    };

Map<String, dynamic> row({String subject = 'Mathématiques'}) =>
    {'id': 'essai', 'version': 1, 'content': lesson(subject: subject)};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final roboto = FontLoader('Roboto')
      ..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
    await roboto.load();
  });
  setUp(() async {
    lessonFullPage = false;
    lessonIllustration = null;
    SharedPreferences.setMockInitialValues({});
    await restartStudentSession();
  });

  Future<SharedPreferences> open(WidgetTester t,
      {Map<String, dynamic>? source,
      Size size = const Size(375, 812),
      double scale = 1,
      bool still = false}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final prefs = await SharedPreferences.getInstance();
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpWidget(MaterialApp(
        theme: missionTheme(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale), disableAnimations: still),
            child: child!),
        home: app.Lesson(row: source ?? row(), store: prefs)));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    return prefs;
  }

  Future<void> press(WidgetTester t, String label) async {
    final f = find.text(label);
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  group('Découpage', () {
    test('Aucun texte de cours n’est modifié ni coupé au mauvais endroit', () {
      expect(documents.length, greaterThan(1200));
      int split = 0;
      for (final doc in documents) {
        for (final b in (doc['blocks'] as List).cast<LessonDoc>()) {
          final text = b['data']['text'] as String;
          final pieces = splitSentences(text, subject: doc['subject']);
          final reason = '${doc['title']} · $pieces';
          expect(pieces.join(), text, reason: reason);
          expect(blockPieces(b, subject: doc['subject']).join(), text,
              reason: reason);
          if (pieces.length > 1) split++;
          for (final (i, piece) in pieces.indexed) {
            expect(piece.trim(), isNotEmpty, reason: reason);
            if (i > 0) {
              expect(piece, isNot(matches(RegExp(r'^[\d,.;:)»”a-zà-ÿ]'))),
                  reason: reason);
            }
            expect('«'.allMatches(piece).length, '»'.allMatches(piece).length,
                reason: reason);
          }
        }
      }
      expect(split, greaterThan(2000));
    });

    test('Nombres, abréviations, citations et initiales restent entiers', () {
      for (final (text, count) in [
        ('Il paie 1 250 F pour 2,5 kg. Il reste 3 F.', 2),
        ('Voir p. 28 et p. 30–31. Refais le calcul.', 2),
        ('Au Ier s. av. J.-C. Rome domine la région.', 1),
        ('Le roman de J. Dupont cite M. Kouassi.', 1),
        ('Prends un stylo, etc. Le reste suit.', 1),
        ('« Il pleut. Rentrons ! » La phrase est au présent.', 2),
        ('On lit « Il pleut. Rentrons ! » dans le texte.', 1),
        ('U vaut 5 V. Le courant baisse.', 2),
        ('Le côté mesure 12 mm. Double-le.', 2),
        ('(Voir la figure. Elle aide.) Calcule.', 1),
        ('Vraiment ? Oui ! Attends… Voilà.', 4),
        ('Ich danke … Lehrer.', 1),
        ('Première ligne\nDeuxième ligne', 2),
        ('Sans point final', 1),
        ('', 1),
      ]) {
        final pieces = splitSentences(text);
        expect(pieces.join(), text);
        expect(pieces, hasLength(count), reason: '$pieces');
      }
      expect(splitSentences('Er kommt am 3. Oktober.', subject: 'Allemand'),
          hasLength(1));
    });
  });

  test('Chaque type et chaque matière a son style lisible', () {
    expect(blockStyles.keys.toSet(), app.headings.keys.toSet());
    expect(readingMinutes(lesson()), 1);
    expect(countWords('Il paie 900 F — vraiment ?'), 5);
    for (final doc in documents) {
      final minutes = readingMinutes(doc);
      expect((minutes - 1) * 130, lessThan(lessonWords(doc)));
      expect(minutes * 130, greaterThanOrEqualTo(lessonWords(doc)));
    }
    double contrast(Color a, Color b) {
      final x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
      return x > y ? x / y : y / x;
    }

    for (final subject
        in documents.map((d) => d['subject'] as String).toSet()) {
      expect(
          contrast(subjectStyle(subject).color, Colors.white), greaterThan(4.5),
          reason: subject);
    }
    for (final s in blockStyles.values) {
      final tint =
          Color.alphaBlend(s.color.withValues(alpha: .1), Colors.white);
      expect(contrast(s.color, tint), greaterThan(4.5), reason: s.label);
    }
  });

  testWidgets('En-tête, exemple en étapes et transition', (t) async {
    await open(t);
    expect(find.text('Isoler l’inconnue.'), findsOneWidget);
    expect(find.text('BEPC · 3e'), findsOneWidget);
    expect(find.textContaining('Environ 1 min'), findsOneWidget);
    expect(find.text('Quel est le prix d’un cahier ?'), findsOneWidget);
    await press(t, 'Suivant');
    await t.tap(find.text('Suivant'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Explication'), findsOneWidget);
    expect(find.text('Exemple résolu'), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.text('Explication'), findsNothing);
    expect(find.text('On divise par 3.'), findsOneWidget);
    expect(find.text('Vérification, 3 × 300 = 900.'), findsOneWidget);
  });

  testWidgets('La carte tourne, ou change aussitôt sans animation', (t) async {
    for (final still in [false, true]) {
      await open(t, still: still);
      for (int i = 0; i < 3; i++) {
        await press(t, 'Suivant');
      }
      expect(find.text('Quarante-deux'), findsNothing);
      await t.tap(find.text('Retourner la carte'));
      await t.pump();
      if (!still) {
        expect(find.text('Quarante-deux'), findsNothing);
        await t.pump(const Duration(milliseconds: 100));
        expect(t.hasRunningAnimations, isTrue);
        await t.pumpAndSettle();
      }
      expect(find.text('Quarante-deux'), findsOneWidget);
      await press(t, 'Revoir la question');
      expect(find.text('Que vaut 6 × 7 ?'), findsOneWidget);
    }
  });

  testWidgets('QCM : choix de l’élève et bonne réponse', (t) async {
    await open(t);
    for (int i = 0; i < 4; i++) {
      await press(t, 'Suivant');
    }
    await press(t, '903 F');
    expect(find.text('À revoir'), findsOneWidget);
    expect(find.text('Ton choix'), findsOneWidget);
    expect(find.text('Bonne réponse'), findsOneWidget);
    expect(find.text('900 ÷ 3 = 300.'), findsOneWidget);
    expect(find.textContaining('0 / 3 pts'), findsOneWidget);
  });

  testWidgets('Réponse vide ignorée, Entrée valide, accents signalés',
      (t) async {
    for (final (subject, points, title, remark) in [
      ('Mathématiques', 1, 'Bravo !', 'Pense aux accents'),
      ('Français', 0, 'À revoir', 'Seuls les accents diffèrent'),
    ]) {
      await open(t, source: row(subject: subject));
      for (int i = 0; i < 5; i++) {
        await press(t, 'Suivant');
      }
      await press(t, 'Vérifier');
      expect(find.text('Écris ta réponse avant de vérifier.'), findsOneWidget);
      expect(find.text('À revoir'), findsNothing);
      await t.enterText(find.byType(TextField), '  Equivalent ');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(find.textContaining(remark), findsOneWidget);
      expect(find.textContaining('$points / 3 pts'), findsOneWidget);
    }
  });

  testWidgets('Page complète : activités, sommaire et retour aux étapes',
      (t) async {
    await open(t);
    await press(t, 'Page complète');
    for (final label in ['Explication', 'Exemple résolu', 'À retenir']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Suivant'), findsNothing);
    await press(t, '300 F');
    expect(find.textContaining('2 / 3 pts'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'équivalent');
    await press(t, 'Vérifier');
    expect(find.textContaining('3 / 3 pts'), findsOneWidget);
    expect(find.text('Bravo !'), findsNWidgets(2));
    expect(find.textContaining('Tout est juste'), findsOneWidget);
    expect(find.text('100 %'), findsOneWidget);

    await t.tap(find.byTooltip('Sommaire de la leçon'));
    await t.pumpAndSettle();
    expect(find.textContaining('Question réussie'), findsNWidgets(2));
    expect(find.textContaining('2 sur 2 questions réussies'), findsWidgets);
    await press(t, '3. Exemple résolu');
    final top = t.getTopLeft(find.text('Exemple résolu')).dy;
    expect(top, inInclusiveRange(60, 260));
    await t.tap(find.byTooltip('Sommaire de la leçon'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(ChoiceChip, 'Étape par étape').last);
    await t.pumpAndSettle();
    expect(find.textContaining('Étape 3 / 7'), findsOneWidget);
    expect(find.text('Explication'), findsNothing);
  });

  testWidgets('Recommencer demande confirmation avant d’effacer', (t) async {
    await open(t);
    for (int i = 0; i < 4; i++) {
      await press(t, 'Suivant');
    }
    await press(t, '300 F');
    await press(t, 'Suivant');
    await press(t, 'Suivant');
    expect(find.text('Il reste une question à compléter.'), findsOneWidget);
    await press(t, 'Recommencer');
    await press(t, 'Garder mes réponses');
    expect(find.textContaining('2 / 3 pts'), findsOneWidget);
    await press(t, 'Recommencer');
    await press(t, 'Effacer et recommencer');
    expect(find.textContaining('Étape 1 / 7 · 0 / 3 pts'), findsOneWidget);
  });

  testWidgets('Rien n’est mémorisé sans consentement', (t) async {
    final prefs = await open(t);
    await press(t, 'Suivant');
    await press(t, 'Retour');
    await press(t, 'Page complète');
    await press(t, '300 F');
    expect(prefs.getKeys(), isEmpty);
  });

  testWidgets('Illustration affichée une seule fois après l’explication',
      (t) async {
    lessonIllustration = (doc) => Text('Schéma ${doc['subject']}');
    lessonFullPage = true;
    await open(t);
    expect(find.text('Schéma Mathématiques'), findsOneWidget);
    expect(
        t.getTopLeft(find.text('Schéma Mathématiques')).dy,
        greaterThan(
            t.getTopLeft(find.textContaining('On divise les deux')).dy));
    lessonIllustration = (_) => null;
    await open(t);
    expect(find.textContaining('Schéma'), findsNothing);
  });

  testWidgets('Quiz de leçon : choix, correction visible et saisie tolérante',
      (t) async {
    await t.runAsync(preloadStudentLessons);
    t.view.physicalSize = const Size(375, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    int id = 29;
    await t.pumpWidget(MaterialApp(
        home: StatefulBuilder(
            builder: (_, change) =>
                studentScreen(id, (next) => change(() => id = next)))));
    await t.pumpAndSettle();
    await press(t, 'Valider');
    expect(find.text('Choisis une réponse.'), findsOneWidget);
    expect(find.textContaining('Question 1 sur 3'), findsOneWidget);
    await press(t, '5x = 28');
    await press(t, 'Valider');
    expect(find.text('Ton choix'), findsOneWidget);
    expect(find.text('Bonne réponse'), findsOneWidget);
    await press(t, 'Valider');
    expect(find.text('Écris ta réponse avant de vérifier.'), findsOneWidget);
    expect(find.textContaining('Question 2 sur 3'), findsOneWidget);
    await t.enterText(find.byType(TextFormField), ' 7,0 ');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(find.text('Bravo !'), findsOneWidget);
    await press(t, '5');
    await press(t, 'Valider');
    expect(find.text('2 / 4 points'), findsOneWidget);
    expect(find.text('Question 1 · À revoir'), findsOneWidget);
    expect(find.text('Ton choix'), findsOneWidget);
  });

  for (final (size, scale) in [
    (const Size(320, 568), 1.6),
    (const Size(375, 812), 1.0),
    (const Size(1280, 800), 1.0),
  ]) {
    testWidgets('Sans débordement en $size, texte ×$scale', (t) async {
      final long = documents.reduce(
          (a, b) => '${a['title']}'.length > '${b['title']}'.length ? a : b);
      final types = <String>{};
      final samples = [
        lesson(),
        long,
        // Une leçon par matière, et chaque type de bloc au moins une fois.
        for (final d in documents)
          if ((d['blocks'] as List).any((b) => b['type'] != 'lab') &&
              types.add(d['subject']))
            d,
        documents.firstWhere(
            (d) => (d['blocks'] as List).any((b) => b['type'] == 'lab')),
      ];
      for (final doc in samples) {
        lessonFullPage = true;
        final source = {'id': 'x', 'version': 1, 'content': doc};
        await open(t, source: source, size: size, scale: scale, still: true);
        lessonFullPage = false;
        await open(t, source: source, size: size, scale: scale, still: true);
      }
      await open(t, size: size, scale: scale, still: true);
      await t.tap(find.byTooltip('Sommaire de la leçon'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      for (final f in find.byType(ChoiceChip).evaluate()) {
        expect(f.size!.height, greaterThanOrEqualTo(48));
      }
      await press(t, '5. QCM');
      await press(t, '903 F');
      await press(t, 'Suivant');
      await t.enterText(find.byType(TextField), 'faux');
      await press(t, 'Vérifier');
      await press(t, 'Suivant');
      expect(find.text('Ton bilan'), findsOneWidget);
      expect(find.text('Réessayer cette question'), findsNWidgets(2));
    });
  }
}
