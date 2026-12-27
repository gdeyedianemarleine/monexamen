import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/api_config.dart';
import 'package:mission_reader/campus.dart';
import 'package:mission_reader/games.dart';
import 'package:mission_reader/lab3d.dart';
import 'package:mission_reader/practice.dart';
import 'package:mission_reader/study.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef Row = Map<String, dynamic>;

/// Évaluateur indépendant du générateur : il relit le texte affiché.
class Reader {
  Reader(String text) : s = _prepare(text);
  final String s;
  int i = 0;
  static const _up = '⁰¹²³⁴⁵⁶⁷⁸⁹';

  static String _prepare(String text) => text
      .replaceAllMapped(
          RegExp(r'^(\d+) (augmenté|diminué) de (\d+) %$'),
          (m) =>
              '${m[1]} ${m[2] == 'augmenté' ? '+' : '−'} ${m[1]} × ${m[3]} ÷ 100')
      .replaceAllMapped(
          RegExp(r'(\d+) % de (\d+)'), (m) => '${m[1]} × ${m[2]} ÷ 100')
      .replaceAll(' ', '');

  static Ratio read(String text) {
    final reader = Reader(text), value = reader.sum();
    if (reader.i != reader.s.length) {
      throw FormatException('Reste illisible', text, reader.i);
    }
    return value;
  }

  bool take(String c) {
    if (i < s.length && s[i] == c) {
      i++;
      return true;
    }
    return false;
  }

  Ratio sum() {
    var v = product();
    while (true) {
      if (take('+')) {
        v = v + product();
      } else if (take('−')) {
        v = v - product();
      } else {
        return v;
      }
    }
  }

  Ratio product() {
    var v = signed();
    while (true) {
      if (take('×')) {
        v = v * signed();
      } else if (take('÷')) {
        v = v / signed();
      } else {
        return v;
      }
    }
  }

  Ratio signed() => take('−') ? -signed() : power();

  Ratio power() {
    Ratio v;
    if (take('(')) {
      v = sum();
      expect(take(')'), isTrue, reason: s);
    } else {
      v = number();
      if (take('/')) v = v / number();
    }
    final negative = take('⁻');
    var e = '';
    while (i < s.length && _up.contains(s[i])) {
      e += '${_up.indexOf(s[i++])}';
    }
    if (e.isEmpty) return v;
    var p = Ratio(1);
    for (int k = 0; k < int.parse(e); k++) {
      p = p * v;
    }
    return negative ? Ratio(1) / p : p;
  }

  Ratio number() {
    final m = RegExp(r'^(\d+)(?:,(\d))?').firstMatch(s.substring(i));
    if (m == null) throw FormatException('Nombre attendu', s, i);
    i += m[0]!.length;
    final whole = Ratio(int.parse(m[1]!));
    return m[2] == null ? whole : whole + Ratio(int.parse(m[2]!), 10);
  }
}

void holds(String equality, {int? x}) {
  final sides = equality.split(' = ');
  expect(sides.length, 2, reason: equality);
  final values = [
    for (final side in sides)
      Reader.read(x == null
          ? side
          : side.replaceAllMapped(
              RegExp(r'(\d*)x'),
              (m) =>
                  '${m[1]!.isEmpty ? '' : '${m[1]}×'}(${x < 0 ? '−' : ''}${x.abs()})'))
  ];
  expect(values[0], values[1], reason: '$equality (x = $x)');
}

Row block(String type, String text, Object answer, [List<String>? options]) => {
      'type': type,
      'data': {
        'text': text,
        'answer': answer,
        'feedback': 'Rappel : $text',
        if (options != null) 'options': options
      }
    };

Row lesson(String subject, List<Row> blocks, {String id = 'l1'}) => {
      'id': id,
      'content': {
        'title': 'Leçon de $subject',
        'subject': subject,
        'skill': 'Réviser',
        'level': 'BEPC',
        'blocks': blocks
      }
    };

final science = lesson('Sciences de la Vie et de la Terre', [
  for (final (q, a) in [
    ('Quel vaisseau quitte le ventricule gauche ?', 'aorte'),
    ('Quel organe filtre le sang ?', 'rein'),
    ('Quelle cellule transmet l’influx nerveux ?', 'neurone'),
    ('Quel mot désigne un cœur qui bat trop vite ?', 'tachycardie'),
    ('Comment nomme-t-on un ovule fécondé ?', 'zygote'),
    ('Quel organe reçoit la lumière ?', 'œil'),
  ])
    block('gap', q, a),
  for (final (q, right, bad) in [
    ('Où se forme l’urine ?', 'Dans le rein', 'Dans le foie'),
    ('Quel gaz rejette la respiration ?', 'Le dioxyde de carbone', 'L’azote'),
    ('Quel organe produit la bile ?', 'Le foie', 'La rate'),
    ('Où naît le globule rouge ?', 'Dans la moelle osseuse', 'Dans le cœur'),
    ('Quel sucre circule dans le sang ?', 'Le glucose', 'L’amidon'),
  ])
    block('choice', q, 1, [bad, right]),
]);

