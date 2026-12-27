part of 'games.dart';

/// Nombre rationnel exact, toujours réduit et de dénominateur positif.
class Ratio implements Comparable<Ratio> {
  factory Ratio(int n, [int d = 1]) {
    if (d == 0) throw ArgumentError('Dénominateur nul');
    final g = n.gcd(d) * (d < 0 ? -1 : 1);
    return Ratio._(n ~/ g, d ~/ g);
  }
  const Ratio._(this.n, this.d);
  final int n, d;
  Ratio operator +(Ratio o) => Ratio(n * o.d + o.n * d, d * o.d);
  Ratio operator -(Ratio o) => Ratio(n * o.d - o.n * d, d * o.d);
  Ratio operator *(Ratio o) => Ratio(n * o.n, d * o.d);
  Ratio operator /(Ratio o) => Ratio(n * o.d, d * o.n);
  Ratio operator -() => Ratio(-n, d);
  @override
  int compareTo(Ratio o) => (n * o.d).compareTo(o.n * d);
  @override
  bool operator ==(Object other) =>
      other is Ratio && other.n == n && other.d == d;
  @override
  int get hashCode => Object.hash(n, d);
  @override
  String toString() => d == 1 ? _int(n) : '${_int(n)}/$d';
}

String _int(int n) => n < 0 ? '−${-n}' : '$n';
String _signed(int n) => n < 0 ? '(−${-n})' : '$n';
String _power(int n) => _int(n).split('').map((c) {
      return c == '−' ? '⁻' : '⁰¹²³⁴⁵⁶⁷⁸⁹'[int.parse(c)];
    }).join();
int _pow(int base, int exponent) =>
    List.filled(exponent, base).fold(1, (a, b) => a * b);
int _between(math.Random r, int low, int high) =>
    low + r.nextInt(high - low + 1);
T _pick<T>(math.Random r, List<T> values) => values[r.nextInt(values.length)];

/// Un calcul généré : [steps] sont des égalités vraies, [rule] la méthode.
class Calc {
  const Calc(this.prompt, this.value, this.options, this.steps, this.rule);
  final String prompt, rule;
  final Ratio value;
  final List<Ratio> options;
  final List<String> steps;
}

const calcLevels = 6;

(int, int) calcRange(String exam) => exam == 'BAC' ? (2, 6) : (1, 5);

