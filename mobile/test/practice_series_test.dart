import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/answers.dart';
import 'package:mission_reader/api_config.dart' show offline;
import 'package:mission_reader/practice.dart';
import 'package:mission_reader/study.dart';

typedef Doc = Map<String, dynamic>;

Doc block(String type, String text,
        {Object? answer, List<String>? options, int points = 1}) =>
    {
      'type': type,
      'data': {
        'text': text,
        if (answer != null) 'answer': answer,
        if (options != null) 'options': options,
        'feedback': 'Explication de $text',
      },
      'settings': {'points': points}
    };

Doc lesson(String title, List<Doc> blocks, {String subject = 'Mathématiques'}) {
  return {
    'content': {
      'title': title,
      'subject': subject,
      'level': 'BEPC',
      'blocks': [block('summary', 'Rappel de $title'), ...blocks]
    }
  };
}

PracticeQuestion ask(String prompt, List<String> options, String answer,
        {String feedback = '', String subject = ''}) =>
    PracticeQuestion('L', prompt, options, answer, feedback, '', 1,
        subject: subject);

List<Doc> bundled() {
  final docs = <Doc>[];
  void walk(Object? o) {
    if (o is Map) {
      if (o['blocks'] is List) docs.add(Map<String, dynamic>.from(o));
      o.values.forEach(walk);
    } else if (o is List) {
      o.forEach(walk);
    }
  }

  for (final name in ['lessons', 'offline', 'workshops']) {
    walk(jsonDecode(File('assets/$name.json').readAsStringSync()));
  }
  return docs;
}

