import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/answers.dart';
import 'package:mission_reader/api_config.dart';
import 'package:mission_reader/book_games.dart' as public;
import 'package:mission_reader/books_data.dart';
import 'package:mission_reader/books_model.dart';
import 'package:mission_reader/games.dart';
import 'package:mission_reader/study.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef Row = Map<String, dynamic>;

Row exercise(String chapter, int i) {
  final kind = const ['choice', 'boolean', 'gap', 'choice'][i % 4];
  final n = i + chapter.length;
  return {
    'id': '$chapter-$i',
    'niveau': i % 3 + 1,
    'kind': kind,
    'points': 1,
    'text': kind == 'boolean'
        ? 'Le chapitre $chapter dit que $n est égal à $n.'
        : 'Chapitre $chapter, question $i : combien font $n plus $n ?',
    if (kind == 'choice') 'options': ['${n + 1}', '${2 * n}', '${2 * n + 1}'],
    'answer': kind == 'choice'
        ? 1
        : kind == 'boolean'
            ? 0
            : '${2 * n}',
    'feedback': 'On compte deux fois $n.',
    if (i.isEven) 'indice': 'Double le nombre $n.',
  };
}

Row chapter(String id, String title,
        {int exercises = 12,
        int words = 5,
        List<String> workshops = const [],
        List<String> series = const []}) =>
    {
      'id': id,
      'title': title,
      'theme': 'Nombres',
      'series': series,
      'refs': ['X'],
      'ateliers': workshops,
      'habiletes': [
        {'verbe': 'Calculer', 'contenu': 'un double'}
      ],
      'situation': 'Awa compte ses mangues.',
      'sections': [
        {
          'title': 'Cours',
          'blocks': [
            for (int k = 0; k < 3; k++)
              {
                'type': k == 0 ? 'methode' : 'exemple',
                'title': 'Démarche $k de $id',
                if (k > 0) 'text': 'Résous le problème $k.',
                'items': [
                  'Lis la consigne $k.',
                  'Ensuite, écris le calcul utile.',
                  'Puis effectue le calcul posé.',
                  'Enfin, réponds par une phrase.'
                ]
              },
            {
              'type': 'exemple',
              'text': 'Trop court.',
              'items': ['Un.', 'Deux.']
            }
          ]
        }
      ],
      'retenir': ['Un double vaut deux fois le nombre.'],
      'glossaire': [
        for (int w = 0; w < words; w++)
          {'mot': 'Mot$w $id', 'sens': 'Définition numéro $w du chapitre $id.'}
      ],
      'exercices': [for (int i = 0; i < exercises; i++) exercise(id, i)],
      'evaluation': {
        'contexte': 'Au marché.',
        'minutes': 20,
        'questions': [
          {
            'text': 'Calcule.',
            'points': 20,
            'solution': ['C’est fait.']
          }
        ]
      }
    };

Book make(List<Row> chapters,
        {String level = 'BEPC', String subject = 'Mathématiques'}) =>
    Book.parse(jsonEncode({
      'schema': 1,
      'level': level,
      'subject': subject,
      'title': '$subject · Essai',
      'chapters': chapters
    }));

