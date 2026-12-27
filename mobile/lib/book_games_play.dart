part of 'games.dart';

abstract class BookGame extends GameWidget {
  BookGame({super.key, required this.pack, super.random})
      : super(rows: const [], subject: pack.book.subject);
  final BookPack pack;
}

/// Règles communes : la pause cache la question et ne fait rien gagner, le
/// bilan renvoie aux chapitres, les records suivent le consentement.
abstract class _BookState<T extends BookGame> extends _GameState<T>
    with _BookRules<T> {}

mixin _BookRules<T extends BookGame> on _GameState<T> {
  BookPack get pack => widget.pack;
  final keys = FocusNode(debugLabel: 'jeu');
  bool spared = false;
  String _stop = '';
  int? _before;
  int _attempt = 0;
  Map<String, int> _records = const {};

  /// Clé, valeur et unité du record. Une clé vide : aucun record.
  String get slot;
  int get mark;
  String get unit;

  /// Origine de chaque réponse à revoir.
  Iterable<Origin> get slips;

  /// Remplace la question vue avant la pause. Faux s’il n’y a pas de réserve.
  bool swap();

  /// Compte la question vue avant la pause comme sans réponse.
  void forfeit();

  /// Vrai si une question est visible et attend sa réponse.
  bool get exposed => !reading;

  /// Choix 1 à 5, ou −1.
  void onKey(int choice, String character) {}
  void onEnter() {}

  String get _slot =>
      slot.isEmpty ? '' : BookRecords.slot(slot, pack, counting);

  @override
  void initState() {
    super.initState();
    _loadRecords();
  }

  Future<void> _loadRecords() async {
    try {
      final all = await BookRecords.all();
      if (mounted) setState(() => _records = all);
    } catch (_) {
      // Sans stockage lisible, le jeu reste entier, sans record.
    }
  }

  @override
  void dispose() {
    keys.dispose();
    super.dispose();
  }

  @override
  bool get strict => true;
  @override
  String get recordSubject => pack.book.subject;
  @override
  String get pauseText => 'Le chronomètre est arrêté. $_stop';

  @override
  void start() {
    spared = false;
    _before = null;
    _attempt++;
    super.start();
    keys.requestFocus();
  }

  @override
  void interrupted() {
    if (!exposed) {
      _stop = 'Reprends quand tu es prêt.';
    } else if (!spared && swap()) {
      spared = true;
      _stop =
          'La question que tu voyais est remplacée. À la prochaine interruption, la question en cours comptera comme sans réponse.';
    } else {
      forfeit();
      _stop =
          'La question que tu voyais compte comme sans réponse. Tu verras sa correction en reprenant.';
    }
  }

  @override
  Future<void> onFinished() async {
    final key = _slot, attempt = _attempt;
    if (key.isEmpty) return;
    try {
      final before = await BookRecords.submit(key, mark);
      if (!mounted || attempt != _attempt) return;
      setState(() => _before = before);
      await _loadRecords();
    } catch (_) {
      // Le bilan reste affiché, sans record.
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || ended || paused || _asking) {
      return KeyEventResult.ignored;
    }
    // Un bouton choisi avec Tab garde sa propre touche Entrée.
    if (node.hasPrimaryFocus &&
        (event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.numpadEnter)) {
      onEnter();
      return KeyEventResult.handled;
    }
    final c = (event.character ?? '').toLowerCase();
    if (c.isEmpty || !exposed) return KeyEventResult.ignored;
    final digit = '12345'.contains(c)
        ? '12345'.indexOf(c)
        : '&é"\'('.contains(c)
            ? '&é"\'('.indexOf(c)
            : -1;
    onKey(digit, c);
    return KeyEventResult.ignored;
  }

  Widget play(List<Widget> children) => Focus(
      focusNode: keys,
      autofocus: true,
      onKeyEvent: _onKey,
      child: page(children));

  @override
  Widget? options(BuildContext context) {
    final best = _slot.isEmpty ? null : _records[_slot];
    return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              '${pack.book.subject} · ${pack.chapter?.title ?? 'Tout le livre'}',
              style: _strong),
          if (best != null && best > 0) ...[
            const SizedBox(height: 4),
            Text('Ton record : ${_some(best, unit)}',
                style: _strong.copyWith(color: jade))
          ]
        ]));
  }

  @override
  Widget? debrief(BuildContext context) {
    final before = _before;
    final counts = <String, (Origin, int)>{};
    for (final o in slips) {
      counts[o.label] = (o, (counts[o.label]?.$2 ?? 0) + 1);
    }
    final review = counts.values.toList()..sort((a, b) => b.$2.compareTo(a.$2));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (before != null && mark > 0)
        _panel([
          Row(children: [
            const Icon(Icons.emoji_events_outlined, color: iris),
            const SizedBox(width: 10),
            Expanded(
                child: Text(
                    mark > before
                        ? 'Nouveau record : ${_some(mark, unit)}'
                        : 'Cette partie : ${_some(mark, unit)}. Ton record : ${_some(before, unit)}.',
                    style: _strong))
          ])
        ]),
      if (review.isNotEmpty) ...[
        Padding(
            padding: const EdgeInsets.only(top: 22),
            child: Semantics(
                header: true,
                child: const Text('À revoir dans ton livre', style: _title))),
        for (final (origin, n) in review)
          _panel([
            Text(origin.label, style: _strong),
            Text('$n réponse${n < 2 ? '' : 's'} à revoir', style: _text),
            if (origin.chapter != null)
              _action(
                  'Revoir ce chapitre',
                  () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => ChapterRecap(
                          pack.book, origin.chapter!, pack.series))),
                  icon: Icons.menu_book_rounded,
                  quiet: true)
          ])
      ]
    ]);
  }
}

