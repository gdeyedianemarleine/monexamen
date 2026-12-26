part of 'games.dart';

class TermGame extends BookGame {
  TermGame({super.key, required super.pack, super.random});
  @override
  State<TermGame> createState() => _TermState();
}

class _TermState extends _BookState<TermGame> {
  static const width = 4, untimed = 12;
  List<Term> queue = [], words = [], meanings = [];
  final found = <Term>[], missed = <Term>[];
  Term? word, meaning;

  /// Mots dont la correction est affichée.
  List<Term> shown = [];
  int total = 0;

  @override
  _Art get art => _Art.glossary;
  @override
  String get name => 'Le bon mot';
  @override
  String get rule =>
      'Associe chaque mot à sa définition. Choisis un mot, puis sa définition. Il y a toujours au moins un intrus.';
  @override
  int? get seconds => 90;
  @override
  String get slot => 'mots';
  @override
  int get mark => found.length;
  @override
  String get unit => 'mot';
  @override
  bool get reading => shown.isNotEmpty;
  @override
  (int, int) get result => (found.length, found.length + missed.length);
  @override
  Iterable<Origin> get slips => missed.map((t) => t.origin);
  @override
  String get advice =>
      'Cache les définitions et retrouve-les avec tes mots. Une définition se retient mieux avec un exemple à toi.';
  @override
  List<Learned> get learned => [
        for (final (ok, list) in [(false, missed), (true, found)])
          for (final t in list) Learned(ok, t.word, t.meaning, t.origin.label)
      ];

  @override
  void deal() {
    queue = List.of(pack.terms)..shuffle(rng);
    if (!timed) queue = queue.take(untimed).toList();
    total = queue.length;
    found.clear();
    missed.clear();
    _lay();
  }

  void _lay() {
    // Un petit glossaire garde un mot de côté : ce sera l’intrus.
    final n = math.min(width, pack.terms.length - 1);
    words = queue.take(n).toList();
    queue = queue.skip(n).toList();
    final others = [
      for (final t in pack.terms)
        if (!words.contains(t)) t
    ]..shuffle(rng);
    meanings = [...words, ...others.take(math.max(1, width - words.length))]
      ..shuffle(rng);
    word = meaning = null;
    shown = [];
  }

  void pick({Term? word, Term? meaning}) {
    if (phase != _Phase.playing || ended || paused || reading) return;
    setState(() {
      this.word = word ?? this.word;
      this.meaning = meaning ?? this.meaning;
      final w = this.word, m = this.meaning;
      if (w == null || m == null) return;
      this.word = this.meaning = null;
      words.remove(w);
      if (identical(w, m)) {
        found.add(w);
        meanings.remove(w);
      } else {
        missed.add(w);
        shown = [w];
      }
    });
    if (!reading && words.isEmpty) {
      _more();
    } else if (reading) {
      top();
      keys.requestFocus();
    }
  }

  void _more() {
    if (queue.isEmpty) {
      finish();
    } else {
      top();
      setState(_lay);
    }
  }

  void next() {
    if (!reading) return;
    setState(() {
      for (final t in shown) {
        meanings.remove(t);
      }
      shown = [];
    });
    if (words.isEmpty) _more();
    keys.requestFocus();
  }

  @override
  bool swap() {
    if (queue.isEmpty) return false;
    queue.addAll(words);
    _lay();
    return true;
  }

  @override
  void forfeit() {
    missed.addAll(words);
    shown = words;
    words = [];
    word = meaning = null;
  }

  @override
  void onKey(int choice, String character) {
    if (choice >= 0 && choice < words.length) pick(word: words[choice]);
    final i = 'abcde'.indexOf(character);
    if (choice < 0 && i >= 0 && i < meanings.length) pick(meaning: meanings[i]);
  }

  @override
  void onEnter() => next();

  @override
  Widget board(BuildContext context) {
    if (reading) {
      return play([
        progress(found.length + missed.length, total, unit: 'mot'),
        _verdict(
            false,
            shown.length == 1
                ? 'Ce n’est pas la bonne définition'
                : 'Mots non trouvés',
            [
              for (final t in shown) ...[
                Text(t.word, style: _strong),
                Text(t.meaning, style: _text)
              ]
            ]),
        _action(words.isEmpty && queue.isEmpty ? 'Voir mon bilan' : 'Continuer',
            next)
      ]);
    }
    return play([
      progress(found.length + missed.length, total, unit: 'mot'),
      const SizedBox(height: 10),
      Semantics(
          liveRegion: true,
          child: Text(
              word != null
                  ? 'Quelle définition pour « ${word!.word} » ?'
                  : meaning != null
                      ? 'Quel mot pour cette définition ?'
                      : '${_some(found.length, 'mot')} trouvé${found.length < 2 ? '' : 's'}. Choisis un mot.',
              style: _strong.copyWith(color: iris))),
      LayoutBuilder(builder: (context, box) {
        final left = [
          for (final (i, t) in words.indexed)
            Padding(
                padding: const EdgeInsets.only(top: 10),
                child: _choice('${i + 1}', t.word, () => pick(word: t),
                    selected: identical(t, word)))
        ];
        final right = [
          for (final (i, t) in meanings.indexed)
            Padding(
                padding: const EdgeInsets.only(top: 10),
                child: _choice('ABCDE'[i], t.meaning, () => pick(meaning: t),
                    selected: identical(t, meaning)))
        ];
        if (box.maxWidth >= 560) {
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 2, child: Column(children: left)),
            const SizedBox(width: 16),
            Expanded(flex: 3, child: Column(children: right))
          ]);
        }
        final pairs = MediaQuery.textScalerOf(context).scale(10) < 13;
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (pairs)
                for (int i = 0; i < left.length; i += 2)
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: left[i]),
                    const SizedBox(width: 10),
                    Expanded(
                        child: i + 1 < left.length
                            ? left[i + 1]
                            : const SizedBox())
                  ])
              else
                ...left,
              const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: Text('Définitions et indices', style: _text)),
              ...right
            ]);
      })
    ]);
  }
}