Row workshop(String id, String subject,
        {String title = 'Atelier',
        String level = 'BEPC',
        List<String> series = const [],
        String rule = 'Le rein filtre le sang.',
        String question = 'Quel organe pompe le sang ?',
        String answer = 'cœur'}) =>
    {
      'id': id,
      'series': series,
      'content': {
        'title': title,
        'subject': subject,
        'skill': 's',
        'level': level,
        'blocks': [
          {
            'type': 'text',
            'data': {'text': rule}
          },
          {
            'type': 'choice',
            'data': {
              'text': 'Dans $title, combien font 2 et 3 ?',
              'options': ['4', '5', '6'],
              'answer': 1,
              'feedback': '2 + 3 = 5.'
            }
          },
          {
            'type': 'gap',
            'data': {'text': question, 'answer': answer, 'feedback': 'Rappel.'}
          },
          {
            'type': 'card',
            'data': {
              'text': 'Comment appliquer cette notion ?',
              'answer': 'En comptant.'
            }
          }
        ]
      }
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final book = make([
    chapter('un', 'Premier chapitre'),
    chapter('deux', 'Deuxième chapitre au titre nettement plus long',
        exercises: 5, words: 2)
  ]);
  final pack = BookPack(book, '', null);

  group('Contenu', () {
    test('Un chapitre garde ses ateliers, le livre ajoute ceux de la matière',
        () {
      final b = make([
        chapter('un', 'Premier', workshops: ['a', 'disparu']),
        chapter('deux', 'Deuxième')
      ]);
      final rows = [
        workshop('a', 'Mathématiques', title: 'cité'),
        workshop('b', 'Mathématiques',
            title: 'libre',
            question: 'Quel organe filtre le sang ?',
            answer: 'rein'),
        workshop('c', 'EPS', title: 'autre matière'),
        workshop('d', 'Mathématiques',
            title: 'autre niveau', level: 'BAC', series: ['C']),
      ];
      List<String> drive(BookPack p) => [
            for (final a in p.asks)
              if (a.question.startsWith('Dans ')) a.origin.label
          ];
      final one = BookPack(b, '', b.chapters.first, rows);
      expect(drive(one), ['Premier']);
      expect(one.asks.length, 14);
      expect(one.terms.map((t) => t.word), contains('cœur'));
      expect(drive(BookPack(b, '', b.chapters.last, rows)), isEmpty);
      final whole = BookPack(b, '', null, rows);
      expect(drive(whole), ['Premier', 'Atelier « libre »']);
      // L’indice d’atelier disparaît s’il contient la réponse.
      expect(whole.asks.singleWhere((a) => a.answer == 'rein').hint, isEmpty);
      expect(
          whole.asks.singleWhere((a) => a.answer == 'cœur').hint, isNotEmpty);
    });

    test('Séries : un chapitre hors série est absent', () {
      final b = make([
        chapter('un', 'Commun', series: ['C', 'D']),
        chapter('deux', 'Réservé', series: ['C'])
      ], level: 'BAC');
      expect(BookPack(b, 'D', null).asks.map((a) => a.origin.label).toSet(),
          {'Commun'});
      expect(booksFor([b], 'BAC', 'A'), isEmpty);
      expect(booksFor([b], 'BEPC', ''), isEmpty);
      expect(booksFor([b], 'BAC', 'C'), [b]);
    });

    test('Étapes : deux calculs voisins de même forme s’échangent', () {
      expect(
          stepRanks([
            'AM/AB = 4/6 = 2/3.',
            'AN/AC = 6/9 = 2/3.',
            'Les rapports sont égaux.',
            'AM/AB = 1/2.'
          ]),
          [0, 0, 1, 2]);
      expect(
          stepRanks(['Donc 3/5 = MN/10.', 'MN = 3 × 10 ÷ 5 = 6 cm.']), [0, 1]);
      // Un mot court en capitales garde son sens, une phrase aussi.
      expect(stepRanks(['Calcule AB.', 'Calcule AC.', 'Trace AC.']), [0, 0, 1]);
    });

    test('Exemples : seuls ceux dont les étapes s’enchaînent sont gardés', () {
      expect(
          isChain('AB = 4, AC = 3, BC = 5.', [
            'cos B = AB/BC = 4/5 = 0,8.',
            'sin B = AC/BC = 3/5 = 0,6.',
            'tan B = AC/AB = 3/4 = 0,75.'
          ]),
          isFalse);
      expect(
          isChain('Sur 12 élèves, 3 sont absents.', [
            'Présents en dix jours : 12 × 10 − 30 = 90.',
            'Part : 90 ÷ 120 = 0,75.',
            'Donc 75 % des élèves sont là.'
          ]),
          isTrue);
      expect(isChain('', ['Le port est construit.', 'La pluie est naturelle.']),
          isFalse);
    });

    test('Quiz et duel : longueur, niveaux, réserve, équité', () {
      for (int seed = 0; seed < 200; seed++) {
        final (quiz, spare) = dealQuiz(Random(seed), pack.asks);
        final length = quizLength(pack.asks.length);
        expect(quiz, hasLength(length));
        expect(quiz.toSet(), hasLength(length));
        expect(spare, hasLength(pack.asks.length - length));
        final (small, extra) =
            dealQuiz(Random(seed), pack.asks.take(quizLeast).toList());
        expect([small.length, extra.length], [9, 1]);
        final levels = quiz.map((a) => a.level).toList();
        expect(levels, List.of(levels)..sort());
        final (duel, _) = dealDuel(Random(seed), pack.choices, 6);
        expect(duel.toSet(), hasLength(12));
        final gaps = [
          for (int i = 0; i < 12; i += 2)
            if (duel[i].level != duel[i + 1].level) i
        ];
        expect(gaps.length, lessThanOrEqualTo(1));
      }
    });

    test('Livres et ateliers embarqués : toute question se corrige', () {
      final rows = (jsonDecode(
                  File('assets/workshops.json').readAsStringSync())['lessons']
              as List)
          .cast<Row>();
      for (final f in Directory('assets/livres').listSync().whereType<File>()) {
        if (!f.path.endsWith('.json')) continue;
        final b = Book.parse(f.readAsStringSync());
        final series = b.level == 'BEPC'
            ? {''}
            : {for (final c in b.chapters) ...c.series};
        for (final s in series) {
          final p = BookPack(b, s, null, rows);
          expect(p.asks, isNotEmpty);
          for (final a in p.asks) {
            expect(a.note, isNotEmpty, reason: a.question);
            a.typed
                ? expect(acceptsAnswer(a.answer, a.answer), isTrue)
                : expect(a.options, contains(a.answer));
            expect(a.question, isNot(startsWith('En gardant ces')));
            expect(a.question, isNot(startsWith('Si AC')));
          }
          expect(p.terms.map((t) => t.word.toLowerCase()).toSet(),
              hasLength(p.terms.length));
          for (final r in p.recipes) {
            expect(r.steps.length, inInclusiveRange(3, 7));
          }
        }
      }
    });
  });

  group('Parties', () {
    late http.Client previous;
    late List<Row> posted;
    setUpAll(() async {
      final fonts = FontLoader('Roboto')
        ..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await Future.wait([fonts.load(), icons.load(), loadLibrary()]);
    });
    setUp(() {
      previous = account.client;
      posted = [];
      SharedPreferences.setMockInitialValues({});
      account.client = MockClient((req) async {
        http.Response json(Object data) =>
            http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
        if (req.url.path == '/api/accounts') {
          return json({'id': 'eleve', 'alias': 'test', 'token': 'jeton'});
        }
        final body = jsonDecode(utf8.decode(req.bodyBytes)) as Row;
        if (body['action'] == 'result') posted.add(body);
        return json({'exam': 'BEPC', 'series': '', 'results': []});
      });
    });
    tearDown(() {
      account.client = previous;
    });

    Future<void> settle(WidgetTester t) async {
      for (int i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(t.takeException(), isNull);
    }

    Future<void> show(WidgetTester t, Widget page,
        {Size size = const Size(375, 812),
        double scale = 1,
        bool still = false}) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      // Sans remise à zéro, une pause survivrait au test suivant.
      addTearDown(() =>
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
      if (offline) {
        await study.select('BEPC', '');
      } else if (account.id == null) {
        await account.login('test', 'synthétique');
        await study.load();
      }
      await t.pumpWidget(MaterialApp(
          key: UniqueKey(),
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(scale),
                  disableAnimations: still),
              child: child!),
          home: Builder(
              builder: (context) => Scaffold(
                  body: Center(
                      child: TextButton(
                          onPressed: () => Navigator.push(context,
                              MaterialPageRoute<void>(builder: (_) => page)),
                          child: const Text('Ouvrir')))))));
      await t.tap(find.text('Ouvrir'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }

    Future<void> close(WidgetTester t) async {
      await t.pumpWidget(const SizedBox.shrink());
      if (!offline) await account.logout();
      study.clear();
    }

    Future<void> tap(WidgetTester t, Finder f) async {
      await t.ensureVisible(f);
      await t.pump();
      await t.tap(f);
      await settle(t);
    }

    Future<void> press(WidgetTester t, String label) =>
        tap(t, find.text(label).last);
    dynamic state<G extends Widget>(WidgetTester t) => t.state(find.byType(G));

    Future<void> away(WidgetTester t) async {
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed
      ]) {
        t.binding.handleAppLifecycleStateChanged(s);
        await t.pump(const Duration(seconds: 5));
      }
    }

    /// Répond à la question affichée, au clavier ou au doigt.
    Future<void> reply(WidgetTester t, dynamic s, bool ok) async {
      final Ask a = s.ask;
      if (a.typed) {
        await t.enterText(find.byType(TextField), ok ? a.answer : '0,5');
        await press(t, 'Valider ma réponse');
      } else {
        final String o =
            ok ? a.answer : a.options.firstWhere((o) => o != a.answer);
        await tap(t, find.byKey(ValueKey('reponse-$o')));
      }
    }

    Future<void> until(WidgetTester t, Finder f, {int seconds = 200}) async {
      for (int i = 0; i < seconds * 2 && f.evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 500));
      }
      expect(f, findsOneWidget);
      expect(t.takeException(), isNull);
    }

    testWidgets('Course : séries, explication, fin du temps, un seul score',
        (t) async {
      await show(t, SprintGame(pack: pack, random: Random(1)));
      await press(t, 'Commencer');
      final dynamic s = state<SprintGame>(t);
      for (int i = 0; i < 4; i++) {
        await reply(t, s, true);
      }
      // 10 + 10 + 20 + 20.
      expect(s.points, 60);
      expect(s.streak, 4);
      final Ask missed = s.ask;
      await reply(t, s, false);
      expect(find.text(missed.note), findsOneWidget);
      final int frozen = s.leftMs;
      await t.pump(const Duration(seconds: 20));
      expect(s.leftMs, frozen);
      await press(t, 'Reprendre la course');
      expect(s.streak, 0);
      await until(t, find.text('À revoir dans ton livre'));
      await t.pump(const Duration(seconds: 200));
      expect(posted, hasLength(offline ? 0 : 1));
      if (!offline) {
        expect(posted.single, {
          'action': 'result',
          'kind': 'Jeux',
          'subject': 'Mathématiques',
          'score': 4,
          'total': 5
        });
        expect(find.text('Nouveau record : 60 points'), findsOneWidget);
      }
      await press(t, 'Revoir ce chapitre');
      expect(find.byType(ChapterRecap), findsOneWidget);
      expect(
          find.descendant(
              of: find.byType(ChapterRecap),
              matching: find.text(missed.origin.chapter!.title)),
          findsOneWidget);
      await close(t);
    });

    testWidgets('Pause : question cachée, remplacée une fois, puis perdue',
        (t) async {
      await show(t, GrandQuiz(pack: pack, random: Random(3)));
      await press(t, 'Commencer');
      final dynamic s = state<GrandQuiz>(t);
      final Ask first = s.ask;
      await t.pump(const Duration(seconds: 10));
      await away(t);
      expect(find.text('Partie en pause'), findsOneWidget);
      expect(find.text(first.question), findsNothing);
      expect(find.textContaining('est remplacée'), findsOneWidget);
      await press(t, 'Reprendre la partie');
      expect(identical(s.ask, first), isFalse);
      expect((s.ask as Ask).level, first.level);
      expect(s.given, isEmpty);
      // Quitter puis revenir vaut une pause.
      final Ask second = s.ask;
      await t.tap(find.byType(BackButton));
      await settle(t);
      expect(find.text(second.question), findsNothing);
      await press(t, 'Continuer à jouer');
      expect(find.textContaining('sans réponse'), findsOneWidget);
      await press(t, 'Reprendre la partie');
      expect(s.given, [null]);
      expect(find.text(second.note), findsOneWidget);
      // Pendant une correction, une pause ne coûte rien.
      await away(t);
      expect(s.given, [null]);
      await press(t, 'Reprendre la partie');
      await press(t, 'Continuer');
      expect(s.given, [null]);
      expect(s.leftMs, greaterThan(28000));
      await close(t);
    });

    testWidgets('Quiz : jokers, paliers, temps par question, score unique',
        (t) async {
      await show(t, GrandQuiz(pack: pack, random: Random(5)));
      await press(t, 'Commencer');
      final dynamic s = state<GrandQuiz>(t);
      bool half = false, hint = false;
      for (int i = 0; i < quizLength(pack.asks.length); i++) {
        Ask a = s.ask;
        if (i == 0) {
          await press(t, 'Passer');
          expect(identical(s.ask, a), isFalse);
          expect(s.given, isEmpty);
          expect(find.text('Passer · utilisé'), findsOneWidget);
          a = s.ask;
        }
        if (!half && a.options.length > 2) {
          half = true;
          await press(t, '50/50');
          expect(
              a.options.where((o) =>
                  find.byKey(ValueKey('reponse-$o')).evaluate().isNotEmpty),
              hasLength(2));
          expect(find.byKey(ValueKey('reponse-${a.answer}')), findsOneWidget);
        }
        if (!hint && a.hint.isNotEmpty) {
          hint = true;
          await press(t, 'Indice');
          expect(find.text(a.hint), findsOneWidget);
        }
        if (i == 1) {
          await until(t, find.text('Pas de réponse à temps'), seconds: 31);
        } else {
          await reply(t, s, i < 5 || i > 7);
        }
        expect(find.text(a.note), findsOneWidget);
        await press(
            t,
            i == quizLength(pack.asks.length) - 1
                ? 'Voir mon bilan'
                : 'Continuer');
        if (i == 4) expect(find.text('Palier 1 franchi !'), findsOneWidget);
        if (i == 9) expect(find.text('Palier 2 à reprendre'), findsOneWidget);
        if (i == 4 || i == 9) await press(t, 'Continuer le quiz');
      }
      expect(half && hint, isTrue);
      expect(find.text('11 / 15'), findsOneWidget);
      expect(find.textContaining('Paliers franchis : 2 sur 3'), findsOneWidget);
      if (!offline) {
        expect(posted, hasLength(1));
        expect([posted.single['score'], posted.single['total']], [11, 15]);
      }
      await close(t);
    });

    testWidgets('Quiz court : la règle annonce neuf questions, pluriel accordé',
        (t) async {
      final small = BookPack(
          make([chapter('court', 'Chapitre court', exercises: 12)]), '', null);
      expect(small.asks, hasLength(12));
      await show(t, GrandQuiz(pack: small, random: Random(5)));
      expect(find.textContaining('Neuf questions'), findsOneWidget);
      expect(find.textContaining('Quinze questions'), findsNothing);
      await press(t, 'Commencer');
      final dynamic s = state<GrandQuiz>(t);
      expect(s.asks, hasLength(9));
      for (int i = 0; i < 3; i++) {
        await reply(t, s, true);
        await press(t, 'Continuer');
      }
      expect(find.textContaining('3 bonnes réponses sur 3'), findsOneWidget);
      await close(t);
    });

    testWidgets('Une réponse tapée avec l’unité demandée est exacte',
        (t) async {
      final small = BookPack(
          make([
            chapter('court', 'Chapitre court')
              ..['exercices'] = [
                for (int i = 0; i < 10; i++)
                  {
                    'id': 'u$i',
                    'niveau': i % 3 + 1,
                    'kind': 'gap',
                    'points': 1,
                    'text': 'Exercice $i : combien mesure MN en cm ?',
                    'answer': '1$i',
                    'feedback': 'On mesure.'
                  }
              ]
          ]),
          '',
          null);
      await show(t, GrandQuiz(pack: small, random: Random(5)));
      await press(t, 'Commencer');
      final dynamic s = state<GrandQuiz>(t);
      await t.enterText(find.byType(TextField), '${s.ask.answer} cm');
      await press(t, 'Valider ma réponse');
      expect(find.text('Exact !'), findsOneWidget);
      await press(t, 'Continuer');
      await t.enterText(find.byType(TextField), '${s.ask.answer} m');
      await press(t, 'Valider ma réponse');
      expect(find.text('Exact !'), findsNothing);
      await close(t);
    });

    testWidgets('Le bon mot : erreur expliquée, intrus, clavier, bilan',
        (t) async {
      final small = BookPack(book, '', book.chapters.first);
      await show(t, TermGame(pack: small, random: Random(2)));
      await press(t, 'Commencer');
      final dynamic s = state<TermGame>(t);
      expect(s.words, hasLength(4));
      expect(s.meanings, hasLength(5));
      final Term w = s.words.first;
      final Term bad =
          (s.meanings as List<Term>).firstWhere((m) => !identical(m, w));
      await t.tap(find.text(w.word));
      await t.pump();
      await tap(t, find.text(bad.meaning));
      expect(find.text('Ce n’est pas la bonne définition'), findsOneWidget);
      expect(find.text(w.meaning), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(t);
      while (find.text('Sans faute !').evaluate().isEmpty &&
          (s.words as List).isNotEmpty) {
        final int d = (s.meanings as List).indexOf(s.words.first);
        await t.sendKeyEvent(LogicalKeyboardKey.digit1, character: '1');
        await t.sendKeyEvent(
            [
              LogicalKeyboardKey.keyA,
              LogicalKeyboardKey.keyB,
              LogicalKeyboardKey.keyC,
              LogicalKeyboardKey.keyD,
              LogicalKeyboardKey.keyE
            ][d],
            character: 'abcde'[d]);
        await settle(t);
      }
      expect(find.text('4 / 5'), findsOneWidget);
      expect(find.text('Premier chapitre'), findsWidgets);
      if (!offline) expect(posted, hasLength(1));
      await close(t);
    });

    testWidgets('Le bon mot : quatre mots suffisent, avec un intrus',
        (t) async {
      final b = make([chapter('un', 'Seul', words: 4)]);
      await show(t, TermGame(pack: BookPack(b, '', null), random: Random(1)));
      await press(t, 'Commencer');
      final dynamic s = state<TermGame>(t);
      for (final left in [3, 1]) {
        expect(s.words, hasLength(left));
        expect(s.meanings, hasLength(4));
        for (final Term w in List.of(s.words as List<Term>)) {
          s.pick(word: w, meaning: w);
        }
        await settle(t);
      }
      expect(find.text('Sans faute !'), findsOneWidget);
      await close(t);
    });

    testWidgets('Méthode : flèches, solution au bout du temps, premier essai',
        (t) async {
      await show(t, MethodGame(pack: pack, random: Random(4)));
      await press(t, 'Commencer');
      final dynamic s = state<MethodGame>(t);
      final view = find.byType(CustomScrollView);
      Future<void> reach(Finder f) async {
        for (int i = 0; i < 8 && f.evaluate().isEmpty; i++) {
          await t.drag(view, const Offset(0, -200), warnIfMissed: false);
          await t.pump();
        }
        await tap(t, f);
      }

      for (int k = 0; k < 4; k++) {
        if (k == 1) {
          await until(t, find.text('Voici le bon ordre.'), seconds: 91);
        } else {
          final List<OrderItem> goal = s.round.items;
          for (int i = 0; i < goal.length; i++) {
            while ((s.items as List).indexOf(goal[i]) > i) {
              s.move(s.items.indexOf(goal[i]), s.items.indexOf(goal[i]) - 1);
              await t.pump();
            }
          }
          await reach(find.text('Vérifier l’ordre'));
          expect(find.text('Ordre exact du premier coup !'), findsOneWidget);
        }
        final next = find.text(k == 3 ? 'Voir mon bilan' : 'Manche suivante');
        expect(next, findsOneWidget);
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await settle(t);
      }
      expect(find.text('3 / 4'), findsOneWidget);
      expect(find.text('À revoir dans ton livre'), findsOneWidget);
      if (!offline) expect(posted.single['score'], 3);
      await close(t);
    });

    testWidgets('Duel : tours, noms jamais gardés, score du joueur 1',
        (t) async {
      final semantics = t.ensureSemantics();
      await show(t, DuelGame(pack: pack, random: Random(6)));
      await t.enterText(find.byType(TextField).first, 'Awa');
      await settle(t);
      await press(t, 'Commencer');
      final dynamic s = state<DuelGame>(t);
      expect(find.text('Au tour de Awa'), findsOneWidget);
      // Le temps ne court pas pendant le passage de l’appareil.
      final int before = s.leftMs;
      await t.pump(const Duration(seconds: 60));
      expect(s.leftMs, before);
      final int n = s.asks.length;
      expect(n, 12);
      for (int i = 0; i < n; i++) {
        expect(find.text((s.ask as Ask).question), findsNothing);
        await press(t, 'Afficher ma question');
        await reply(t, s, i.isEven || i == 1);
        await press(t, i == n - 1 ? 'Voir le résultat' : 'Passer la main');
      }
      expect(find.text('Awa gagne, 6 à 1 !'), findsOneWidget);
      if (!offline) {
        expect(posted, hasLength(1));
        expect([posted.single['score'], posted.single['total']], [6, 6]);
        expect(jsonEncode(posted), isNot(contains('Awa')));
      }
      final store = await SharedPreferences.getInstance();
      for (final k in store.getKeys()) {
        expect('$k ${store.get(k)}', isNot(contains('Awa')));
      }
      semantics.dispose();
      await close(t);
    });

    testWidgets('Sans chronomètre : ni décompte ni pause', (t) async {
      await show(t, GrandQuiz(pack: pack, random: Random(7)));
      await press(t, 'Jouer contre la montre');
      expect(find.text('Sans limite de temps.'), findsOneWidget);
      await press(t, 'Commencer');
      final dynamic s = state<GrandQuiz>(t);
      await t.pump(const Duration(minutes: 10));
      await away(t);
      expect(find.text('Partie en pause'), findsNothing);
      expect(s.given, isEmpty);
      expect(find.byTooltip('Mettre en pause'), findsNothing);
      await close(t);
    });

    testWidgets('Clavier : lettres, V et F, Entrée', (t) async {
      await show(t, SprintGame(pack: pack, random: Random(9)));
      await press(t, 'Commencer');
      final dynamic s = state<SprintGame>(t);
      for (int i = 0; i < 6; i++) {
        final Ask a = s.ask;
        final bool truth = a.options.first == 'Vrai';
        final c = truth
            ? (a.answer == 'Vrai' ? 'v' : 'f')
            : 'abcde'[(s.order as List).indexOf(a.answer)];
        await t.sendKeyEvent(LogicalKeyboardKey(c.codeUnitAt(0)), character: c);
        await settle(t);
        expect(s.streak, i + 1);
      }
      await close(t);
    });

    testWidgets('Records : seulement avec le consentement', (t) async {
      final slot = BookRecords.slot('course', pack, true);
      if (offline) {
        expect(await BookRecords.submit(slot, 50), isNull);
        expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
        SharedPreferences.setMockInitialValues({
          'student.v2.guest': '{"flags":["rememberGuest"]}',
        });
      } else {
        expect(await BookRecords.submit(slot, 50), isNull);
        expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
        await account.login('test', 'synthétique');
      }
      expect(await BookRecords.submit(slot, 50), 0);
      expect(await BookRecords.submit(slot, 40), 50);
      expect((await BookRecords.all())[slot], 50);
      final key = (await SharedPreferences.getInstance())
          .getKeys()
          .singleWhere((k) => k.endsWith('/jeux-livres'));
      // Même préfixe que les données effacées depuis le profil.
      expect(key, startsWith(offline ? '$endpoint/' : 'eleve/'));
      await close(t);
    });

    testWidgets('Choix : nombres réels, jeu expliqué, livre entier', (t) async {
      final chosen = book.chapters.last;
      await show(t,
          public.BookGames(books: [book], level: 'BEPC', chapter: chosen.id));
      final short = BookPack(book, '', chosen);
      expect(
          find.text(
              'Il faut $quizLeast questions corrigées. Ce chapitre en a ${short.asks.length}.'),
          findsOneWidget);
      expect(find.text('3 méthodes disponibles'), findsOneWidget);
      await tap(t, find.text('Le Grand Quiz'));
      expect(find.byType(GrandQuiz), findsNothing);
      await tap(t, find.text('Choisir tout le livre').first);
      expect(find.textContaining('Il faut'), findsNothing);
      expect(find.text('${pack.asks.length} questions corrigées disponibles'),
          findsOneWidget);
      for (final (name, type) in [
        ('Course contre la montre', SprintGame),
        ('Le bon mot', TermGame),
        ('La méthode en ordre', MethodGame),
        ('Le Grand Quiz', GrandQuiz),
        ('Duel', DuelGame)
      ]) {
        await tap(t, find.text(name));
        await t.pumpAndSettle();
        expect(find.byType(type), findsOneWidget);
        await t.pageBack();
        await t.pumpAndSettle();
      }
      await show(t, const public.BookGames(books: [], level: 'BEPC'));
      expect(find.text('Aucun livre pour ce parcours'), findsOneWidget);
      await close(t);
    });

    testWidgets('Salle de jeux : la carte suit les livres du niveau',
        (t) async {
      await show(t, const GamesHub(rows: [], subject: 'Mathématiques'));
      await t.runAsync(loadLibrary);
      await settle(t);
      await tap(t, find.text('Jouer avec les livres'));
      await t.pumpAndSettle();
      expect(find.byType(public.BookGames), findsOneWidget);
      await close(t);
      study.exam = 'BREVET';
      await t.pumpWidget(const MaterialApp(
          home: GamesHub(rows: [], subject: 'Mathématiques')));
      await t.runAsync(loadLibrary);
      await settle(t);
      expect(find.text('Jouer avec les livres'), findsNothing);
      await close(t);
    });

    testWidgets('Changement de parcours : la partie s’arrête sans score',
        (t) async {
      await show(t, GrandQuiz(pack: pack, random: Random(1)));
      await press(t, 'Commencer');
      study.clear();
      await settle(t);
      expect(find.text('Session terminée'), findsOneWidget);
      await t.pump(const Duration(minutes: 5));
      expect(posted, isEmpty);
      await close(t);
    });

    for (final (size, scale, still) in [
      (const Size(320, 568), 1.6, true),
      (const Size(375, 812), 1.0, false),
      (const Size(1280, 800), 1.0, false)
    ]) {
      testWidgets('Aucun débordement · ${size.width.toInt()} px, texte x$scale',
          (t) async {
        final semantics = t.ensureSemantics();
        Future<void> open(Widget page) =>
            show(t, page, size: size, scale: scale, still: still);
        Future<void> targets() async {
          await expectLater(t, meetsGuideline(androidTapTargetGuideline));
          await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        }

        final books = [
          book,
          make([chapter('svt', 'Un seul chapitre', exercises: 3)],
              subject: 'Sciences de la Vie et de la Terre')
        ];
        await open(public.BookGames(
            books: books, level: 'BEPC', chapter: book.chapters.last.id));
        await targets();
        await tap(t, find.text(book.chapters.last.title).first);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);

        final r = Random(11);
        await open(SprintGame(pack: pack, random: r));
        await press(t, 'Commencer');
        await targets();
        dynamic s = state<SprintGame>(t);
        await reply(t, s, true);
        await reply(t, s, false);
        await targets();
        await press(t, 'Reprendre la course');
        await press(t, 'Terminer la partie');
        await targets();
        await press(t, 'Revoir ce chapitre');
        await targets();

        await open(GrandQuiz(pack: pack, random: r));
        await press(t, 'Commencer');
        s = state<GrandQuiz>(t);
        for (int i = 0; i < quizLength(pack.asks.length); i++) {
          if (i < 3) await targets();
          await reply(t, s, i.isEven);
          await press(
              t,
              i == quizLength(pack.asks.length) - 1
                  ? 'Voir mon bilan'
                  : 'Continuer');
          if (i == 4 || i == 9) await press(t, 'Continuer le quiz');
        }

        await open(TermGame(pack: pack, random: r));
        await press(t, 'Commencer');
        await targets();
        await t.pump(const Duration(seconds: 1));
        await away(t);
        await targets();
        await press(t, 'Reprendre la partie');
        await until(t, find.text('Aucune réponse donnée'));

        await open(MethodGame(pack: pack, random: r));
        await press(t, 'Commencer');
        await targets();
        s = state<MethodGame>(t);
        for (int i = 0; i < 4; i++) {
          s.verify(reveal: true);
          await settle(t);
          await targets();
          await tap(
              t, find.text(i == 3 ? 'Voir mon bilan' : 'Manche suivante'));
        }

        await open(DuelGame(pack: pack, random: r));
        await t.enterText(find.byType(TextField).first, 'Marie-Emmanuelle');
        await settle(t);
        await press(t, 'Commencer');
        await targets();
        s = state<DuelGame>(t);
        final int n = s.asks.length;
        for (int i = 0; i < n; i++) {
          await press(t, 'Afficher ma question');
          await reply(t, s, i.isOdd);
          await press(t, i == n - 1 ? 'Voir le résultat' : 'Passer la main');
        }
        await targets();
        semantics.dispose();
        await close(t);
      });
    }
  });
}
