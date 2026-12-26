part of 'games.dart';

/// D’où vient une question : un chapitre du livre, sinon un atelier.
class Origin {
  const Origin(this.label, [this.chapter]);
  final String label;
  final Chapter? chapter;
}

/// Question corrigée automatiquement. Sans options, la réponse se tape.
class Ask {
  const Ask(this.question, this.answer, this.note, this.origin,
      {this.options = const [], this.hint = '', this.level = 1});
  final String question, answer, note, hint;
  final List<String> options;
  final int level;
  final Origin origin;
  bool get typed => options.isEmpty;
  bool get binary => options.length == 2;
  String get shape => _fold(question).replaceAll(RegExp(r'\d+'), '#');
}

/// Mot du glossaire, ou réponse en un mot avec son indice.
class Term {
  const Term(this.word, this.meaning, this.origin);
  final String word, meaning;
  final Origin origin;
}

/// Étapes d’une méthode ou d’un exemple résolu, dans l’ordre du livre.
class Recipe {
  const Recipe(this.title, this.goal, this.steps, this.origin);
  final String title, goal;
  final List<String> steps;
  final Origin origin;
}

const askLevels = ['Fixation', 'Renforcement', 'Approfondissement'];
const sprintLeast = 8, termLeast = 4, recipeLeast = 2, duelLeast = 8;

/// Quinze questions pour un livre, neuf quand un chapitre en a moins de 17 :
/// il reste toujours une réserve pour le joker ou une interruption.
int quizLength(int available) => available >= 17 ? 15 : 9;
const quizLeast = 10;

List<Book> booksFor(List<Book> books, String level, String series) => [
      for (final b in books)
        if (b.level == level && b.chaptersFor(series).isNotEmpty) b
    ];

/// Énoncés d’atelier qui prolongent un exemple que le jeu n’affiche pas.
final _sequel = RegExp(r'^(si |pour \d+ ml )');

bool _standalone(String question, String answer) =>
    !needsContext(question, answer) && !_sequel.hasMatch(_fold(question));

/// Des étapes voisines de même forme (AB = 3 × 2, CD = 5 × 4) peuvent
/// s’échanger : elles partagent le même rang.
List<int> stepRanks(List<String> steps) {
  String shape(String s) => s
      .replaceAll(RegExp(r'\d+([.,]\d+)?'), '#')
      .replaceAll(RegExp(r'(?<!\p{L})\p{Lu}{1,3}(?!\p{L})', unicode: true), '@')
      .replaceAll(RegExp(r'[.;,]$'), '');
  final ranks = <int>[];
  for (int i = 0; i < steps.length; i++) {
    ranks.add(i == 0
        ? 0
        : shape(steps[i]) == shape(steps[i - 1])
            ? ranks.last
            : ranks.last + 1);
  }
  return ranks;
}

final _logical = RegExp(
    r"^(donc|d'ou|ainsi|alors|or|d'apres|par consequent|on obtient|on en deduit|"
    r"on conclut|finalement|ensuite|puis|enfin|il reste)(?![a-z])");

/// Un exemple n’a un ordre certain que si chaque étape s’appuie sur la
/// précédente : mot de liaison, ou nombre nouveau aussitôt réutilisé.
/// Trois constats indépendants (cos, sin, tan) ne se rangent pas.
bool isChain(String goal, List<String> steps) {
  Set<String> numbers(String s) => {
        for (final m in RegExp(r'\d+(?: \d{3})*(?:,\d+)?').allMatches(s))
          // Un chiffre seul ou un 100 de pourcentage se répète par hasard.
          if (m[0]!.length > 1 && m[0] != '100') m[0]!
      };
  final known = numbers(goal);
  for (int i = 1; i < steps.length; i++) {
    final fresh = numbers(steps[i - 1]).difference(known);
    known.addAll(fresh);
    if (!_logical.hasMatch(_fold(steps[i])) &&
        numbers(steps[i]).intersection(fresh).isEmpty) return false;
  }
  return true;
}

/// Tout ce qu’une sélection (un chapitre ou le livre entier) offre aux jeux.
class BookPack {
  const BookPack._(this.book, this.series, this.chapter, this.asks, this.terms,
      this.recipes);