/// Leçon du catalogue connecté, avec les caractères qui gênaient la recherche.
final _campusLessons = [
  {
    'schema': 1,
    'title': 'D’où vient le goût ? Sur l’œuvre du mur',
    'subject': 'Français',
    'skill': 'Lire une demi-droite',
    'level': 'BEPC',
    'blocks': [
      {
        ...block(
            'choice', 'Quel mot désigne un tableau ?', 0, ['Œuvre', 'Mur']),
        'schema': 1,
        'id': 'q1',
        'settings': <String, dynamic>{}
      }
    ]
  }
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Exactitude', () {
    test('Calcul éclair : 24 000 calculs relus par un évaluateur séparé', () {
      final r = Random(2026);
      for (int level = 1; level <= calcLevels; level++) {
        final kinds = <String>{};
        for (int k = 0; k < 4000; k++) {
          final c = drawCalc(r, level);
          expect(Reader.read(c.prompt), c.value, reason: c.prompt);
          expect(Reader.read('${c.value}'), c.value, reason: '${c.value}');
          expect(c.options.toSet(), hasLength(4), reason: c.prompt);
          expect(c.options.map((o) => '$o').toSet(), hasLength(4));
          expect(c.options.where((o) => o == c.value), hasLength(1));
          expect(c.steps, isNotEmpty);
          expect(c.rule, endsWith('.'));
          c.steps.forEach(holds);
          expect(Reader.read(c.steps.last.split(' = ').last), c.value,
              reason: '${c.prompt} ${c.steps}');
          kinds.add(c.rule.replaceAll(RegExp(r'\d+'), ''));
        }
        expect(kinds.length, greaterThanOrEqualTo(3), reason: 'niveau $level');
      }
      expect(calcRange('BEPC'), (1, 5));
      expect(calcRange('BAC'), (2, 6));
    });

    test('L’ordre juste : 12 000 manches triées et sans ambiguïté', () {
      final r = Random(7);
      for (final exam in ['BEPC', 'BAC']) {
        for (final theme in OrderTheme.values) {
          for (int k = 0; k < 2000; k++) {
            final round = drawOrder(r, theme, exam, k);
            final items = round.items;
            expect(items.length, greaterThanOrEqualTo(4));
            expect(items.map((e) => e.label).toSet(), hasLength(items.length));
            expect(items.map((e) => e.rank).toSet(), hasLength(items.length));
            final signs = {
              for (int i = 1; i < items.length; i++)
                items[i].rank.compareTo(items[i - 1].rank).sign
            };
            expect(signs, {round.instruction.contains('décroissant') ? -1 : 1});
            if (theme == OrderTheme.numbers) {
              for (final e in items) {
                expect(Reader.read(e.label), e.rank, reason: e.label);
                if (e.detail.isNotEmpty) holds(e.detail);
              }
            }
            if (theme == OrderTheme.equations) {
              final x = int.parse(
                  items.last.label.split(' = ').last.replaceAll('−', '-'));
              for (final e in items) {
                holds(e.label, x: x);
              }
            }
          }
        }
      }
    });

    test('Chronologie : chaque date figure dans le cours embarqué', () {
      final lines = File('../content/histoire.tsv').readAsLinesSync();
      const proof = {
        1893: 'colonie en 1893',
        1939: 'Pologne en septembre 1939',
        1945: 'entre en vigueur en 1945',
        1946: '1946 abolit le travail forcé',
        1958: '1958',
        1960: '1960',
        1963: 'naît en 1963 à Addis-Abeba',
        2002: '2002',
        1949: 'OTAN apparaît en 1949',
        1954: 'débute en novembre 1954',
        1955: 'Varsovie en 1955',
        1956: 'loi-cadre de 1956',
        1962: 'Évian de mars 1962',
        1975: 'Lagos en 1975',
        1991: 'URSS en 1991',
        2000: 'Cotonou en 2000',
      };
      expect(historyEvents.map((e) => e.year).toSet(),
          hasLength(historyEvents.length));
      for (final e in historyEvents) {
        expect(lines.any((l) => l.contains(proof[e.year]!)), isTrue,
            reason: '${e.year} ${e.label}');
      }
      for (final exam in ['BEPC', 'BAC']) {
        expect(historyEvents.where((e) => e.exam.isEmpty || e.exam == exam),
            hasLength(greaterThan(6)));
      }
    });

    test('La balance : toute équation reste vraie et se résout', () {
      final r = Random(5);
      for (int k = 0; k < 3000; k++) {
        var s = Scale.draw(r, k % 4);
        final x = s.solution;
        expect(x, inInclusiveRange(2, 6));
        int moves = 0;
        while (!s.solved) {
          holds('$s', x: x);
          expect(s.a * x + s.b, s.c * x + s.d);
          final next = s.takeBox() ?? s.takeUnits(1) ?? s.share();
          expect(next, isNotNull, reason: '$s');
          s = next!;
          expect(++moves, lessThan(20));
        }
        expect('$s', 'x = $x');
      }
      const s = Scale(3, 1, 0, 7);
      expect(s.takeBox(), isNull);
      expect(s.takeUnits(5), isNull);
      expect(s.share(), isNull);
    });

    test('Les banques du catalogue respectent leurs règles', () {
      final rows = [
        for (final d
            in jsonDecode(File('assets/lessons.json').readAsStringSync()))
          <String, dynamic>{'content': d}
      ];
      final truth = <(String, String), String>{};
      for (final row in rows) {
        for (final b in row['content']['blocks'] as List) {
          if (b['type'] == 'choice') {
            truth[(row['content']['subject'], b['data']['text'])] =
                b['data']['options'][b['data']['answer']];
          }
        }
      }
      final r = Random(3);
      final claims = claimBank(rows);
      expect(claims.length, greaterThan(8));
      int yes = 0, no = 0;
      for (final MapEntry(key: subject, value: bank) in claims.entries) {
        for (int k = 0; k < 40; k++) {
          final round = drawClaims(r, bank);
          expect(round.length, inInclusiveRange(claimLeast, 10));
          expect(
              round.map((c) => c.fact.shape).toSet(), hasLength(round.length));
          for (final c in round) {
            final right = truth[(subject, c.fact.question)];
            expect(c.fact.answer, right);
            expect(c.truth, c.proposal == right);
            c.truth ? yes++ : no++;
          }
        }
      }
      expect(yes / (yes + no), inInclusiveRange(.45, .55));
      for (final bank in memoryBank(rows).values) {
        expect(bank.length, greaterThanOrEqualTo(memoryLeast));
        for (final f in bank) {
          expect(f.question.length, lessThanOrEqualTo(80));
          expect(f.answer.length, lessThanOrEqualTo(40));
        }
      }
      for (final f in wordBank(rows).values.expand((e) => e)) {
        expect(letters(f.answer).length, inInclusiveRange(3, 16));
        expect(f.answer, isNot(matches(RegExp(r'\d'))));
      }
      expect(wordBank(rows), isNotEmpty);
    });

    test('Formulations écartées : négation, nuance, document absent', () {
      Fact f(String q, [List<String> o = const ['Le foie', 'Le rein']]) =>
          Fact('S', 'L', q, o.first, '', o);
      expect(suitsClaim(f('Quel organe produit la bile ?')), isTrue);
      for (final q in [
        'Quel organe ne produit pas la bile ?',
        'Quel organe n’est jamais touché ?',
        'Tous ces organes digèrent, sauf lequel ?',
        'Quel est le meilleur organe ?',
        'Quelle réponse est la plus juste ?',
        'Quel organe est visible sur le schéma ?',
        'Que montre cette courbe ?',
        'Which organ is not here?',
      ]) {
        expect(suitsClaim(f(q)), isFalse, reason: q);
      }
      expect(suitsClaim(f('Est-ce un organe ?', ['Oui', 'Non'])), isFalse);
      expect(suitsClaim(f('Quels organes ?', ['Les deux', 'Un'])), isFalse);
      expect(
          needsContext('Quel travail fournit le poids ?', '−4550 J'), isTrue);
      expect(needsContext('Que vaut 2 + 2 ?', '4'), isFalse);
    });

    test('Mots : accents, ligatures et réponses déjà données', () {
      expect(letters('Élève'), 'eleve');
      expect(letters('œil'), 'oeil');
      expect(letters('cessez-le-feu'), 'cessezlefeu');
      final bank = wordBank([
        lesson('S', [
          block('gap', 'Complète avec le verbe chanter.', 'chanter'),
          block('gap', 'Combien ?', '12'),
          block('gap', 'Quel organe filtre le sang ?', 'rein'),
          block('gap', 'Quel organe voit ?', 'œil'),
          block('gap', 'Quel organe bat ?', 'cœur'),
        ])
      ]);
      expect(bank['S']!.map((f) => f.answer), ['rein', 'œil', 'cœur']);
    });
  });

  group('Parties', () {
    late http.Client previous;
    late List<Row> posted;
    late int code;
    late String series;
    setUpAll(() async {
      final fonts = FontLoader('Roboto')
        ..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
      final math = FontLoader('DejaVu')
        ..addFont(rootBundle.load('assets/fonts/DejaVuSans.ttf'));
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await Future.wait([fonts.load(), math.load(), icons.load()]);
    });
    setUp(() {
      previous = account.client;
      posted = [];
      code = 200;
      series = '';
      SharedPreferences.setMockInitialValues({});
      account.client = MockClient((req) async {
        http.Response json(Object data, [int status = 200]) =>
            http.Response.bytes(utf8.encode(jsonEncode(data)), status);
        if (req.url.path == '/api/accounts') {
          return json({'id': 'eleve', 'alias': 'test', 'token': 'jeton'});
        }
        if (req.url.path == '/api/study') {
          final body = jsonDecode(utf8.decode(req.bodyBytes)) as Row;
          if (body['action'] == 'result') posted.add(body);
          return json({
            'exam': series.isEmpty ? 'BEPC' : 'BAC',
            'series': series,
            'results': [
              for (final p in posted) {...p, 'exam': 'BEPC', 'series': ''}
            ]
          }, code);
        }
        if (req.url.path == '/api/lessons') {
          return json({
            'role': null,
            'lessons': [
              for (final (i, d) in _campusLessons.indexed)
                {'id': 'doc$i', 'version': 1, 'content': d, 'series': []}
            ]
          });
        }
        return http.Response('"Non disponible"', 403);
      });
    });

    Future<void> show(WidgetTester t, Widget page,
        {Size size = const Size(375, 812),
        double scale = 1,
        bool still = false}) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      if (account.id == null) {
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
      await account.logout();
      study.clear();
      account.client = previous;
    }

    Future<void> settle(WidgetTester t) async {
      // Un chronomètre périodique empêcherait pumpAndSettle de conclure tôt.
      for (int i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(t.takeException(), isNull);
    }

    Future<void> tap(WidgetTester t, Finder f) async {
      await t.ensureVisible(f);
      await t.pump();
      await t.tap(f);
      await settle(t);
    }

    Future<void> press(WidgetTester t, String label) =>
        tap(t, find.text(label).last);

    /// L’ordre juste construit sa page au fil du défilement.
    Future<void> reach(WidgetTester t, Finder f) async {
      final view = find.byType(CustomScrollView);
      for (final step in [300.0, -200.0]) {
        for (int i = 0; i < 12 && f.evaluate().isEmpty; i++) {
          await t.drag(view, Offset(0, step), warnIfMissed: false);
          await t.pump(const Duration(milliseconds: 50));
        }
      }
      await tap(t, f);
    }

    dynamic game(WidgetTester t, Type type) => t.state(find.byType(type));

    Future<void> playMemory(WidgetTester t, {bool slip = false}) async {
      final dynamic s = game(t, MemoryGame);
      Finder card(int i) => find.byKey(ValueKey('carte-$i'));
      final int n = s.cards.length;
      if (slip) {
        // Voir deux réponses, puis une question, puis se tromper de réponse.
        final answers = [
          for (int i = 0; i < n; i++)
            if (!s.cards[i].question) i
        ];
        await tap(t, card(answers[0]));
        await tap(t, card(answers[1]));
        final q = [
          for (int i = 0; i < n; i++)
            if (s.cards[i].question &&
                identical(s.cards[i].fact, s.cards[answers[0]].fact))
              i
        ].single;
        await tap(t, card(q));
        await tap(t, card(answers[1]));
        expect(find.textContaining('ne vont pas ensemble'), findsOneWidget);
      }
      for (final fact in List.of(s.pairs as List)) {
        for (int i = 0; i < n; i++) {
          if (identical(s.cards[i].fact, fact)) await tap(t, card(i));
        }
      }
    }

    Future<void> playWord(WidgetTester t, {bool lose = false}) async {
      final dynamic s = game(t, WordGame);
      final int count = s.words.length;
      for (int k = 0; k < count; k++) {
        final Set<String> needed = s.needed;
        final keys = lose && k == 0
            ? 'abcdefghijklmnopqrstuvwxyz'
                .split('')
                .where((c) => !needed.contains(c))
                .take(7)
            : needed;
        for (final l in keys) {
          await tap(t, find.text(l.toUpperCase()).last);
        }
        expect(find.text(lose && k == 0 ? 'Le mot à retenir' : 'Mot trouvé !'),
            findsOneWidget);
        expect(find.text(s.word.answer), findsOneWidget);
        await press(t, k + 1 == count ? 'Voir mon bilan' : 'Mot suivant');
      }
    }

    Future<void> playClaims(WidgetTester t, {bool slip = false}) async {
      final dynamic s = game(t, ClaimGame);
      final int count = s.claims.length;
      for (int k = 0; k < count; k++) {
        final bool truth = s.claims[k].truth;
        final bool pick = slip && k == 0 ? !truth : truth;
        await press(t, pick ? 'Vrai' : 'Faux');
        expect(find.textContaining('c’est ${truth ? 'vrai' : 'faux'}.'),
            findsOneWidget);
        await press(
            t, k + 1 == count ? 'Voir mon bilan' : 'Affirmation suivante');
      }
    }

    Future<void> calc(WidgetTester t, {bool right = true}) async {
      final dynamic c = game(t, CalcGame).current;
      final Ratio choice = right
          ? c.value
          : (c.options as List<Ratio>).firstWhere((o) => o != c.value);
      await tap(t, find.byKey(ValueKey('choix-$choice')));
    }

    Future<void> playOrder(WidgetTester t, {bool slip = false}) async {
      final dynamic s = game(t, OrderGame);
      for (int k = 0; k < 4; k++) {
        if (slip && k == 0) {
          await reach(t, find.text('Vérifier l’ordre'));
          expect(find.textContaining('bien placée'), findsWidgets);
        }
        final List<OrderItem> goal = s.round.items;
        for (int i = 0; i < goal.length; i++) {
          while (!identical(s.items[i], goal[i])) {
            final before = (s.items as List).indexOf(goal[i]);
            await reach(t, find.byTooltip('Monter ${goal[i].label}'));
            expect((s.items as List).indexOf(goal[i]), before - 1);
          }
        }
        await reach(t, find.text('Vérifier l’ordre'));
        await reach(
            t, find.text(k == 3 ? 'Voir mon bilan' : 'Manche suivante'));
      }
    }

    Future<void> playBalance(WidgetTester t, {bool slip = false}) async {
      final dynamic s = game(t, BalanceGame);
      for (int k = 0; k < 4; k++) {
        if (slip && k == 0) {
          await press(t, 'Partager en parts égales');
          expect(find.textContaining('Isole d’abord'), findsOneWidget);
        }
        while (!(s.scale.solved as bool)) {
          final Scale scale = s.scale;
          await press(
              t,
              scale.takeBox() != null
                  ? 'Retirer une boîte x de chaque côté'
                  : scale.takeUnits(1) != null
                      ? 'Retirer 1 de chaque côté'
                      : 'Partager en parts égales');
        }
        await press(t, k == 3 ? 'Voir mon bilan' : 'Équation suivante');
      }
    }

    const svt = 'Sciences de la Vie et de la Terre';
    final rows = [science, lesson('Histoire-Géographie', [], id: 'h')];

    testWidgets('Mémo : erreur sur carte connue, bilan, un seul score, rejouer',
        (t) async {
      try {
        await show(t, MemoryGame(rows: rows, subject: svt, random: Random(1)));
        await press(t, 'Commencer');
        await playMemory(t, slip: true);
        expect(find.text('5 / 6'), findsOneWidget);
        expect(find.text('Score enregistré.'), findsOneWidget);
        expect(find.text('Erreurs corrigées · 1'), findsOneWidget);
        expect(posted, [
          {
            'action': 'result',
            'kind': 'Jeux',
            'subject': svt,
            'score': 5,
            'total': 6
          }
        ]);
        await press(t, 'Rejouer');
        expect(posted, hasLength(1));
        await playMemory(t);
        expect(posted, hasLength(2));
        expect(posted.last['score'], 6);
        expect(find.text('Sans faute !'), findsOneWidget);
      } finally {
        await close(t);
      }
    });

    testWidgets('Mot mystère : ligature, accents, clavier physique et essais',
        (t) async {
      try {
        await show(t, WordGame(rows: rows, subject: svt, random: Random(2)));
        await press(t, 'Commencer');
        final dynamic s = game(t, WordGame);
        final String first = (s.needed as Set<String>).first;
        await t.sendKeyDownEvent(LogicalKeyboardKey(first.codeUnitAt(0)),
            character: first);
        await t.sendKeyUpEvent(LogicalKeyboardKey(first.codeUnitAt(0)));
        await settle(t);
        expect(s.tried, contains(first));
        for (final l in s.needed as Set<String>) {
          if (!(s.tried as Set<String>).contains(l)) {
            await tap(t, find.text(l.toUpperCase()).last);
          }
        }
        expect(find.text('Mot trouvé !'), findsOneWidget);
        await press(t, 'Mot suivant');
        for (int k = 1; k < (s.words as List).length; k++) {
          for (final l in s.needed as Set<String>) {
            await tap(t, find.text(l.toUpperCase()).last);
          }
          await press(
              t, k + 1 == s.words.length ? 'Voir mon bilan' : 'Mot suivant');
        }
        expect(posted.single['score'], posted.single['total']);
        await press(t, 'Rejouer');
        await playWord(t, lose: true);
        expect(posted.last['score'], posted.last['total'] - 1);
        expect(find.text('Erreurs corrigées · 1'), findsOneWidget);
      } finally {
        await close(t);
      }
    });

    testWidgets(
        'Vrai ou faux : correction, chronomètre figé pendant la lecture',
        (t) async {
      try {
        await show(t, ClaimGame(rows: rows, subject: svt, random: Random(4)));
        await press(t, 'Commencer');
        final dynamic s = game(t, ClaimGame);
        await press(t, s.claim.truth ? 'Vrai' : 'Faux');
        final int left = s.leftMs;
        await t.pump(const Duration(seconds: 30));
        expect(s.leftMs, left);
        await press(t, 'Affirmation suivante');
        await t.pump(const Duration(seconds: 2));
        expect(s.leftMs, lessThan(left));
        await t.pump(const Duration(seconds: 125));
        await settle(t);
        // Une seule réponse sur cinq avant la fin du temps.
        expect(posted.single['score'], 1);
        expect(posted.single['total'], 5);
        expect(find.textContaining('Le temps est écoulé'), findsOneWidget);
        await press(t, 'Rejouer');
        await playClaims(t, slip: true);
        expect(posted, hasLength(2));
        expect(posted.last['score'], 4);
      } finally {
        await close(t);
      }
    });

    testWidgets(
        'Calcul éclair : progression, correction, pause en arrière-plan',
        (t) async {
      try {
        await show(t, CalcGame(rows: rows, subject: svt, random: Random(8)));
        await press(t, 'Commencer');
        final dynamic s = game(t, CalcGame);
        expect(s.level, 1);
        for (int i = 0; i < 3; i++) {
          await calc(t);
        }
        expect(s.level, 2);
        await calc(t, right: false);
        expect(find.textContaining('La réponse est'), findsOneWidget);
        await press(t, 'Continuer');
        expect(s.level, 1);
        expect(find.textContaining('Exact'), findsNothing);
        expect(find.textContaining('Nouvelle série'), findsOneWidget);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        final int left = s.leftMs;
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await t.pump(const Duration(seconds: 90));
        expect(s.leftMs, left);
        expect(find.text('Partie en pause'), findsOneWidget);
        await press(t, 'Reprendre la partie');
        await t.pump(const Duration(seconds: 61));
        await settle(t);
        expect(find.text('3 / 4'), findsOneWidget);
        expect(posted.single, {
          'action': 'result',
          'kind': 'Jeux',
          'subject': 'Mathématiques',
          'score': 3,
          'total': 4
        });
        await t.pump(const Duration(minutes: 3));
        expect(posted, hasLength(1));
      } finally {
        await close(t);
      }
    });

    testWidgets('Calcul éclair : aucune réponse ne crée aucun score',
        (t) async {
      try {
        await show(t, CalcGame(rows: rows, subject: svt, random: Random(8)));
        await press(t, 'Commencer');
        await t.pump(const Duration(seconds: 61));
        await settle(t);
        expect(find.text('Aucune réponse donnée'), findsOneWidget);
        expect(posted, isEmpty);
      } finally {
        await close(t);
      }
    });

    testWidgets('Calcul éclair sans chronomètre : quinze calculs', (t) async {
      try {
        await show(t, CalcGame(rows: rows, subject: svt, random: Random(9)));
        await tap(t, find.byType(Switch));
        await press(t, 'Commencer');
        for (int i = 0; i < 15; i++) {
          await calc(t);
        }
        expect(find.text('15 / 15'), findsOneWidget);
        expect(posted.single['total'], 15);
      } finally {
        await close(t);
      }
    });

    testWidgets('L’ordre juste : flèches, glisser, premier essai, chronologie',
        (t) async {
      try {
        await show(t,
            OrderGame(rows: rows, subject: 'Mathématiques', random: Random(3)));
        await press(t, 'Commencer');
        final dynamic s = game(t, OrderGame);
        final OrderItem first = s.items.first;
        final drag = await t.startGesture(
            t.getCenter(find.byIcon(Icons.drag_indicator_rounded).first));
        await t.pump(const Duration(milliseconds: 100));
        for (int i = 0; i < 9; i++) {
          await drag.moveBy(const Offset(0, 20));
          await t.pump(const Duration(milliseconds: 50));
        }
        await drag.up();
        await t.pumpAndSettle();
        expect(s.items.indexOf(first), greaterThan(0));
        // La manche en cours est peut-être déjà bien rangée par le glisser.
        final bool lucky = [
          for (int i = 0; i < (s.items as List).length; i++)
            identical(s.items[i], s.round.items[i])
        ].every((e) => e);
        await playOrder(t, slip: !lucky);
        expect(posted.single['score'], lucky ? 4 : 3);
        expect(posted.single['total'], 4);
        expect(posted.single['subject'], 'Mathématiques');
        await t.pageBack();
        await settle(t);
        await press(t, 'Ouvrir');
        await press(t, 'Chronologie');
        await press(t, 'Commencer');
        await press(t, 'Vérifier l’ordre');
        await press(t, 'Voir la solution');
        expect(find.text('Voici le bon ordre.'), findsOneWidget);
      } finally {
        await close(t);
      }
    });

    testWidgets('La balance : geste impossible expliqué et équations résolues',
        (t) async {
      try {
        await show(t, BalanceGame(rows: rows, subject: svt, random: Random(6)));
        await press(t, 'Commencer');
        await playBalance(t, slip: true);
        expect(find.text('3 / 4'), findsOneWidget);
        expect(posted.single['score'], 3);
        expect(posted.single['subject'], 'Mathématiques');
      } finally {
        await close(t);
      }
    });

    testWidgets('Abandon confirmé, sans score', (t) async {
      try {
        await show(t, BalanceGame(rows: rows, subject: svt, random: Random(6)));
        await press(t, 'Commencer');
        await t.binding.handlePopRoute();
        await settle(t);
        expect(find.text('Quitter la partie ?'), findsOneWidget);
        await press(t, 'Continuer à jouer');
        expect(find.byType(BalanceGame), findsOneWidget);
        await t.pageBack();
        await settle(t);
        await press(t, 'Quitter la partie');
        await t.pumpAndSettle();
        expect(find.byType(BalanceGame), findsNothing);
        expect(find.text('Ouvrir'), findsOneWidget);
        expect(posted, isEmpty);
      } finally {
        await close(t);
      }
    });

    testWidgets('Changement de parcours ou de compte : partie terminée',
        (t) async {
      try {
        await show(t, CalcGame(rows: rows, subject: svt, random: Random(8)));
        await press(t, 'Commencer');
        await calc(t);
        series = 'D';
        await study.load();
        await settle(t);
        expect(find.text('Session terminée'), findsOneWidget);
        await t.pump(const Duration(minutes: 2));
        expect(posted, isEmpty);
        await t.pageBack();
        await t.pumpAndSettle();
        await press(t, 'Ouvrir');
        await press(t, 'Commencer');
        await account.logout();
        await t.pump(const Duration(minutes: 2));
        expect(find.text('Session terminée'), findsOneWidget);
        expect(posted, isEmpty);
      } finally {
        await close(t);
      }
    });

    testWidgets('Échec d’enregistrement affiché, corrections conservées',
        (t) async {
      try {
        await show(t, MemoryGame(rows: rows, subject: svt, random: Random(1)));
        await press(t, 'Commencer');
        code = 503;
        await playMemory(t);
        expect(
            find.textContaining('Enregistrement non confirmé'), findsOneWidget);
        expect(find.text('Réussi · 6'), findsOneWidget);
        expect(posted, hasLength(1));
      } finally {
        await close(t);
      }
    });

    testWidgets('Salle de jeux : disponibilités, repli et jeux existants',
        (t) async {
      try {
        await show(
            t,
            GamesHub(
                rows: [lesson('EPS', [])], subject: 'EPS', random: Random(1)));
        expect(find.textContaining('Il faut au moins'), findsNWidgets(4));
        expect(
            find.text('Aucune question dans cette sélection.'), findsOneWidget);
        await tap(t, find.text('Jouer plutôt à Calcul éclair').first);
        expect(find.byType(CalcGame), findsOneWidget);
        await t.pageBack();
        await t.pumpAndSettle();
        await t.ensureVisible(find.text('Mémo'));
        await t.tap(find.text('Mémo'));
        await t.pumpAndSettle();
        expect(find.byType(MemoryGame), findsNothing);

        await close(t);
        account.client = MockClient((_) async => http.Response.bytes(
            utf8.encode(jsonEncode({
              'id': 'eleve',
              'alias': 'test',
              'token': 'jeton',
              'exam': 'BEPC',
              'series': '',
              'results': []
            })),
            200));
        await show(
            t,
            GamesHub(
                rows: rows, subject: 'Toutes les matières', random: Random(1)));
        for (final (name, type) in [
          ('Mémo', MemoryGame),
          ('Le mot mystère', WordGame),
          ('Vrai ou faux ?', ClaimGame),
          ('Cap sur Orion', Practice),
          ('Calcul éclair', CalcGame),
          ('L’ordre juste', OrderGame),
          ('La balance', BalanceGame)
        ]) {
          await tap(t, find.text(name));
          await t.pumpAndSettle();
          expect(find.byType(type), findsOneWidget, reason: name);
          await t.pageBack();
          await t.pumpAndSettle();
        }
        expect(find.text('Il faut au moins deux fiches.'), findsOneWidget);
        Map<String, dynamic> fiche(String q, String a) => {
              'id': q,
              'content': {
                'title': q,
                'subject': svt,
                'skill': q,
                'level': 'BEPC',
                'blocks': [
                  {
                    'type': 'card',
                    'data': {'text': q, 'answer': a}
                  }
                ]
              }
            };
        await show(
            t,
            GamesHub(rows: [
              fiche('Que transporte l’aorte ?', 'Du sang riche en dioxygène'),
              fiche('Où se fait l’échange gazeux ?', 'Dans les alvéoles')
            ], subject: svt, random: Random(1)));
        await tap(t, find.text('Les duos'));
        await t.pumpAndSettle();
        expect(find.text('Choisis une question'), findsOneWidget);
      } finally {
        await close(t);
      }
    });

    for (final (size, scale, still) in [
      (const Size(320, 568), 1.6, true),
      (const Size(375, 812), 1.0, false),
      (const Size(1280, 800), 1.0, false)
    ]) {
      testWidgets('Aucun débordement · ${size.width.toInt()} px, texte x$scale',
          (t) async {
        final semantics = t.ensureSemantics();
        try {
          Future<void> open(Widget page) =>
              show(t, page, size: size, scale: scale, still: still);
          final r = Random(12);
          const all = 'Toutes les matières';
          await open(GamesHub(rows: rows, subject: all, random: r));
          await expectLater(t, meetsGuideline(androidTapTargetGuideline));
          await open(MemoryGame(rows: rows, subject: svt, random: r));
          await press(t, 'Commencer');
          await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
          await playMemory(t, slip: true);
          await open(WordGame(rows: rows, subject: svt, random: r));
          await press(t, 'Commencer');
          await playWord(t, lose: true);
          await open(ClaimGame(rows: rows, subject: svt, random: r));
          await press(t, 'Commencer');
          await expectLater(t, meetsGuideline(androidTapTargetGuideline));
          await playClaims(t, slip: true);
          await open(CalcGame(rows: rows, subject: svt, random: r));
          await press(t, 'Commencer');
          await calc(t);
          await calc(t, right: false);
          await press(t, 'Continuer');
          await press(t, 'Terminer la partie');
          for (final theme in ['Nombres', 'Équations', 'Chronologie']) {
            await open(OrderGame(rows: rows, subject: all, random: r));
            await press(t, theme);
            await press(t, 'Commencer');
            await expectLater(t, meetsGuideline(androidTapTargetGuideline));
            await playOrder(t, slip: true);
          }
          await open(BalanceGame(rows: rows, subject: svt, random: r));
          await press(t, 'Commencer');
          await playBalance(t, slip: true);
          expect(posted, hasLength(8));
          for (final p in posted) {
            expect(p['score'], inInclusiveRange(0, p['total']));
          }
        } finally {
          semantics.dispose();
          await close(t);
        }
      });
    }

    testWidgets('Retournement en 3D, ou immédiat sans animation', (t) async {
      try {
        for (final still in [false, true]) {
          await show(t, MemoryGame(rows: rows, subject: svt, random: Random(1)),
              still: still);
          await press(t, 'Commencer');
          final dynamic s = game(t, MemoryGame);
          final card = s.cards.first;
          final String text =
              card.question ? card.fact.question : card.fact.answer;
          await t.tap(find.byKey(const ValueKey('carte-0')));
          await t.pump();
          await t.pump(const Duration(milliseconds: 1));
          expect(find.text(text), still ? findsOneWidget : findsNothing);
          await settle(t);
          expect(find.text(text), findsOneWidget);
        }
      } finally {
        await close(t);
      }
    });

    testWidgets('Campus : jeux, recherche tolérante, Labo 3D et retour',
        (t) async {
      try {
        final client = account.client;
        await http.runWithClient(() async {
          t.view.devicePixelRatio = 1;
          t.view.physicalSize = const Size(320, 568);
          addTearDown(t.view.reset);
          await account.login('test', 'synthétique');
          await study.load();
          await t.pumpWidget(MaterialApp(
              builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(1.6)),
                  child: child!),
              home: const Campus()));
          await settle(t);
          await t.tap(find.text('Jeux').last);
          await settle(t);
          expect(find.text('Entrer dans la salle de jeux'), findsOneWidget);
          await tap(t, find.text('Entrer dans la salle de jeux'));
          expect(t.widget<GamesHub>(find.byType(GamesHub)).subject,
              'Toutes les matières');
          expect(t.widget<GamesHub>(find.byType(GamesHub)).rows, hasLength(1));
          await t.pageBack();
          await t.pumpAndSettle();
          await tap(t, find.text('Choisir un jeu'));
          expect(find.byType(GamesHub), findsOneWidget);
          await t.pageBack();
          await t.pumpAndSettle();
          expect(find.text('1 thème'), findsOneWidget);

          final dynamic campus = t.state(find.byType(Campus));
          campus.open('Cours');
          await settle(t);
          for (final (query, count) in [
            ('oeuvre', 1),
            ('ŒUVRE', 1),
            ('d\'ou', 1),
            ('sur l’œuvre', 1),
            ('  gout  mur ', 1),
            ('mûr goût', 1),
            ('demi droite', 1),
            ('introuvable', 0)
          ]) {
            await t.enterText(find.byType(TextField).first, query);
            await settle(t);
            expect(find.text('$count cours'), findsOneWidget, reason: query);
          }

          // Une matière absente du catalogue ne casse pas la liste.
          campus.browse('Jeux', 'Matière retirée');
          await settle(t);
          expect(find.text('Entrer dans la salle de jeux'), findsOneWidget);

          await t.tap(find.text('Labo 3D').last);
          await settle(t);
          expect(find.byType(Lab3D), findsOneWidget);
          await t.pageBack();
          await settle(t);
          expect(find.byType(Lab3D), findsNothing);
          expect(find.text('Entrer dans la salle de jeux'), findsOneWidget);
          await t.binding.handlePopRoute();
          await settle(t);
          expect(campus.tab, 0);
        }, () => client);
      } finally {
        await close(t);
      }
    });
  }, skip: offline ? 'Voir games_offline_test.dart' : false);
}