Calc drawCalc(math.Random r, int level) {
  final top = level.clamp(1, calcLevels);
  final from = top > 1 && r.nextInt(10) < 3 ? top - 1 : top;
  int n(int low, int high) => _between(r, low, high);
  Calc make(String prompt, Ratio value, List<Ratio> mistakes,
      List<String> steps, String rule) {
    final options = <Ratio>{value};
    for (final m in mistakes) {
      if (options.length < 4) options.add(m);
    }
    for (int k = 1; options.length < 4; k++) {
      options.add(Ratio(value.n + (k.isOdd ? k : -k), value.d));
    }
    return Calc(prompt, value, options.toList()..shuffle(r), steps, rule);
  }

  Calc whole(String prompt, int value, List<int> mistakes, List<String> steps,
          String rule) =>
      make(prompt, Ratio(value), [for (final m in mistakes) Ratio(m)], steps,
          rule);

  Ratio proper() {
    final d = _pick(r, const [2, 3, 4, 5, 6, 8, 10]);
    int a;
    do {
      a = n(1, d - 1);
    } while (a.gcd(d) != 1);
    return Ratio(a, d);
  }

  switch ((from, r.nextInt(3))) {
    case (1, 0):
      final a = n(12, 79), b = n(12, 79);
      return whole(
          '$a + $b',
          a + b,
          [a + b - 10, a + b + 10, a + b + 1],
          [
            '$a + ${b ~/ 10 * 10} = ${a + b ~/ 10 * 10}',
            if (b % 10 > 0) '${a + b ~/ 10 * 10} + ${b % 10} = ${a + b}'
          ],
          'Ajoute d’abord les dizaines, puis les unités.');
    case (1, 1):
      final b = n(11, 49), a = b + n(6, 48);
      return whole(
          '$a − $b',
          a - b,
          [a - b + 10, a - b - 10, a - b + 2],
          [
            '$a − ${b ~/ 10 * 10} = ${a - b ~/ 10 * 10}',
            if (b % 10 > 0) '${a - b ~/ 10 * 10} − ${b % 10} = ${a - b}'
          ],
          'Retire d’abord les dizaines, puis les unités.');
    case (1, _):
      final a = n(3, 12), b = n(3, 9);
      return whole('$a × $b', a * b, [a * (b + 1), a * (b - 1), a + b],
          ['$a × $b = ${a * b}'], 'Révise la table de $b.');
    case (2, 0):
      final a = -n(3, 25), b = n(2, 30);
      return whole(
          '${_int(a)} + $b',
          a + b,
          [-(a + b), a - b, b - a],
          ['${_int(a)} + $b = ${_int(a + b)}'],
          'Avec des signes contraires, soustrais les distances à zéro et garde le signe de la plus grande.');
    case (2, 1):
      final a = -n(2, 12), b = n(2, 9) * (r.nextBool() ? 1 : -1);
      return whole(
          '${_int(a)} × ${_signed(b)}',
          a * b,
          [-a * b, a + b, a * b + a],
          ['${_int(a)} × ${_signed(b)} = ${_int(a * b)}'],
          'Le produit de deux nombres de même signe est positif, sinon il est négatif.');
    case (2, _):
      final a = n(2, 20), b = n(2, 9), c = n(2, 9);
      return whole(
          '$a + $b × $c',
          a + b * c,
          [(a + b) * c, a + b + c, a * b + c],
          ['$b × $c = ${b * c}', '$a + ${b * c} = ${a + b * c}'],
          'La multiplication est prioritaire sur l’addition.');
    case (3, 0):
      final p = _pick(r, const [5, 10, 20, 25, 30, 50, 75]);
      final base = 100 ~/ p.gcd(100) * n(2, 20), v = p * base ~/ 100;
      return whole(
          '$p % de $base',
          v,
          [base - v, v * 10, p, v * 2],
          ['$p % de $base = $p × $base ÷ 100', '$p × $base ÷ 100 = $v'],
          'Prendre $p % revient à multiplier par $p puis à diviser par 100.');
    case (3, 1):
      final a = n(-15, 15), b = -n(2, 15);
      return whole(
          '${_int(a)} − ${_signed(b)}',
          a - b,
          [a + b, b - a, -a - b],
          [
            '${_int(a)} − ${_signed(b)} = ${_int(a)} + ${-b}',
            '${_int(a)} + ${-b} = ${_int(a - b)}'
          ],
          'Soustraire un nombre revient à ajouter son opposé.');
    case (3, _):
      final a = n(2, 9), b = n(2, 12), c = n(2, 12);
      return whole(
          '$a × ($b − $c)',
          a * (b - c),
          [a * b - c, -a * (b - c), a * (b + c)],
          [
            '$b − $c = ${_int(b - c)}',
            '$a × ${_signed(b - c)} = ${_int(a * (b - c))}'
          ],
          'Calcule d’abord l’intérieur des parenthèses.');
    case (4, 0):
      final x = proper();
      Ratio y;
      do {
        y = proper();
      } while (y.d == x.d);
      final m = x.d * y.d ~/ x.d.gcd(y.d);
      final a = x.n * (m ~/ x.d), b = y.n * (m ~/ y.d);
      return make(
          '$x + $y',
          x + y,
          [Ratio(x.n + y.n, x.d + y.d), Ratio(x.n + y.n, m), x * y],
          [
            '$x + $y = $a/$m + $b/$m',
            '$a/$m + $b/$m = ${a + b}/$m',
            if ('${a + b}/$m' != '${x + y}') '${a + b}/$m = ${x + y}'
          ],
          'Réduis au même dénominateur avant d’additionner les numérateurs.');
    case (4, 1):
      final a = n(2, 12), inside = r.nextBool(), v = inside ? a * a : -a * a;
      return whole(
          inside ? '(−$a)²' : '−$a²',
          v,
          [-v, 2 * a, -2 * a],
          [
            inside ? '(−$a)² = (−$a) × (−$a)' : '−$a² = −($a × $a)',
            inside ? '(−$a) × (−$a) = ${a * a}' : '−($a × $a) = −${a * a}'
          ],
          inside
              ? 'Le carré porte sur la parenthèse entière, signe compris.'
              : 'Sans parenthèses, le carré ne porte que sur $a.');
    case (4, _):
      final c = n(2, 9), q = n(2, 9), a = n(2, 30);
      return whole(
          '$a − ${c * q} ÷ $c',
          a - q,
          [a + q, q - a, a - c, a - c * q],
          ['${c * q} ÷ $c = $q', '$a − $q = ${_int(a - q)}'],
          'La division est prioritaire sur la soustraction.');
    case (5, 0):
      final x = proper(), y = proper(), v = x * y;
      final top = x.n * y.n, low = x.d * y.d;
      return make(
          '$x × $y',
          v,
          [x + y, Ratio(x.n * y.d, x.d * y.n), Ratio(x.n + y.n, low)],
          ['$x × $y = $top/$low', if ('$top/$low' != '$v') '$top/$low = $v'],
          'Multiplie les numérateurs entre eux et les dénominateurs entre eux.');
    case (5, 1):
      final a = _pick(r, const [2, 3, 10]);
      final p = n(2, a == 2 ? 4 : 3), q = n(1, a == 2 ? 3 : 2);
      final s = p + q, v = _pow(a, s);
      return whole(
          '$a${_power(p)} × $a${_power(q)}',
          v,
          [_pow(a, p) + _pow(a, q), a * s, _pow(a, s + 1), _pow(a, p * q)],
          [
            '$a${_power(p)} × $a${_power(q)} = $a${_power(s)}',
            '$a${_power(s)} = $v'
          ],
          'Pour un produit de puissances de même base, ajoute les exposants.');
    case (5, _):
      final a = _pick(r, const [2, 3, 5, 10]);
      final q = n(2, 5), s = n(1, a == 2 ? 5 : 3), p = q + s, v = _pow(a, s);
      return whole(
          '$a${_power(p)} ÷ $a${_power(q)}',
          v,
          [_pow(a, s + 1), a * s, s, v + a],
          [
            '$a${_power(p)} ÷ $a${_power(q)} = $a${_power(s)}',
            '$a${_power(s)} = $v'
          ],
          'Pour un quotient de puissances de même base, soustrais les exposants.');
    case (_, 0):
      final a = _pick(r, const [2, 3, 4, 5, 10]), p = n(1, a == 2 ? 5 : 3);
      final v = _pow(a, p);
      return make(
          '$a${_power(-p)}',
          Ratio(1, v),
          [Ratio(-v), Ratio(-1, v), Ratio(-a * p), Ratio(v)],
          ['$a${_power(-p)} = 1/$v'],
          'Un exposant négatif donne l’inverse de la puissance positive.');
    case (_, 1):
      final x = proper(), y = proper(), v = x / y;
      final top = x.n * y.d, low = x.d * y.n;
      final flipped = '${y.d}/${y.n}';
      return make(
          '$x ÷ $y',
          v,
          [x * y, y / x, x - y],
          [
            '$x ÷ $y = $x × $flipped',
            '$x × $flipped = $top/$low',
            if ('$top/$low' != '$v') '$top/$low = $v'
          ],
          'Diviser par une fraction revient à multiplier par son inverse.');
    default:
      final p = _pick(r, const [5, 10, 20, 25, 50]), up = r.nextBool();
      final base = 100 ~/ p.gcd(100) * n(2, 20), part = p * base ~/ 100;
      final v = up ? base + part : base - part;
      return whole(
          '$base ${up ? 'augmenté' : 'diminué'} de $p %',
          v,
          [up ? base - part : base + part, up ? base + p : base - p, part],
          ['$p % de $base = $part', '$base ${up ? '+' : '−'} $part = $v'],
          up
              ? 'Ajoute la hausse à la valeur de départ.'
              : 'Retire la baisse de la valeur de départ.');
  }
}