/// L’essentiel d’un chapitre, pour corriger ses erreurs avant de rejouer.
class ChapterRecap extends StatelessWidget {
  const ChapterRecap(this.book, this.chapter, this.series, {super.key});
  final Book book;
  final String series;
  final Chapter chapter;
  @override
  Widget build(BuildContext context) => Theme(
      data: _light,
      child: Scaffold(
          appBar: AppBar(title: Text(book.subject)),
          body: SafeArea(
              child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                          children: [
                            Semantics(
                                header: true,
                                child: Text(chapter.title, style: _title)),
                            _panel([
                              const Text('À retenir', style: _title),
                              for (final k in chapter.keep)
                                Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(k, style: _strong))
                            ], color: const Color(0xfff4f1ff)),
                            for (final s in chapter.sections)
                              for (final b in s.blocks)
                                if (const {
                                  'definition',
                                  'propriete',
                                  'formule',
                                  'methode',
                                  'attention'
                                }.contains(b.type))
                                  _panel([
                                    Text(
                                        b.title.isNotEmpty
                                            ? b.title
                                            : switch (b.type) {
                                                'definition' => 'Définition',
                                                'propriete' => 'Propriété',
                                                'formule' => 'Formule',
                                                'methode' => 'Méthode',
                                                _ => 'Erreur fréquente'
                                              },
                                        style: _strong),
                                    if (b.text.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(b.text, style: _text)
                                    ],
                                    for (final (i, item) in b.items.indexed)
                                      Padding(
                                          padding:
                                              const EdgeInsets.only(top: 6),
                                          child: Text(
                                              b.type == 'methode'
                                                  ? '${i + 1}. $item'
                                                  : item,
                                              style: _text))
                                  ]),
                            _panel([
                              const Text('Vocabulaire', style: _title),
                              for (final g in chapter.glossary) ...[
                                const SizedBox(height: 8),
                                Text(g.word, style: _strong),
                                Text(g.meaning, style: _text)
                              ]
                            ]),
                            _action(
                                'Lire le chapitre entier',
                                () => Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                        builder: (_) => ChapterReader(
                                            scope: LibraryScope(
                                                books: [book],
                                                exam: book.level,
                                                series: series),
                                            book: book,
                                            chapter: chapter))))
                          ]))))));
}

