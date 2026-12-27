part of 'games.dart';

class MethodGame extends BookGame {
  MethodGame({super.key, required super.pack, super.random});
  @override
  State<MethodGame> createState() => _MethodState();
}

class _MethodState extends _SortState<MethodGame> with _BookRules<MethodGame> {
  List<Recipe> deck = [];
  final done = <Recipe>[];
  @override
  int get count => math.min(4, pack.recipes.length);

  @override
  _Art get art => _Art.method;
  @override
  String get name => 'La méthode en ordre';
  @override
  String get rule =>
      'Remets les étapes d’une méthode ou d’un exemple résolu dans l’ordre du livre. Seule ta première vérification compte.';
  @override
  int? get seconds => 90;
  @override
  String get timing =>
      '$seconds secondes par méthode. Le temps s’arrête quand la solution est affichée.';
  @override
  String get slot => 'methode';
  @override
  int get mark => result.$1;
  @override
  String get unit => 'ordre exact';
  @override
  bool get reading => solved;
  @override
  bool get exposed => !solved && !tried;
  @override
  (int, int) get result =>
      (played.where((e) => e.$2).length, played.isEmpty ? 0 : count);
  @override
  Iterable<Origin> get slips => [
        for (final (i, e) in played.indexed)
          if (!e.$2) done[i].origin
      ];
  @override
  String get advice =>
      'Pour chaque étape, demande-toi ce qu’il faut déjà savoir pour l’écrire. Récite ensuite la méthode sans la regarder.';
  @override
  String get clue {
    final i = [
      for (int i = 0; i < items.length; i++)
        if (!placed(items, i)) i
    ].firstOrNull;
    return i == null
        ? round.lesson
        : 'L’étape ${i + 1} n’est pas à sa place. Demande-toi ce qu’il faut déjà savoir pour l’écrire.';
  }

  @override
  List<Learned> get learned => [
        for (final (i, e) in played.indexed)
          Learned(
              e.$2,
              done[i].title,
              [for (final (k, s) in done[i].steps.indexed) '${k + 1}. $s']
                  .join('\n'),
              [if (done[i].goal.isNotEmpty) done[i].goal, done[i].origin.label]
                  .join('\n'))
      ];

  @override
  void deal() {
    deck = List.of(pack.recipes)..shuffle(rng);
    done.clear();
    super.deal();
  }

  @override
  OrderRound drawRound() {
    final r = deck.removeAt(0), ranks = stepRanks(r.steps);
    done.add(r);
    return OrderRound(
        '${r.title}${r.goal.isEmpty ? '' : '\n${r.goal}'}',
        [
          for (final (i, s) in r.steps.indexed)
            OrderItem(s, '', Ratio(ranks[i]))
        ],
        [
          'On commence par : « ${r.steps.first} »',
          if (ranks.toSet().length < ranks.length)
            'Deux calculs de même forme peuvent s’échanger.',
          'À revoir dans « ${r.origin.label} ».'
        ].join('\n'));
  }

  @override
  void timeUp() => verify(reveal: true);
  @override
  void forfeit() => verify(reveal: true);
  @override
  bool swap() {
    // Il faut garder de quoi jouer les manches suivantes.
    if (deck.length < count - played.length) return false;
    done.removeLast();
    _draw();
    rewind();
    return true;
  }

  @override
  void verify({bool reveal = false}) {
    super.verify(reveal: reveal);
    if (solved) keys.requestFocus();
  }

  @override
  void onEnter() {
    if (solved) next();
  }

  @override
  Widget board(BuildContext context) => Focus(
      focusNode: keys,
      autofocus: true,
      onKeyEvent: _onKey,
      child: super.board(context));
}