// ---------------------------------------------------------------------------
// Questions issues des cours

String _string(Object? v) => v is String ? v.trim() : '';

/// Une question courte dont le contexte tient entièrement dans l’énoncé.
class Fact {
  const Fact(this.subject, this.lesson, this.question, this.answer, this.note,
      [this.options = const []]);
  final String subject, lesson, question, answer, note;
  final List<String> options;

  /// Les variantes numériques d’un même énoncé partagent cette forme.
  String get shape => _fold(question).replaceAll(RegExp(r'\d+'), '#');
}

/// Forme de comparaison sans accent, casse ni variante typographique.
String _fold(String value) => stripAccents(value)
    .replaceAll(RegExp('[’‘ʼ`´]'), "'")
    .replaceAll(RegExp(r'[\s\u00a0\u202f]+'), ' ')
    .trim();

RegExp _words(String words) =>
    RegExp('(?<![\\p{L}\\d])(?:$words)(?![\\p{L}\\d])', unicode: true);

final _reference = _words(
    'ici|here|aqui|exemples?|lecon|initiale?s?|passages?|extraits?|schemas?|'
    'figures?|documents?|affiche|courbe|graphique|tableau|precedente?s?|'
    'suivante?s?|experience|donnees|enonce|situation|atelier|declaration|'
    'message|texte|text|phrase|observee?s?|obtenue?s?|mesuree?s?|cet|cette|'
    'ces|ce (?!qu|n)[a-z]+|sa|son|ses|leurs?|encore|heros|indices?|reservee?s?|du sujet|virement|tonique|parcelle|du sac|frein|atout|repartir|espece est|gaz est produit|'
    'au sujet|le probleme|proposee?s?|faits|premier choix|temporelle|'
    'premiere decision|the team|the interviews|annonce|intermediaire|'
    'poursuivie');