/// Une question et sa réponse, à choisir ou à taper.
class _AskCard extends StatefulWidget {
  const _AskCard(this.ask,
      {super.key,
      required this.order,
      required this.onAnswer,
      this.hidden = const {},
      this.hint = false});
  final Ask ask;
  final List<String> order;
  final Set<String> hidden;
  final bool hint;
  final ValueChanged<String> onAnswer;
  @override
  State<_AskCard> createState() => _AskCardState();
}

class _AskCardState extends State<_AskCard> {
  final input = TextEditingController();
  bool empty = false;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void send() {
    if (input.text.trim().isEmpty) {
      setState(() => empty = true);
    } else {
      widget.onAnswer(input.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final ask = widget.ask;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _panel([
        Semantics(
            liveRegion: true,
            child: Text(ask.question, style: _title.copyWith(fontSize: 19)))
      ]),
      if (widget.hint)
        _panel([
          const Text('Indice', style: _strong),
          const SizedBox(height: 4),
          Text(ask.hint, style: _text)
        ], color: const Color(0xfffff8e8), border: const Color(0xffecd59d)),
      if (ask.typed) ...[
        const SizedBox(height: 14),
        TextField(
            controller: input,
            autofocus: true,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => send(),
            onChanged: (_) {
              if (empty) setState(() => empty = false);
            },
            decoration: InputDecoration(
                labelText: 'Ta réponse',
                errorText:
                    empty ? 'Écris une réponse avant de valider.' : null)),
        _action('Valider ma réponse', send, icon: Icons.check_rounded)
      ] else
        for (final (i, o) in widget.order.indexed)
          if (!widget.hidden.contains(o))
            Padding(
                padding: const EdgeInsets.only(top: 10),
                child: _choice('ABCDE'[i], o, () => widget.onAnswer(o)))
    ]);
  }
}

/// Bouton de réponse avec sa touche de clavier.
Widget _choice(String letter, String text, VoidCallback? onPressed,
        {bool selected = false}) =>
    Semantics(
        selected: selected,
        child: OutlinedButton(
            key: ValueKey('reponse-$text'),
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
                backgroundColor:
                    selected ? const Color(0xffece8ff) : Colors.white,
                side: BorderSide(
                    color: selected ? iris : edge, width: selected ? 2 : 1),
                minimumSize: const Size(double.infinity, 56),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
            child: Row(children: [
              ExcludeSemantics(
                  child: selected
                      ? const Icon(Icons.check_rounded, size: 20, color: iris)
                      : Text(letter,
                          style: _strong.copyWith(color: iris, height: 1.2))),
              const SizedBox(width: 12),
              Expanded(child: Text(text, style: _strong))
            ])));

