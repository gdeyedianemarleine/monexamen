part of 'games.dart';

class DuelGame extends BookGame {
  DuelGame({super.key, required super.pack, super.random});
  @override
  State<DuelGame> createState() => _DuelState();
}

class _DuelState extends _BookState<DuelGame> with _AskPlay<DuelGame> {
  /// Les noms ne quittent jamais cet écran.
  final names = [TextEditingController(), TextEditingController()];
  bool handover = true;

  @override
  void dispose() {
    for (final n in names) {
      n.dispose();
    }
    super.dispose();
  }

  String player(int p) {
    final name = names[p].text.trim();
    if (name.isEmpty) return 'Joueur ${p + 1}';
    return p == 1 && name == names[0].text.trim() ? '$name (2)' : name;
  }

  int get turn => (answered ? given.length - 1 : given.length) % 2;
  int score(int p) => [
        for (int i = p; i < given.length; i += 2)
          if (rightAt(i)) i
      ].length;

  @override
  _Art get art => _Art.duel;
  @override
  String get name => 'Duel';
  @override
  String get rule =>
      'Deux élèves, un seul appareil. Chacun répond à son tour à des questions de même niveau.';
  @override
  int? get seconds => 25;
  @override
  String get timing =>
      '$seconds secondes par question. Le temps ne court pas pendant le passage de l’appareil.';
  @override
  String get slot => '';
  @override
  int get mark => 0;
  @override
  String get unit => '';
  @override
  bool get reading => answered || handover;

  /// Le compte ouvert est celui du premier joueur.
  @override
  (int, int) get result => (score(0), given.isEmpty ? 0 : asks.length ~/ 2);
  @override
  String get advice =>
      'Relisez ensemble les corrections : celui qui a trouvé explique à l’autre. Seul le score de ${player(0)} compte dans les résultats.';
  @override
  String? get closing {
    final a = score(0), b = score(1);
    return a == b
        ? 'Égalité, $a partout !'
        : '${player(a > b ? 0 : 1)} gagne, ${math.max(a, b)} à ${math.min(a, b)} !';
  }

  @override
  void deal() {
    final bank = pack.choices;
    final (deck, spare) = dealDuel(rng, bank, math.min(6, bank.length ~/ 2));
    asks = deck;
    reserve = spare;
    given.clear();
    handover = true;
    lay();
  }

  void reveal() {
    if (!handover || answered) return;
    top();
    setState(() {
      handover = false;
      rewind();
    });
    keys.requestFocus();
  }

  @override
  void next() {
    if (!answered) return;
    if (!last) handover = true;
    super.next();
  }

  @override
  void answer(String? value) {
    if (handover) return;
    super.answer(value);
  }

  @override
  void onEnter() => answered
      ? next()
      : handover
          ? reveal()
          : null;

  @override
  Widget? options(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        super.options(context)!,
        for (final (p, c) in names.indexed) ...[
          const SizedBox(height: 14),
          TextField(
              controller: c,
              maxLength: 16,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                  counterText: '',
                  labelText: 'Joueur ${p + 1} · nom facultatif'))
        ],
        const SizedBox(height: 8),
        const Text(
            'Les noms ne sont jamais enregistrés. Seul le score du joueur 1 compte dans les résultats.',
            style: _text)
      ]);

  Widget _scores() => IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (int p = 0; p < 2; p++) ...[
          if (p == 1) const SizedBox(width: 10),
          Expanded(
              child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: p == 0
                          ? const Color(0xfff4f1ff)
                          : const Color(0xffeafaf5),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          width: phase == _Phase.playing && turn == p ? 2 : 1,
                          color: phase != _Phase.playing || turn != p
                              ? edge
                              : p == 0
                                  ? iris
                                  : jade)),
                  child: MergeSemantics(
                      child: Column(children: [
                    Text(player(p),
                        textAlign: TextAlign.center, style: _strong),
                    Text('${score(p)}',
                        style: _title.copyWith(color: p == 0 ? iris : jade)),
                    if (phase == _Phase.playing && turn == p)
                      Text('À son tour', style: _text.copyWith(fontSize: 14))
                  ]))))
        ]
      ]));

  @override
  Widget? crown(BuildContext context) => _scores();

  @override
  Widget board(BuildContext context) => play([
        progress(given.length - (answered ? 1 : 0), asks.length),
        const SizedBox(height: 12),
        _scores(),
        if (answered)
          correction(last ? 'Voir le résultat' : 'Passer la main')
        else if (handover) ...[
          _panel([
            Semantics(
                liveRegion: true,
                child: Text('Au tour de ${player(turn)}', style: _title)),
            const SizedBox(height: 6),
            Text(
                counting
                    ? 'Passe l’appareil. Le chronomètre part quand la question s’affiche.'
                    : 'Passe l’appareil, puis affiche la question.',
                style: _text)
          ]),
          _action('Afficher ma question', reveal,
              icon: Icons.visibility_outlined)
        ] else
          _AskCard(ask,
              key: ValueKey((given.length, ask.question)),
              order: order,
              onAnswer: answer)
      ]);
}