final _figure = _words('figures? \\d+|recopie|ci-dessus|ci-dessous');
final _negative = _words(
    'ne|pas|sans|sauf|aucune?|jamais|non|ni|excepte|faux|fausses?|erreurs?|'
    'incorrecte?s?|intrus|impossible|malgre|not|except|never|wrong|without|'
    'nicht|kein\\p{L}*|negativen?|falsch\\p{L}*|nunca|incorrect[ao]s?|sin');
final _nuance =
    _words('plus|moins|mieux|meilleure?s?|surtout|principale?s?|principalement|'
        'peut-on|peut|pourrait|possibles?|parmi|exemple|best|most|least|mejor|'
        'besten?|wichtigsten?|convient|conviendrait');

/// Vrai si la question renvoie à un document que le jeu n’affiche pas.
bool needsContext(String question, String answer) {
  final text = _fold(question);
  if (_figure.hasMatch(text)) return true;
  final sentences = RegExp(r'[.!:»?] ').allMatches(text).length;
  if (sentences == 0 && _reference.hasMatch(text)) return true;
  final number = RegExp(r'\d');
  return number.hasMatch(answer) &&
      !number.hasMatch(text) &&
      !RegExp('[a-z]\\(|[₀-₉⁰¹²³⁴-⁹ᵃ-ᶻⁿˣ√π=]').hasMatch(question) &&
      !text.startsWith('combien');
}

/// « Question + réponse proposée » n’est jugée que si le sens reste net.
bool suitsClaim(Fact f) {
  final text = _fold(f.question);
  return f.question.length <= 190 &&
      f.options.length >= 2 &&
      f.options.every((o) => o.length <= 90) &&
      !needsContext(f.question, f.answer) &&
      !_negative.hasMatch(text) &&
      !RegExp(r"(?<![a-z])n'").hasMatch(text) &&
      !_nuance.hasMatch(text) &&
      !f.options.any((o) => _words('oui|non|vrai|faux|yes|no|si|ja|nein|'
              'les deux|toutes?|aucune?|both|none')
          .hasMatch(_fold(o)));
}

Iterable<(Map, String, String)> _blocks(List<Map<String, dynamic>> rows) sync* {
  for (final row in rows) {
    final doc = row['content'] ?? row;
    if (doc is! Map || doc['blocks'] is! List) continue;
    final subject = _string(doc['subject']);
    if (subject.isEmpty) continue;
    for (final block in (doc['blocks'] as List).whereType<Map>()) {
      if (block['data'] is Map) yield (block, subject, _string(doc['title']));
    }
  }
}

List<Fact> readFacts(List<Map<String, dynamic>> rows, String type) {
  final result = <Fact>[], seen = <(String, String)>{};
  for (final (block, subject, lesson) in _blocks(rows)) {
    if (block['type'] != type) continue;
    final data = block['data'] as Map;
    final question = _string(data['text']), raw = data['answer'];
    var note = _string(data['feedback']);
    var options = const <String>[];
    String answer;
    if (type == 'choice' || type == 'boolean') {
      final labels = data['options'];
      if (labels is! List || raw is! int || raw < 0 || raw >= labels.length) {
        continue;
      }
      options = labels.map(_string).toList();
      if (options.any((o) => o.isEmpty) ||
          options.map(_fold).toSet().length != options.length) continue;
      answer = options[raw];
    } else {
      answer = _string(raw);
      final cut = answer.indexOf(' — ');
      if (type == 'card' && cut > 0) {
        note = answer.substring(cut + 3).trim();
        answer = answer.substring(0, cut).trim();
      }
    }
    if (question.isEmpty || answer.isEmpty) continue;
    if (!seen.add((subject, question))) continue;
    result.add(Fact(subject, lesson, question, answer, note, options));
  }
  return result;
}