  /// [rows] : ateliers du Drive. Un chapitre garde ceux qu’il cite ; le livre
  /// entier y ajoute les autres ateliers de sa matière.
  factory BookPack(Book book, String series, Chapter? chapter,
      [List<Map<String, dynamic>> rows = const []]) {
    final chapters = chapter == null ? book.chaptersFor(series) : [chapter];
    final asks = <Ask>[], terms = <Term>[], recipes = <Recipe>[];
    final words = <String>{}, meanings = <String>{}, questions = <String>{};
    void ask(Ask a) {
      if (questions.add(_fold(a.question))) asks.add(a);
    }

    void term(Term t) {
      final word = _fold(t.word), meaning = _fold(t.meaning);
      if (words.contains(word) || meanings.contains(meaning)) return;
      words.add(word);
      meanings.add(meaning);
      terms.add(t);
    }

    final cited = <String, Chapter>{
      for (final c in chapters)
        for (final id in c.workshops) id: c
    };
    for (final c in chapters) {
      final origin = Origin(c.title, c);
      for (final e in c.exercises) {
        if (!e.automatic) continue;
        ask(Ask(e.text, e.answer, e.feedback, origin,
            options: e.options, hint: e.hint, level: e.level));
      }
      for (final g in c.glossary) {
        term(Term(g.word, g.meaning, origin));
      }
      for (final b in c.sections.expand((s) => s.blocks)) {
        if (b.type != 'methode' && b.type != 'exemple') continue;
        final n = b.items.length;
        if (n < 3 || n > 7 || b.items.toSet().length != n) continue;
        if (stepRanks(b.items).last < 2) continue;
        if (b.type == 'exemple' && !isChain(b.text, b.items)) continue;
        recipes.add(Recipe(
            b.title.isNotEmpty
                ? b.title
                : b.type == 'methode'
                    ? 'Méthode'
                    : 'Exemple résolu',
            b.text,
            b.items,
            origin));
      }
    }
    for (final row in rows) {
      final home = cited[row['id']], doc = row['content'];
      if (!inClass(row, book.level, series) || doc is! Map) continue;
      if (home == null && (chapter != null || doc['subject'] != book.subject))
        continue;
      final origin = home == null
          ? Origin('Atelier « ${_string(doc['title'])} »')
          : Origin(home.title, home);
      final rule = [
        for (final (b, _, _) in _blocks([row]))
          if (b['type'] == 'text') _string((b['data'] as Map)['text'])
      ].join(' ');
      for (final type in const ['choice', 'gap', 'card']) {
        for (final f in readFacts([row], type)) {
          if (!_standalone(f.question, f.answer)) continue;
          if (type != 'choice' && _guessable(f)) {
            term(Term(f.answer, f.question, origin));
          }
          if (type == 'card') continue;
          final given =
              _words(RegExp.escape(_fold(f.answer))).hasMatch(_fold(rule));
          ask(Ask(f.question, f.answer, f.note, origin,
              options: f.options,
              hint: given ? '' : rule,
              level: type == 'choice' ? 1 : 2));
        }
      }
    }
    return BookPack._(book, series, chapter, asks, terms, recipes);
  }
  final Book book;
  final String series;

  /// Null pour tout le livre.
  final Chapter? chapter;
  final List<Ask> asks;
  final List<Term> terms;
  final List<Recipe> recipes;
  List<Ask> get choices => [
        for (final a in asks)
          if (!a.typed) a
      ];
}

/// Mélange, en gardant pour la fin les variantes d’une question déjà tirée.
List<Ask> dealAsks(math.Random r, List<Ask> bank) {
  final shapes = <String>{}, first = <Ask>[], later = <Ask>[];
  for (final a in List.of(bank)..shuffle(r)) {
    (shapes.add(a.shape) ? first : later).add(a);
  }
  return [...first, ...later];
}

/// Questions de difficulté croissante, autant par niveau si possible,
/// puis la réserve.
(List<Ask>, List<Ask>) dealQuiz(math.Random r, List<Ask> bank) {
  final deck = dealAsks(r, bank), chosen = <Ask>[];
  final length = quizLength(bank.length);
  for (final level in const [1, 2, 3]) {
    chosen.addAll(deck.where((a) => a.level == level).take(length ~/ 3));
  }
  for (final a in deck) {
    if (chosen.length == length) break;
    if (!chosen.contains(a)) chosen.add(a);
  }
  return (
    _byLevel(chosen),
    [
      for (final a in deck)
        if (!chosen.contains(a)) a
    ]
  );
}

/// Des questions par paires de même niveau, pour que le duel soit équitable.
(List<Ask>, List<Ask>) dealDuel(math.Random r, List<Ask> bank, int rounds) {
  final deck = dealAsks(r, bank), pairs = <(Ask, Ask)>[], single = <Ask>[];
  final waiting = <int, Ask>{};
  for (final a in deck) {
    final mate = waiting.remove(a.level);
    if (mate == null) {
      waiting[a.level] = a;
    } else {
      pairs.add((mate, a));
    }
  }
  single.addAll(waiting.values);
  for (int i = 0; i + 1 < single.length; i += 2) {
    pairs.add((single[i], single[i + 1]));
  }
  final chosen = pairs.take(rounds).toList()
    ..sort((a, b) => a.$1.level.compareTo(b.$1.level));
  final flat = [
    for (final (a, b) in chosen) ...[a, b]
  ];
  return (
    flat,
    [
      for (final a in deck)
        if (!flat.contains(a)) a
    ]
  );
}

List<Ask> _byLevel(List<Ask> list) => [
      for (final level in const [1, 2, 3])
        ...list.where((a) => a.level == level)
    ];

/// Meilleurs scores gardés sur l’appareil, avec le consentement déjà donné
/// pour la mémorisation. « Effacer mes données » supprime aussi ces clés.
class BookRecords {
  static String get _key => '${account.id ?? endpoint}/jeux-livres';

  static Future<SharedPreferences?> _store() async {
    final store = await SharedPreferences.getInstance();
    return account.id != null || remembersLessons(store) ? store : null;
  }

  static String slot(String game, BookPack pack, bool timed) => [
        game,
        pack.book.level,
        pack.series,
        pack.book.subject,
        pack.chapter?.id ?? '*',
        timed ? 'chrono' : 'libre'
      ].join('|');

  static Map<String, int> _read(SharedPreferences store) {
    try {
      return Map<String, int>.from(jsonDecode(store.getString(_key) ?? '{}'));
    } catch (_) {
      return {};
    }
  }

  static Future<Map<String, int>> all() async {
    final store = await _store();
    return store == null ? const {} : _read(store);
  }

  /// Rend le record précédent, ou null si rien ne peut être gardé.
  static Future<int?> submit(String slot, int mark) async {
    final store = await _store();
    if (store == null) return null;
    final records = _read(store), before = records[slot] ?? 0;
    if (mark > before) {
      records[slot] = mark;
      if (!await store.setString(_key, jsonEncode(records))) return null;
    }
    return before;
  }
}
