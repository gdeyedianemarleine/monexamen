part of 'games.dart';

typedef _Card = ({Fact fact, bool question});

class MemoryGame extends GameWidget {
  const MemoryGame(
      {super.key, required super.rows, required super.subject, super.random});
  @override
  State<MemoryGame> createState() => _MemoryState();
}

class _MemoryState extends _CourseGameState<MemoryGame> {
  List<Fact> pairs = [];
  List<_Card> cards = [];
  final open = <int>[], seen = <int>{};
  final found = <Fact>{}, missed = <Fact>{};
  int moves = 0;

  @override
  Map<String, List<Fact>> readBank() => memoryBank(widget.rows);
  @override
  _Art get art => _Art.memory;
  @override
  String get name => 'Mémo';
  @override
  String get rule =>
      'Retourne une question et sa réponse. Une paire est réussie si tu ne te trompes pas après avoir déjà vu la bonne carte.';
  @override
  (int, int) get result => (found.difference(missed).length, pairs.length);
  @override
  String get advice =>
      'Tu as retrouvé ${_some(pairs.length, 'paire')} en ${_some(moves, 'essai')}. Cache les réponses ci-dessous et récite-les.';
  @override
  List<Learned> get learned => [
        for (final f in pairs)
          Learned(!missed.contains(f), f.question, f.answer, f.note)
      ];

  @override
  void deal() {
    pairs = _distinct(List.of(facts)..shuffle(rng), 6);
    cards = [
      for (final f in pairs) ...[
        (fact: f, question: true),
        (fact: f, question: false)
      ]
    ]..shuffle(rng);
    open.clear();
    seen.clear();
    found.clear();
    missed.clear();
    moves = 0;
  }

  bool get mismatch => open.length == 2;

  void flip(int i) {
    if (phase != _Phase.playing || ended) return;
    if (found.contains(cards[i].fact)) return;
    if (!mismatch && open.contains(i)) return;
    setState(() {
      if (mismatch) open.clear();
      open.add(i);
      if (open.length == 2) {
        moves++;
        final first = cards[open.first], second = cards[i];
        if (identical(first.fact, second.fact)) {
          found.add(first.fact);
          open.clear();
        } else {
          final mate = cards.indexWhere((c) =>
              identical(c.fact, first.fact) && c.question != first.question);
          if (seen.contains(mate)) missed.add(first.fact);
        }
      }
      seen.add(i);
    });
    if (found.length == pairs.length) finish();
  }

  @override
  Widget board(BuildContext context) => page([
        progress(found.length, pairs.length, unit: 'paire'),
        const SizedBox(height: 10),
        Semantics(
            liveRegion: true,
            child: Text(
                mismatch
                    ? 'Ces cartes ne vont pas ensemble. Lis-les, puis touche une carte pour continuer.'
                    : open.isEmpty
                        ? '${_some(found.length, 'paire')} sur ${pairs.length}. Retourne une carte.'
                        : cards[open.first].question
                            ? 'Cherche la réponse à cette question.'
                            : 'Cherche la question de cette réponse.',
                style: _text)),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, box) {
          final scaler = MediaQuery.textScalerOf(context);
          final columns = box.maxWidth < 340 || scaler.scale(10) > 13
              ? 2
              : box.maxWidth < 560
                  ? 3
                  : 4;
          const gap = 8.0;
          final width = (box.maxWidth - gap * (columns - 1)) / columns;
          // Toutes les cartes ont la hauteur du texte le plus long.
          double height = 104;
          for (final c in cards) {
            final painter = TextPainter(
                text: TextSpan(
                    text: c.question ? c.fact.question : c.fact.answer,
                    style: DefaultTextStyle.of(context)
                        .style
                        .merge(_MemoryCard.style)),
                textAlign: TextAlign.center,
                textScaler: scaler,
                textDirection: TextDirection.ltr)
              ..layout(maxWidth: width - 18);
            height =
                math.max(height, painter.height + scaler.scale(12) * 1.5 + 30);
            painter.dispose();
          }
          return Wrap(spacing: gap, runSpacing: gap, children: [
            for (final (i, c) in cards.indexed)
              SizedBox(
                  key: ValueKey('carte-$i'),
                  width: width,
                  height: height,
                  child: _MemoryCard(
                      card: c,
                      place: i + 1,
                      up: open.contains(i) || found.contains(c.fact),
                      done: found.contains(c.fact),
                      wrong: mismatch && open.contains(i),
                      onTap: () => flip(i)))
          ]);
        })
      ]);
}

class _MemoryCard extends StatelessWidget {
  const _MemoryCard(
      {required this.card,
      required this.place,
      required this.up,
      required this.done,
      required this.wrong,
      required this.onTap});
  final _Card card;
  final int place;
  final bool up, done, wrong;
  final VoidCallback onTap;
  static const style = TextStyle(
      fontSize: 14, height: 1.3, fontWeight: FontWeight.w600, color: ink);

  @override
  Widget build(BuildContext context) {
    final kind = card.question ? 'Question' : 'Réponse';
    final text = card.question ? card.fact.question : card.fact.answer;
    final tone = card.question ? iris : jade;
    return Semantics(
        button: true,
        label: up
            ? 'Carte $place, $kind : $text${done ? '. Paire trouvée' : ''}'
            : 'Carte $place, $kind cachée',
        onTap: done ? null : onTap,
        child: ExcludeSemantics(
            child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: up ? 1 : 0),
                duration: _ms(context, 420),
                curve: Curves.easeInOutCubic,
                builder: (context, v, _) {
                  final front = v > .5;
                  return Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, .0012)
                        ..rotateY(math.pi * (front ? v - 1 : v)),
                      child: Material(
                          color: front
                              ? done
                                  ? const Color(0xffeafaf5)
                                  : Colors.white
                              : tone,
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                  width: front ? 2 : 0,
                                  color: wrong
                                      ? _berry
                                      : done
                                          ? jade
                                          : tone)),
                          child: InkWell(
                              onTap: done ? null : onTap,
                              child: front
                                  ? _face(kind, text, tone)
                                  : _back(kind))));
                })));
  }

  Widget _face(String kind, String text, Color tone) => Padding(
      padding: const EdgeInsets.all(8),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (done || wrong)
            Icon(done ? Icons.check_rounded : Icons.close_rounded,
                size: 15, color: done ? jade : _berry),
          Flexible(
              child: Text(kind,
                  maxLines: 1,
                  style: TextStyle(
                      fontSize: 12,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                      color: tone)))
        ]),
        Flexible(child: Text(text, textAlign: TextAlign.center, style: style))
      ]));

  Widget _back(String kind) => CustomPaint(
      painter: const _CardBackPainter(),
      child: Center(
          child: Padding(
              padding: const EdgeInsets.all(6),
              child: FittedBox(
                  child: Column(children: [
                Icon(
                    card.question
                        ? Icons.question_mark_rounded
                        : Icons.lightbulb_outline_rounded,
                    color: Colors.white,
                    size: 28),
                const SizedBox(height: 4),
                Text(kind,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13))
              ])))));
}