List<Fact> _distinct(Iterable<Fact> facts, int count) {
  final shapes = <String>{}, answers = <String>{};
  final result = <Fact>[];
  for (final f in facts) {
    if (result.length == count) break;
    if (shapes.contains(f.shape) || answers.contains(_fold(f.answer))) continue;
    shapes.add(f.shape);
    answers.add(_fold(f.answer));
    result.add(f);
  }
  return result;
}

Map<String, List<Fact>> _bySubject(Iterable<Fact> facts, int least,
    {bool uniqueAnswers = true}) {
  final result = <String, List<Fact>>{};
  for (final f in facts) {
    (result[f.subject] ??= []).add(f);
  }
  result.removeWhere((_, list) => uniqueAnswers
      ? _distinct(list, least).length < least
      : list.map((f) => f.shape).toSet().length < least);
  return result;
}

const memoryLeast = 4, wordLeast = 3, claimLeast = 4;

/// Questions et réponses courtes, groupées par matière.
Map<String, List<Fact>> memoryBank(List<Map<String, dynamic>> rows) {
  final all = <Fact>[
    for (final type in ['card', 'choice', 'gap']) ...readFacts(rows, type)
  ];
  final answers = <(String, String), Set<String>>{};
  for (final f in all) {
    (answers[(f.subject, _fold(f.question))] ??= {}).add(_fold(f.answer));
  }
  final seen = <(String, String)>{};
  return _bySubject(
      all.where((f) =>
          f.question.length <= 80 &&
          f.answer.length <= 40 &&
          !needsContext(f.question, f.answer) &&
          !_reference.hasMatch(_fold(f.answer)) &&
          answers[(f.subject, _fold(f.question))]!.length == 1 &&
          seen.add((f.subject, _fold(f.question)))),
      memoryLeast);
}

/// Réponses alphabétiques que l’énoncé ne donne pas déjà.
Map<String, List<Fact>> wordBank(List<Map<String, dynamic>> rows) =>
    _bySubject(readFacts(rows, 'gap').where(_guessable), wordLeast);

bool _guessable(Fact f) =>
    RegExp(r"^[\p{L}][\p{L}'’ -]*$", unicode: true).hasMatch(f.answer) &&
    RegExp(r"^[a-z' -]+$").hasMatch(_fold(f.answer)) &&
    letters(f.answer).length <= 16 &&
    letters(f.answer).length >= 3 &&
    !needsContext(f.question, f.answer) &&
    !_words(RegExp.escape(_fold(f.answer))).hasMatch(_fold(f.question));

/// Lettres à deviner. Une ligature demande chacune de ses lettres.
String letters(String word) =>
    stripAccents(word).replaceAll(RegExp('[^a-z]'), '');

Map<String, List<Fact>> claimBank(List<Map<String, dynamic>> rows) =>
    _bySubject([
      ...readFacts(rows, 'choice').where(suitsClaim),
      ...readFacts(rows, 'boolean').where((f) =>
          f.options.length == 2 &&
          f.options.map(_fold).toSet().containsAll(const ['vrai', 'faux']) &&
          !needsContext(f.question, f.answer) &&
          !_negative.hasMatch(_fold(f.question)))
    ], claimLeast, uniqueAnswers: false);

class Claim {
  const Claim(this.fact, this.proposal, this.truth);
  final Fact fact;

  /// Null lorsque l’énoncé est déjà une affirmation.
  final String? proposal;
  final bool truth;
}

List<Claim> drawClaims(math.Random r, List<Fact> bank, [int count = 10]) {
  final shapes = <String>{};
  final facts = [
    for (final f in List.of(bank)..shuffle(r))
      if (shapes.add(f.shape)) f
  ].take(count);
  return [
    for (final f in facts)
      if (f.options.any((o) => _fold(o) == 'vrai'))
        Claim(f, null, _fold(f.answer) == 'vrai')
      else if (r.nextBool())
        Claim(f, f.answer, true)
      else
        Claim(
            f, _pick(r, f.options.where((o) => o != f.answer).toList()), false)
  ];
}

// ---------------------------------------------------------------------------
// Mises en ordre