/// Série de questions : une réponse, sa correction, la suivante.
mixin _AskPlay<T extends BookGame> on _BookState<T> {
  List<Ask> asks = [], reserve = [];
  final given = <String?>[];
  List<String> order = const [];
  bool answered = false;

  /// La question affichée, ou celle qui vient d’être corrigée.
  Ask get ask => asks[answered ? given.length - 1 : given.length];
  bool rightAt(int i) {
    final g = given[i], a = asks[i];
    return g != null &&
        (a.typed
            ? acceptsAnswer(g, a.answer,
                subject: pack.book.subject, question: a.question)
            : g == a.answer);
  }

  int get right => [
        for (int i = 0; i < given.length; i++)
          if (rightAt(i)) i
      ].length;

  @override
  bool get reading => answered;
  @override
  Iterable<Origin> get slips => [
        for (int i = 0; i < given.length; i++)
          if (!rightAt(i)) asks[i].origin
      ];
  @override
  List<Learned> get learned => [
        for (int i = 0; i < given.length; i++)
          Learned(
              rightAt(i),
              asks[i].question,
              'Bonne réponse : ${asks[i].answer}',
              [
                if (!rightAt(i))
                  given[i] == null
                      ? 'Pas de réponse donnée.'
                      : 'Ta réponse : ${given[i]}',
                asks[i].note,
                asks[i].origin.label
              ].join('\n'))
      ];

  void lay() {
    answered = false;
    if (given.length >= asks.length) return;
    final a = asks[given.length];
    // « Les deux réponses », « ci-dessus » : l’ordre du livre a un sens.
    final fixed = a.binary && _fold(a.options.first) == 'vrai' ||
        a.options.any((o) =>
            _words('reponses?|ci-dessus|precedente?s?|les deux|aucune?')
                .hasMatch(_fold(o)));
    order = fixed ? a.options : (List.of(a.options)..shuffle(rng));
  }

  void answer(String? value) {
    if (phase != _Phase.playing || ended || answered) return;
    setState(() {
      given.add(value);
      answered = true;
    });
    top();
    keys.requestFocus();
  }

  @override
  void timeUp() => answer(null);

  bool get last => given.length >= asks.length;

  void next() {
    if (!answered) return;
    if (last) {
      finish();
      return;
    }
    top();
    setState(() {
      lay();
      rewind();
    });
    keys.requestFocus();
  }

  @override
  bool swap() {
    if (reserve.isEmpty) return false;
    final level = ask.level;
    final i = math.max(0, reserve.indexWhere((a) => a.level == level));
    asks[given.length] = reserve.removeAt(i);
    lay();
    rewind();
    return true;
  }

  @override
  void forfeit() => answer(null);

  Set<String> get hidden => const {};

  @override
  void onKey(int choice, String character) {
    if (answered || ask.typed) return;
    final truth = order.first == 'Vrai' ? 'vf'.indexOf(character) : -1;
    final i = truth >= 0
        ? truth
        : choice >= 0
            ? choice
            : 'abcde'.indexOf(character);
    if (i < 0 || i >= order.length || hidden.contains(order[i])) return;
    answer(order[i]);
  }

  @override
  void onEnter() => next();

  Widget correction(String action) {
    final a = ask, value = given.last, ok = rightAt(given.length - 1);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _verdict(
          ok,
          ok
              ? 'Exact !'
              : value == null
                  ? 'Pas de réponse à temps'
                  : 'Tu as répondu « $value »',
          [
            Text(a.question, style: _text),
            Text('Bonne réponse : ${a.answer}', style: _strong),
            Text(a.note, style: _text)
          ]),
      _action(action, next)
    ]);
  }
}

// ---------------------------------------------------------------------------

class SprintGame extends BookGame {
  SprintGame({super.key, required super.pack, super.random});
  @override
  State<SprintGame> createState() => _SprintState();
}

class _SprintState extends _BookState<SprintGame> with _AskPlay<SprintGame> {
  static const untimed = 15;
  int streak = 0, points = 0, best = 0;
  bool dropped = false;

  /// ×2 dès la troisième bonne réponse de suite, ×3 dès la sixième.
  static int factor(int streak) => streak >= 6
      ? 3
      : streak >= 3
          ? 2
          : 1;

  @override
  _Art get art => _Art.race;
  @override
  String get name => 'Course contre la montre';
  @override
  String get rule =>
      'Enchaîne les bonnes réponses. À partir de 3 de suite, tes points doublent ; à partir de 6, ils triplent. Une erreur arrête la série et montre l’explication.';
  @override
  int? get seconds => 90;
  @override
  String get slot => 'course';
  @override
  int get mark => points;
  @override
  String get unit => 'point';
  @override
  (int, int) get result => (right, given.length);
  @override
  void timeUp() => finish();
  @override
  String get advice => [
        '${_some(points, 'point')}, meilleure série : $best.',
        streak < given.length
            ? 'Relis les explications ci-dessous, puis rejoue pour allonger ta série.'
            : 'Ta série est complète. Essaie un autre chapitre.'
      ].join(' ');

  @override
  void deal() {
    final deck = dealAsks(rng, pack.choices);
    asks = timed ? deck : deck.take(untimed).toList();
    reserve = [];
    given.clear();
    streak = points = best = 0;
    lay();
  }

