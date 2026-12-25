part of 'games.dart';

class WordGame extends GameWidget {
  const WordGame(
      {super.key, required super.rows, required super.subject, super.random});
  @override
  State<WordGame> createState() => _WordState();
}

class _WordState extends _CourseGameState<WordGame> {
  static const allowance = 7;
  List<Fact> words = [];
  final solved = <Fact>{};
  final tried = <String>{};
  int index = 0, left = allowance;
  Fact get word => words[index];
  Set<String> get needed => letters(word.answer).split('').toSet();
  bool get complete => tried.containsAll(needed);
  bool get over => complete || left <= 0;

  @override
  Map<String, List<Fact>> readBank() => wordBank(widget.rows);
  @override
  _Art get art => _Art.word;
  @override
  String get name => 'Le mot mystère';
  @override
  String get rule =>
      'Lis l’indice et trouve le mot. Chaque bonne lettre fait pousser l’arbre. Tu as $allowance essais par mot, et les accents se placent seuls.';
  @override
  (int, int) get result => (solved.length, words.length);
  @override
  String get advice =>
      'Recopie chaque mot avec ses accents, puis réemploie-le dans une phrase.';
  @override
  List<Learned> get learned => [
        for (final f in words)
          Learned(solved.contains(f), f.question, f.answer, f.note)
      ];

  @override
  void deal() {
    words = _distinct(List.of(facts)..shuffle(rng), 5);
    solved.clear();
    index = 0;
    _fresh();
  }

  void _fresh() {
    tried.clear();
    left = allowance;
  }

  void guess(String letter) {
    if (phase != _Phase.playing || ended || over || tried.contains(letter)) {
      return;
    }
    setState(() {
      tried.add(letter);
      if (!needed.contains(letter)) left--;
      if (complete) solved.add(word);
    });
  }

  void next() {
    if (!over) return;
    if (index + 1 == words.length) {
      finish();
      return;
    }
    top();
    setState(() {
      index++;
      _fresh();
    });
  }

  KeyEventResult _key(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final letter = stripAccents(event.character ?? '');
    if (!RegExp(r'^[a-z]$').hasMatch(letter)) return KeyEventResult.ignored;
    guess(letter);
    return KeyEventResult.handled;
  }

  Widget _cells() {
    final cells = [
      for (final c in word.answer.split(''))
        (c, letters(c), over || letters(c).split('').every(tried.contains))
    ];
    return Semantics(
        liveRegion: true,
        label: 'Mot : ${[
          for (final (c, need, shown) in cells)
            need.isEmpty
                ? (c.trim().isEmpty ? 'espace' : c)
                : shown
                    ? c
                    : 'lettre cachée'
        ].join(', ')}',
        child: ExcludeSemantics(
            child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 5,
                runSpacing: 6,
                children: [
              for (final (c, need, shown) in cells)
                Container(
                    constraints:
                        const BoxConstraints(minWidth: 30, minHeight: 44),
                    alignment: Alignment.center,
                    width: MediaQuery.textScalerOf(context).scale(30),
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    decoration: need.isEmpty
                        ? null
                        : BoxDecoration(
                            color: shown
                                ? const Color(0xffeafaf5)
                                : const Color(0xfff2f0fb),
                            borderRadius: BorderRadius.circular(9),
                            border: Border(
                                bottom: BorderSide(
                                    width: 3, color: shown ? jade : iris))),
                    child: AnimatedSwitcher(
                        duration: _ms(context, 260),
                        transitionBuilder: (child, a) =>
                            ScaleTransition(scale: a, child: child),
                        child: Text(
                            need.isEmpty || shown ? c.toUpperCase() : ' ',
                            key: ValueKey(shown),
                            style: _title)))
            ])));
  }

  @override
  Widget board(BuildContext context) {
    final growth = needed.where(tried.contains).length / needed.length;
    return Focus(
        autofocus: true,
        onKeyEvent: _key,
        child: page([
          progress(index, words.length, unit: 'mot'),
          SizedBox(
              height: 120,
              child: ExcludeSemantics(
                  child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: growth),
                      duration: _ms(context, 600),
                      curve: Curves.easeOutBack,
                      builder: (_, v, __) => CustomPaint(
                          size: Size.infinite, painter: _TreePainter(v))))),
          Text(word.question, style: _strong),
          const SizedBox(height: 14),
          _cells(),
          if (over) ...[
            _verdict(complete, complete ? 'Mot trouvé !' : 'Le mot à retenir', [
              Text(word.answer, style: _title),
              if (word.note.isNotEmpty) Text(word.note, style: _text)
            ]),
            _action(
                index + 1 == words.length ? 'Voir mon bilan' : 'Mot suivant',
                next)
          ] else ...[
            const SizedBox(height: 12),
            Semantics(
                liveRegion: true,
                child: Text(_some(left, 'essai') + ' en réserve',
                    textAlign: TextAlign.center, style: _text)),
            const SizedBox(height: 10),
            LayoutBuilder(builder: (context, box) {
              final columns = box.maxWidth < 420 ? 6 : 9;
              final size = (box.maxWidth - 4 * (columns - 1)) / columns;
              return Wrap(spacing: 4, runSpacing: 4, children: [
                for (final l in 'abcdefghijklmnopqrstuvwxyz'.split(''))
                  _letter(l, size)
              ]);
            })
          ]
        ]));
  }

  Widget _letter(String l, double width) {
    final used = tried.contains(l), right = used && needed.contains(l);
    return Semantics(
        button: true,
        enabled: !used,
        label: used
            ? '${l.toUpperCase()}, ${right ? 'présente' : 'absente'}'
            : 'Lettre ${l.toUpperCase()}',
        onTap: used ? null : () => guess(l),
        child: ExcludeSemantics(
            child: SizedBox(
                width: width,
                height: 48,
                child: Material(
                    color: right
                        ? jade
                        : used
                            ? const Color(0xffe9e8ef)
                            : Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: right ? jade : edge)),
                    child: InkWell(
                        canRequestFocus: false,
                        borderRadius: BorderRadius.circular(12),
                        onTap: used ? null : () => guess(l),
                        child: Center(
                            child: FittedBox(
                                child: Text(l.toUpperCase(),
                                    style: _strong.copyWith(
                                        color: right
                                            ? Colors.white
                                            : used
                                                ? _quiet
                                                : ink,
                                        decoration: used && !right
                                            ? TextDecoration.lineThrough
                                            : null)))))))));
  }
}