class OrderItem {
  const OrderItem(this.label, this.detail, this.rank);
  final String label, detail;
  final Ratio rank;
}

class OrderRound {
  const OrderRound(this.instruction, this.items, this.lesson);
  final String instruction, lesson;

  /// Dans l’ordre attendu.
  final List<OrderItem> items;
}

enum OrderTheme {
  numbers('Nombres', 'Mathématiques'),
  equations('Équations', 'Mathématiques'),
  history('Chronologie', 'Histoire-Géographie');

  const OrderTheme(this.label, this.subject);
  final String label, subject;
}

typedef HistoryEvent = ({int year, String label, String exam});

/// Repères du cours embarqué (content/histoire.tsv).
const List<HistoryEvent> historyEvents = [
  (
    year: 1893,
    label: 'La Côte d’Ivoire est érigée en colonie française',
    exam: 'BEPC'
  ),
  (
    year: 1939,
    label: 'L’invasion de la Pologne déclenche la guerre en Europe',
    exam: 'BEPC'
  ),
  (
    year: 1945,
    label: 'La Charte des Nations Unies entre en vigueur',
    exam: 'BEPC'
  ),
  (
    year: 1946,
    label: 'La loi Houphouët-Boigny abolit le travail forcé',
    exam: 'BEPC'
  ),
  (
    year: 1958,
    label: 'La Côte d’Ivoire devient une république autonome',
    exam: ''
  ),
  (year: 1960, label: 'La Côte d’Ivoire devient indépendante', exam: ''),
  (year: 1963, label: 'L’OUA naît à Addis-Abeba', exam: 'BEPC'),
  (year: 2002, label: 'L’Union africaine succède à l’OUA', exam: ''),
  (year: 1949, label: 'L’OTAN est créée', exam: 'BAC'),
  (year: 1954, label: 'La guerre d’Algérie débute', exam: 'BAC'),
  (year: 1955, label: 'Le pacte de Varsovie est signé', exam: 'BAC'),
  (
    year: 1956,
    label: 'La loi-cadre élargit les responsabilités locales',
    exam: 'BAC'
  ),
  (year: 1962, label: 'Les accords d’Évian sont signés', exam: 'BAC'),
  (year: 1975, label: 'Le traité de Lagos crée la CEDEAO', exam: 'BAC'),
  (year: 1991, label: 'L’URSS disparaît', exam: 'BAC'),
  (year: 2000, label: 'L’accord de Cotonou est signé', exam: 'BAC'),
];

String _decimal(int tenths) {
  final a = tenths.abs();
  return '${tenths < 0 ? '−' : ''}${a ~/ 10}${a % 10 == 0 ? '' : ',${a % 10}'}';
}

OrderRound drawOrder(math.Random r, OrderTheme theme, String exam, int index) {
  if (theme == OrderTheme.equations) return _equationRound(r, exam);
  final down = theme == OrderTheme.numbers && r.nextBool();
  final byValue = <Ratio, OrderItem>{};
  String what, rule;
  if (theme == OrderTheme.history) {
    final events = [
      for (final e in historyEvents)
        if (e.exam.isEmpty || e.exam == exam) e
    ]..shuffle(r);
    for (final e in events.take(4)) {
      byValue[Ratio(e.year)] = OrderItem(e.label, '${e.year}', Ratio(e.year));
    }
    what = 'Classe ces événements du plus ancien au plus récent.';
    rule =
        'Situe d’abord un repère dont tu es sûr, puis place les autres avant ou après.';
  } else if (index % 3 == 0) {
    while (byValue.length < 5) {
      // Deux négatifs au moins : leur ordre est l’erreur la plus fréquente.
      final t = _between(r, 1, 60) * (byValue.length < 2 ? -1 : 1);
      byValue[Ratio(t, 10)] = OrderItem(_decimal(t), '', Ratio(t, 10));
    }
    what = 'Range ces nombres dans l’ordre';
    rule =
        'Entre deux nombres négatifs, le plus petit est le plus éloigné de zéro.';
  } else if (index % 3 == 1) {
    while (byValue.length < 4) {
      final d = _pick(r, const [2, 3, 4, 5, 6, 8, 10]);
      final v = Ratio(_between(r, 1, d + 2), d);
      if (v.d > 1) byValue[v] = OrderItem('$v', '', v);
    }
    final m = byValue.keys.fold(1, (m, v) => m * v.d ~/ m.gcd(v.d));
    byValue.updateAll(
        (v, item) => OrderItem(item.label, '$v = ${v.n * (m ~/ v.d)}/$m', v));
    what = 'Range ces fractions dans l’ordre';
    rule = 'Avec un même dénominateur, il suffit de comparer les numérateurs.';
  } else {
    while (byValue.length < 5) {
      final low = exam == 'BAC' ? -2 : 0;
      final base = _pick(r, const [2, 3, 4, 5, 10, -2, -3]);
      final e = _between(r, low, base == 10 ? 2 : 3);
      final p = _pow(base, e.abs());
      final v = e < 0 ? Ratio(1, p) : Ratio(p);
      final label = '${_signed(base)}${_power(e)}';
      byValue.putIfAbsent(v, () => OrderItem(label, '$label = $v', v));
    }
    what = 'Range ces puissances dans l’ordre';
    rule =
        'Calcule chaque puissance avant de comparer. Une base négative donne un résultat négatif si l’exposant est impair.';
  }
  final items = byValue.values.toList()
    ..sort(
        (a, b) => down ? b.rank.compareTo(a.rank) : a.rank.compareTo(b.rank));
  return OrderRound(
      theme == OrderTheme.history
          ? what
          : '$what ${down ? 'décroissant, du plus grand au plus petit.' : 'croissant, du plus petit au plus grand.'}',
      items,
      rule);
}