  @override
  void rewind() {
    // Une seule course de 90 secondes : le temps ne repart pas à zéro.
    if (given.isEmpty) super.rewind();
  }

  @override
  bool swap() {
    if (asks.length - given.length < 2) return false;
    asks.removeAt(given.length);
    lay();
    return true;
  }

  @override
  void answer(String? value) {
    if (phase != _Phase.playing || ended || answered) return;
    super.answer(value);
    if (!rightAt(given.length - 1)) {
      setState(() => streak = 0);
      return;
    }
    setState(() {
      streak++;
      best = math.max(best, streak);
      points += 10 * factor(streak);
    });
    next();
  }

  @override
  Widget board(BuildContext context) => play([
        progress(given.length - (answered && !counting ? 1 : 0),
            counting ? 0 : asks.length),
        const SizedBox(height: 10),
        Semantics(
            liveRegion: true,
            child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                children: [
                  Text(
                      given.isEmpty
                          ? 'À toi de jouer'
                          : streak == 0
                              ? 'Série arrêtée'
                              : 'Exact, série de $streak',
                      style: _text),
                  Text(
                      '${_some(points, 'point')}${factor(streak + 1) > 1 ? ' · prochaine ×${factor(streak + 1)}' : ''}',
                      style: _strong.copyWith(color: iris))
                ])),
        if (answered)
          correction(last ? 'Voir mon bilan' : 'Reprendre la course')
        else ...[
          AnimatedSwitcher(
              duration: _ms(context, 180),
              layoutBuilder: (child, _) => child ?? const SizedBox.shrink(),
              child: _AskCard(ask,
                  key: ValueKey(given.length), order: order, onAnswer: answer)),
          if (given.isNotEmpty)
            TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: finish,
                child: const Text('Terminer la partie'))
        ]
      ]);
}

// ---------------------------------------------------------------------------

class GrandQuiz extends BookGame {
  GrandQuiz({super.key, required super.pack, super.random});
  @override
  State<GrandQuiz> createState() => _QuizState();
}

enum Joker {
  half('50/50', Icons.filter_2_rounded),
  hint('Indice', Icons.lightbulb_outline_rounded),
  pass('Passer', Icons.skip_next_rounded);

  const Joker(this.label, this.icon);
  final String label;
  final IconData icon;
}

class _QuizState extends _BookState<GrandQuiz> with _AskPlay<GrandQuiz> {
  late final stage = quizLength(pack.asks.length) ~/ 3;
  late final needed = stage ~/ 2 + 1;
  final used = <Joker>{};
  Set<String> removed = {};
  bool hinted = false, landing = false;

  @override
  _Art get art => _Art.steps;
  @override
  String get name => 'Le Grand Quiz';
  @override
  String get rule =>
      '${stage == 5 ? 'Quinze' : 'Neuf'} questions de plus en plus difficiles, en trois paliers. Il faut $needed bonnes réponses sur $stage pour franchir un palier. Tu as trois jokers : 50/50, indice et passer.';
  @override
  int? get seconds => 30;
  @override
  String get timing =>
      '$seconds secondes par question. Le temps s’arrête pendant les corrections.';
  @override
  String get slot => 'quiz';
  @override
  int get mark => right;
  @override
  String get unit => 'bonne réponse';
  @override
  bool get reading => answered || landing;
  @override
  Set<String> get hidden => removed;
  @override
  (int, int) get result => (right, given.isEmpty ? 0 : asks.length);

  int inStage(int n) => [
        for (int i = n * stage;
            i < math.min(given.length, (n + 1) * stage);
            i++)
          if (rightAt(i)) i
      ].length;
  int get cleared => [
        for (int n = 0; n < 3; n++)
          if (inStage(n) >= needed) n
      ].length;

  @override
  String get advice {
    final weak = [
      for (int n = 0; n < 3; n++)
        if (inStage(n) < needed) n + 1
    ];
    return weak.isEmpty
        ? 'Les trois paliers sont franchis. Rejoue sans joker, ou change de chapitre.'
        : 'Paliers franchis : $cleared sur 3. Travaille d’abord le palier ${weak.first} : relis les explications, puis le chapitre indiqué.';
  }