void main() {
  // L’enregistrement distant est simulé ; la variante hors ligne a ses tests.
  if (offline) return;
  TestWidgetsFlutterBinding.ensureInitialized();
  late http.Client previous;
  late List<Doc> posted;
  setUp(() {
    previous = account.client;
    posted = [];
    account.client = MockClient((req) async {
      http.Response json(Object data) =>
          http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
      if (req.url.path.endsWith('accounts'))
        return json({'id': 'profil', 'alias': 'test', 'token': 'jeton'});
      posted.add(jsonDecode(utf8.decode(req.bodyBytes)) as Doc);
      return json({'exam': 'BEPC', 'series': '', 'results': []});
    });
  });

  void scenario(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(name, (t) async {
        await account.login('test', 'synthétique');
        try {
          await body(t);
        } finally {
          await t.pumpWidget(const SizedBox.shrink());
          await t.pump(const Duration(seconds: 1));
          await account.logout();
          study.clear();
          account.client = previous;
        }
      });

  Future<void> open(WidgetTester t, String kind, List<Doc> rows,
      {Size size = const Size(410, 1500),
      double scale = 1,
      bool still = false,
      String subject = 'Mathématiques'}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.reset);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale), disableAnimations: still),
            child: child!),
        home: Builder(
            builder: (context) => Scaffold(
                body: Center(
                    child: TextButton(
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => Practice(
                                    rows: rows, kind: kind, subject: subject))),
                        child: const Text('Ouvrir')))))));
    await t.tap(find.text('Ouvrir'));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String text) async {
    // Laisse passer le délai qui neutralise les doubles appuis.
    await t.pump(const Duration(milliseconds: 260));
    final f = find.text(text).first;
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  final quatre =
      block('choice', '2 + 2', answer: 1, options: ['Sept', 'Quatre', 'Neuf']);
  final six =
      block('choice', '3 + 3', answer: 0, options: ['Six', 'Huit', 'Un']);

  group('Correction', () {
    test('Les accents comptent en langues, les nombres sont comparés', () {
      final maths = ask('q', [], 'médiane', subject: 'Mathématiques');
      expect(maths.correct('Mediane'), isTrue);
      expect(maths.accentSlip('Mediane'), isTrue);
      final french = ask('q', [], 'où', subject: 'Français');
      expect(french.correct('ou'), isFalse);
      expect(french.accentSlip('ou'), isTrue);
      expect(french.accentSlip('où'), isFalse);
      expect(ask('q', [], '1000').correct('1 000,0'), isTrue);
      expect(ask('q', ['é', 'e'], 'é').correct('e'), isFalse);
      final read = PracticeQuestion.read([
        lesson('A', [block('gap', 'q', answer: 'x')], subject: 'Anglais')
      ]).single;
      expect(read.subject, 'Anglais');
    });

    test('L’indice du jeu ne livre jamais une réponse courte ou chiffrée', () {
      expect(ask('q', [], '7').clue, 'Cherche un nombre à un seul chiffre.');
      expect(
          ask('q', [], '-12').clue, 'Cherche un nombre négatif à 2 chiffres.');
      expect(ask('q', [], '3,5').clue, 'Cherche un nombre décimal.');
      expect(ask('q', [], 'ré').clue, isNot(contains('r »')));
      expect(ask('q', [], 'glucose').clue, 'L’initiale est « g ».');
      for (final q in PracticeQuestion.read(bundled())) {
        if (q.options.isNotEmpty) continue;
        final clue = q.clue.split('\n').first;
        expect(checkAnswer(RegExp('« (.*) »').firstMatch(clue)?[1], q.answer),
            AnswerCheck.wrong,
            reason: q.prompt);
        if (readNumber(q.answer) != null)
          expect(clue, isNot(contains('«')), reason: q.prompt);
      }
    });
  });

  group('Mélange', () {
    test('Vrai/Faux et options liées gardent leur ordre', () {
      for (final q in [
        ask('q', ['Vrai', 'Faux'], 'Vrai'),
        ask('q', ['4', '5', 'Aucune des réponses'], '4'),
        ask('q', ['4', '5', "Aucune de ces propositions"], '4'),
        ask('q', ['4', '5', 'Toutes les réponses'], '4'),
        ask('q', ['x', 'y', 'A et B'], 'x'),
        ask('q', ['x', 'y', 'Les deux'], 'x'),
        ask('q', ['x', 'y', 'None of the above'], 'x'),
        ask('Pourquoi la réponse B est-elle fausse ?', ['x', 'y', 'z'], 'x'),
        ask('q', ['x', 'y', 'z'], 'x', feedback: 'La première option suffit.'),
      ]) {
        expect(q.canShuffle, isFalse, reason: '${q.prompt} ${q.options}');
        expect(identical(q.shuffled(), q), isTrue);
      }
      expect(ask('Un premier choix', ['x', 'y', 'z'], 'x').canShuffle, isTrue);
    });

    test('Tout le catalogue reste juste et la bonne place varie', () {
      final places = [0, 0, 0];
      var kept = 0, all = 0;
      final random = math.Random(3);
      for (final q in PracticeQuestion.read(bundled())) {
        if (q.options.isEmpty) continue;
        all++;
        if (!q.canShuffle) kept++;
        final mixed = q.shuffled(random);
        expect(mixed.options.toSet(), q.options.toSet());
        expect(mixed.options.where(mixed.correct), [q.answer]);
        expect([mixed.lesson, mixed.points, mixed.feedback, mixed.subject],
            [q.lesson, q.points, q.feedback, q.subject]);
        if (q.options.length == 3) places[mixed.options.indexOf(q.answer)]++;
      }
      expect(all, greaterThan(800));
      expect(kept / all, lessThan(.05));
      for (final n in places) {
        expect(n / all, inInclusiveRange(.27, .4));
      }
    });
  });

  group('Quitter', () {
    scenario('Confirmation pendant la série seulement', (t) async {
      await open(t, 'Exercices', [
        lesson('Calcul', [quatre])
      ]);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Ouvrir'), findsOneWidget);
      await t.tap(find.text('Ouvrir'));
      await t.pumpAndSettle();
      await tap(t, 'Commencer');
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Quitter cette série ?'), findsOneWidget);
      await tap(t, 'Continuer la série');
      expect(find.text('2 + 2'), findsOneWidget);
      // Retour système.
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await tap(t, 'Quitter sans terminer');
      expect(find.text('Ouvrir'), findsOneWidget);
      expect(posted, isEmpty);
      await tap(t, 'Ouvrir');
      for (final s in ['Commencer', 'Quatre', 'Vérifier', 'Voir mon bilan']) {
        await tap(t, s);
      }
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Ouvrir'), findsOneWidget);
      expect(posted, hasLength(1));
    });

    scenario('L’échéance ferme la question et rend la copie une fois',
        (t) async {
      await open(t, 'Interrogations', [
        lesson('Calcul', [quatre])
      ]);
      await tap(t, '30 s');
      await tap(t, 'Commencer');
      await tap(t, 'Quatre');
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Quitter cette série ?'), findsOneWidget);
      await t.pump(const Duration(seconds: 31));
      await t.pumpAndSettle();
      expect(find.text('Quitter cette série ?'), findsNothing);
      expect(find.textContaining('Temps écoulé'), findsOneWidget);
      expect(posted.single['score'], 1);
    });
  });

  scenario('Entrée valide puis avance, sans double déclenchement', (t) async {
    await open(t, 'Exercices', [
      lesson('Calcul', [block('gap', 'Douze ?', answer: 'douze'), six])
    ]);
    await tap(t, 'Commencer');
    for (int n = 0; n < 2; n++) {
      if (find.byType(TextField).evaluate().isNotEmpty) {
        await t.enterText(find.byType(TextField), 'douze');
        // Le navigateur envoie l’action de saisie et la touche physique.
        await t.testTextInput.receiveAction(TextInputAction.done);
      } else {
        final before = t.getTopLeft(find.text('Six')).dy;
        final rank = ['Huit', 'Un']
            .where((s) => t.getTopLeft(find.text(s)).dy < before)
            .length;
        await t.sendKeyEvent([
          LogicalKeyboardKey.digit1,
          LogicalKeyboardKey.digit2,
          LogicalKeyboardKey.digit3
        ][rank]);
        await t.pump();
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
      }
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump();
      expect(find.text('Bien joué !'), findsOneWidget);
      expect(find.text('Question ${n + 1} / 2'), findsOneWidget);
      await t.pumpAndSettle();
      await t.pump(const Duration(milliseconds: 300));
      await t.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await t.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await t.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
    }
    expect(find.text('Corrigé détaillé'), findsOneWidget);
    expect(posted.single['score'], 2);
  });

  scenario('Un double appui sur Vérifier ne saute pas la correction',
      (t) async {
    await open(t, 'Exercices', [
      lesson('Calcul', [quatre, six])
    ]);
    await tap(t, 'Commencer');
    await tap(t, find.text('Quatre').evaluate().isNotEmpty ? 'Quatre' : 'Six');
    await t.tap(find.text('Vérifier'));
    await t.pump(const Duration(milliseconds: 60));
    await t.ensureVisible(find.text('Question suivante'));
    await t.tap(find.text('Question suivante'));
    await t.pump(const Duration(milliseconds: 60));
    expect(find.text('Bien joué !'), findsOneWidget);
    await tap(t, 'Question suivante');
    expect(find.text('Question 2 / 2'), findsOneWidget);
  });

  scenario('Le nombre choisi survit à un chapitre plus court', (t) async {
    Doc many(String title, int n) => lesson(title, [
          for (int i = 0; i < n; i++) block('gap', '$title n° $i', answer: '$i')
        ]);
    await open(t, 'Exercices', [many('Court', 3), many('Long', 12)]);
    Future<void> chapter(String from, String to) async {
      await tap(t, from);
      await t.tap(find.text(to).last);
      await t.pumpAndSettle();
    }

    await chapter('Tous les chapitres', 'Court');
    await t.tap(find.widgetWithText(ChoiceChip, '3'));
    await t.pumpAndSettle();
    await chapter('Court', 'Tous les chapitres');
    expect(
        t
            .widgetList<ChoiceChip>(find.byType(ChoiceChip))
            .where((c) => c.selected),
        hasLength(1));
  });

  scenario('Une question commune à deux leçons n’est posée qu’une fois',
      (t) async {
    await open(t, 'Devoirs', [
      lesson('A', [quatre]),
      lesson('B', [quatre, six])
    ]);
    expect(find.text('2 questions'), findsOneWidget);
  });

  scenario('Le temps libre ne court pas quand l’application est masquée',
      (t) async {
    await open(t, 'Exercices', [
      lesson('Calcul', [quatre])
    ]);
    await tap(t, 'Commencer');
    await t.pump(const Duration(seconds: 3));
    void state(AppLifecycleState s) =>
        t.binding.handleAppLifecycleStateChanged(s);
    state(AppLifecycleState.inactive);
    state(AppLifecycleState.hidden);
    state(AppLifecycleState.paused);
    await t.pump(const Duration(minutes: 5));
    state(AppLifecycleState.hidden);
    state(AppLifecycleState.inactive);
    state(AppLifecycleState.resumed);
    await t.pump(const Duration(seconds: 2));
    expect(find.textContaining('00:0'), findsOneWidget);
    expect(find.text('00:00'), findsNothing);
  });

  scenario('Ma copie guide vers les blancs et les questions marquées',
      (t) async {
    await open(t, 'Devoirs', [
      lesson('Calcul', [quatre, six])
    ]);
    await tap(t, 'Commencer');
    await tap(t, 'Marquer à relire');
    await tap(t, 'Passer cette question');
    await tap(t, 'Six');
    await tap(t, 'Relire ma copie');
    expect(find.text('1 à compléter'), findsOneWidget);
    expect(find.text('1 à relire'), findsOneWidget);
    await tap(t, 'Compléter ma copie');
    expect(find.text('Question 1 / 2'), findsOneWidget);
    await tap(t, 'Quatre');
    await tap(t, 'Ma copie');
    await tap(t, 'Rendre ma copie');
    expect(posted.single['score'], 2);
  });

  scenario('Le bilan sépare les chapitres', (t) async {
    await open(t, 'Devoirs', [
      lesson('Sommes', [quatre]),
      lesson('Doubles', [six])
    ]);
    for (final s in [
      'Commencer', 'Quatre', 'Question suivante', 'Huit', //
      'Relire ma copie', 'Rendre ma copie'
    ]) {
      await tap(t, s);
    }
    expect(find.text('Chapitre par chapitre'), findsOneWidget);
    expect(find.text('1 / 1 point · tout juste'), findsOneWidget);
    expect(find.text('0 / 1 point · 1 à revoir'), findsOneWidget);
    expect(find.text('50 %'), findsOneWidget);
  });

  scenario('Cartes : les cartes à revoir reviennent, rien n’est enregistré',
      (t) async {
    await open(t, 'Exercices', [
      lesson('Calcul', [
        quatre,
        block('card', 'Carré de 4', answer: '16'),
        block('card', 'Carré de 5', answer: '25')
      ])
    ]);
    await tap(t, 'Cartes mémoire');
    expect(find.text('2 cartes'), findsOneWidget);
    await tap(t, 'Commencer');
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, 'Continuer la série');
    final first = find.text('Carré de 4').evaluate().isNotEmpty;
    expect(find.text('16'), findsNothing);
    await tap(t, 'Retourner la carte');
    expect(find.text(first ? '16' : '25'), findsOneWidget);
    await tap(t, 'À revoir');
    await tap(t, 'Retourner la carte');
    await tap(t, 'Je savais');
    expect(find.text('Tu reprends les cartes à revoir.'), findsOneWidget);
    expect(find.text(first ? 'Carré de 4' : 'Carré de 5'), findsOneWidget);
    await tap(t, 'Retourner la carte');
    await tap(t, 'Je savais');
    expect(find.text('1 carte sue dès le premier passage'), findsOneWidget);
    expect(find.textContaining('pas une note'), findsOneWidget);
    await tap(t, 'Reprendre ces cartes (1)');
    expect(find.text('Carte 1 / 1'), findsOneWidget);
    await tap(t, 'Retourner la carte');
    await tap(t, 'Je savais');
    await tap(t, 'Choisir une autre série');
    expect(find.text('Choisis ton format'), findsOneWidget);
    expect(posted, isEmpty);
  });

  scenario('Exercices guidés : brouillon, aide, exemple et reprise', (t) async {
    await open(t, 'Exercices', [
      lesson('Poids', [
        block('example', 'P = m × g'),
        block('guided', 'Calcule le poids.'),
        block('practice', 'Compare deux poids.'),
      ])
    ]);
    // Sans question corrigée, le format disponible est proposé d’emblée.
    expect(find.text('2 exercices'), findsOneWidget);
    await tap(t, 'Commencer');
    await t.enterText(find.byType(TextField), 'Mon calcul');
    expect(find.text('Rappel de Poids'), findsNothing);
    await tap(t, 'Voir une aide');
    expect(find.text('Rappel de Poids'), findsOneWidget);
    await tap(t, 'Voir l’exemple de la leçon');
    expect(find.text('P = m × g'), findsOneWidget);
    await tap(t, 'À retravailler');
    expect(find.text('Rappel de Poids'), findsNothing);
    await tap(t, 'Exercice précédent');
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text,
        'Mon calcul');
    await tap(t, 'À retravailler');
    await tap(t, 'J’ai réussi');
    expect(find.text('Mon calcul'), findsOneWidget);
    expect(find.text('Réussi selon toi'), findsOneWidget);
    await tap(t, 'Reprendre les exercices à retravailler');
    expect(find.text('Exercice 1 / 1'), findsOneWidget);
    await tap(t, 'J’ai réussi');
    expect(find.text('Réussi selon toi'), findsNWidgets(2));
    expect(posted, isEmpty);
  });

  scenario('Duos : quitter une partie entamée se confirme', (t) async {
    await open(t, 'Jeux', [
      lesson('Calcul', [
        block('card', 'Carré de 4', answer: '16'),
        block('card', 'Carré de 5', answer: '25')
      ])
    ]);
    await tap(t, 'Associer 2 paires');
    await tap(t, 'Carré de 4');
    await tap(t, '25');
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, 'Quitter sans terminer');
    expect(find.text('Associer 2 paires'), findsOneWidget);
    expect(posted, isEmpty);
  });

  scenario('Un changement de compte ferme les formats auto-évalués', (t) async {
    await open(t, 'Exercices', [
      lesson('Calcul', [block('card', 'Carré de 4', answer: '16')])
    ]);
    await tap(t, 'Commencer');
    await account.logout();
    await t.pumpAndSettle();
    expect(find.text('Session terminée'), findsOneWidget);
    expect(find.text('Carré de 4'), findsNothing);
  });

  final long = 'Une proposition assez longue pour tenir sur plusieurs lignes';
  for (final (size, scale) in [
    (const Size(320, 568), 1.6),
    (const Size(375, 812), 1.0),
    (const Size(1280, 800), 1.0)
  ]) {
    for (final still in [false, true]) {
      scenario(
          'Aucun débordement ${size.width.toInt()} × $scale'
          '${still ? " · sans animation" : ""}', (t) async {
        final rows = [
          for (final n in ['Un', 'Deux'])
            lesson('$n · chapitre au titre particulièrement développé', [
              block('choice', 'Question $n développée sur plusieurs lignes ?',
                  answer: 0,
                  options: ['Juste $n', long, '$long encore'],
                  points: 100),
              block('card', 'Recto $n développé sur plusieurs lignes',
                  answer: long),
              block('example', long),
              block('guided', 'Énoncé $n. $long'),
            ])
        ];
        Future<void> show(String kind) =>
            open(t, kind, rows, size: size, scale: scale, still: still);
        Future<void> seek(Finder target) async {
          final view =
              t.state<ScrollableState>(find.byType(Scrollable).first).position;
          for (double y = 0; target.evaluate().isEmpty && y < 9000; y += 150) {
            view.jumpTo(math.min(y, view.maxScrollExtent));
            await t.pump();
          }
        }

        // Une minuterie peut tourner, mais aucune animation ne doit rester.
        Future<void> go(List<String> labels) async {
          for (final s in labels) {
            await t.pump(const Duration(milliseconds: 260));
            await seek(find.text(s));
            await t.ensureVisible(find.text(s).first);
            await t.pump();
            await t.tap(find.text(s).first);
            await t.pump();
            // Les transitions de page et de bouton restent celles de Flutter.
            await t.pumpAndSettle();
            expect(t.takeException(), isNull, reason: s);
          }
        }

        Future<String> own() async {
          await seek(find.textContaining('· chapitre'));
          for (final n in ['Un', 'Deux']) {
            if (find.textContaining('$n · chapitre').evaluate().isNotEmpty)
              return 'Juste $n';
          }
          throw StateError('Question introuvable');
        }

        for (final kind in ['Devoirs', 'Interrogations']) {
          await show(kind);
          await go(['Commencer', 'Marquer à relire']);
          await go([await own(), 'Question suivante', 'Relire ma copie']);
          await go(['Rendre malgré les blancs']);
        }
        await show('Jeux');
        await go(['Décoller']);
        await go([await own(), 'Envoyer', 'Question suivante', 'Indice · 1 ★']);
        await go([await own(), 'Envoyer', 'Voir mon bilan']);
        await show('Exercices');
        await go(['Cartes mémoire', 'Commencer', 'Retourner la carte']);
        await go(['À revoir', 'Terminer maintenant']);
        await show('Exercices');
        await go(['Exercices guidés', 'Commencer', 'Voir une aide']);
        await go(['Voir l’exemple de la leçon', 'J’ai réussi']);
        await go(['À retravailler']);
        await show('Exercices');
        await go(['Commencer']);
        await go([await own(), 'Vérifier']);
        if (still) {
          final fades = t
              .widgetList<Opacity>(find.byType(Opacity))
              .where((o) => o.opacity < 1);
          expect(fades, isEmpty);
        }
      });
    }
  }
}