OrderRound _equationRound(math.Random r, String exam) {
  final x = _between(r, 1, 9) * (exam == 'BAC' && r.nextBool() ? -1 : 1);
  final a = _between(r, 2, 9);
  final b = _between(r, 1, 12) * (r.nextBool() ? 1 : -1);
  final right = a * x + b;
  final sign = b > 0 ? '+' : '−', undo = b > 0 ? '−' : '+', size = b.abs();
  final k = exam == 'BAC' ? _between(r, 2, 5) : 0;
  final lines = [
    if (k > 0)
      (
        '${a + k}x $sign $size = ${k}x${right == 0 ? '' : ' ${right < 0 ? '−' : '+'} ${right.abs()}'}',
        'Équation de départ'
      ),
    (
      '${a}x $sign $size = ${_int(right)}',
      k > 0 ? 'On retire ${k}x aux deux membres.' : 'Équation de départ'
    ),
    (
      '${a}x $sign $size $undo $size = ${_int(right)} $undo $size',
      b > 0
          ? 'On soustrait $size aux deux membres.'
          : 'On ajoute $size aux deux membres.'
    ),
    ('${a}x = ${_int(a * x)}', 'On calcule chaque membre.'),
    ('x = ${_int(a * x)} ÷ $a', 'On divise les deux membres par $a.'),
    ('x = ${_int(x)}', 'On obtient la solution.'),
  ];
  return OrderRound(
      'Remets les étapes de la résolution dans l’ordre.',
      [
        for (final (i, line) in lines.indexed)
          OrderItem(line.$1, line.$2, Ratio(i))
      ],
      'Une égalité reste vraie quand on fait la même opération aux deux membres. Vérifie toujours en remplaçant x par la valeur trouvée.');
}

// ---------------------------------------------------------------------------
// Balance : a·x + b = c·x + d, avec une solution entière positive.

class Scale {
  const Scale(this.a, this.b, this.c, this.d);
  factory Scale.draw(math.Random r, int index) {
    final x = _between(r, 2, 6);
    final c = index == 0 ? 0 : _between(r, 1, 2);
    final a = c + _between(r, 2, 3), b = _between(r, 1, 6);
    return Scale(a, b, c, (a - c) * x + b);
  }
  final int a, b, c, d;
  int get solution => (d - b) ~/ (a - c);
  bool get isolated => b == 0 && c == 0;
  bool get solved => isolated && a == 1;
  Scale? takeBox() => a > 0 && c > 0 ? Scale(a - 1, b, c - 1, d) : null;
  Scale? takeUnits(int n) =>
      b >= n && d >= n ? Scale(a, b - n, c, d - n) : null;
  Scale? share() => isolated && a > 1 ? Scale(1, 0, 0, d ~/ a) : null;
  static String side(int boxes, int units) => [
        if (boxes > 0) boxes == 1 ? 'x' : '${boxes}x',
        if (units > 0 || boxes == 0) '$units'
      ].join(' + ');
  @override
  String toString() => '${side(a, b)} = ${side(c, d)}';
}