  @override
  void deal() {
    final (deck, spare) = dealQuiz(rng, pack.asks);
    asks = deck;
    reserve = spare;
    given.clear();
    used.clear();
    landing = false;
    lay();
  }

  @override
  void lay() {
    super.lay();
    removed = {};
    hinted = false;
  }

  @override
  void next() {
    if (answered && !landing && !last && given.length % stage == 0) {
      top();
      setState(() => landing = true);
      return;
    }
    landing = false;
    super.next();
  }

  bool allows(Joker j) =>
      !used.contains(j) &&
      switch (j) {
        Joker.half => ask.options.length > 2,
        Joker.hint => ask.hint.isNotEmpty,
        Joker.pass => reserve.isNotEmpty
      };

  void spend(Joker j) {
    if (reading || paused || ended || !allows(j)) return;
    setState(() {
      used.add(j);
      switch (j) {
        case Joker.half:
          final wrong = ask.options.where((o) => o != ask.answer).toList()
            ..shuffle(rng);
          removed = wrong.skip(1).toSet();
        case Joker.hint:
          hinted = true;
        case Joker.pass:
          swap();
      }
    });
    keys.requestFocus();
  }

  Widget _jokers() {
    final why = [
      if (!used.contains(Joker.half) && !allows(Joker.half))
        '50/50 demande au moins trois choix.',
      if (!used.contains(Joker.hint) && !allows(Joker.hint))
        'Pas d’indice pour cette question.'
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 16),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final j in Joker.values)
          OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  backgroundColor: const Color(0xfff4f1ff)),
              onPressed: allows(j) ? () => spend(j) : null,
              icon: Icon(used.contains(j) ? Icons.check_rounded : j.icon),
              label: Text(used.contains(j) ? '${j.label} · utilisé' : j.label))
      ]),
      if (why.isNotEmpty)
        Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(why.join(' '), style: _text.copyWith(fontSize: 14)))
    ]);
  }

  Widget _steps() => Wrap(spacing: 8, runSpacing: 6, children: [
        for (int n = 0; n < 3; n++)
          Builder(builder: (_) {
            final over = given.length >= (n + 1) * stage;
            final won = inStage(n) >= needed;
            return Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(
                  won
                      ? Icons.star_rounded
                      : over
                          ? Icons.remove_circle_outline_rounded
                          : Icons.star_border_rounded,
                  size: 20,
                  color: won ? jade : _quiet),
              const SizedBox(width: 4),
              Text('Palier ${n + 1} · ${inStage(n)}/$stage',
                  style: _text.copyWith(fontSize: 14))
            ]);
          })
      ]);

  @override
  Widget board(BuildContext context) {
    final n = given.length ~/ stage - 1;
    return play([
      progress(given.length - (answered ? 1 : 0), asks.length),
      const SizedBox(height: 10),
      _steps(),
      if (landing) ...[
        _verdict(
            inStage(n) >= needed,
            inStage(n) >= needed
                ? 'Palier ${n + 1} franchi !'
                : 'Palier ${n + 1} à reprendre',
            [
              Text(
                  '${_some(inStage(n), 'bonne réponse')} sur $stage. ${n == 0 ? 'La suite demande d’appliquer le cours.' : 'Les dernières questions sont les plus exigeantes.'}',
                  style: _text)
            ]),
        _action('Continuer le quiz', next)
      ] else if (answered)
        correction(last ? 'Voir mon bilan' : 'Continuer')
      else ...[
        const SizedBox(height: 8),
        Text('Niveau ${ask.level} · ${askLevels[ask.level - 1]}',
            style: _strong.copyWith(color: iris)),
        _AskCard(ask,
            key: ValueKey((given.length, ask.question)),
            order: order,
            hidden: removed,
            hint: hinted,
            onAnswer: answer),
        _jokers()
      ]
    ]);
  }
}
