part of 'practice.dart';

/// Formats auto-évalués : aucune note, aucun enregistrement.
typedef _Flip = ({String chapter, String prompt, String answer});

typedef _Task = ({
  String chapter,
  String label,
  String prompt,
  String reminder,
  String example
});

Iterable<(String, List<Map>)> _lessons(List<Map<String, dynamic>> rows) sync* {
  for (final row in rows) {
    final doc = row['content'] ?? row;
    if (doc is! Map || doc['blocks'] is! List) continue;
    yield (
      _value(doc['title']),
      (doc['blocks'] as List)
          .whereType<Map>()
          .where((b) => b['data'] is Map)
          .toList()
    );
  }
}

List<_Flip> _collectFlips(List<Map<String, dynamic>> rows) => {
      for (final (chapter, blocks) in _lessons(rows))
        for (final b in blocks)
          if (b['type'] == 'card' &&
              _value(b['data']['text']).isNotEmpty &&
              _value(b['data']['answer']).isNotEmpty)
            (
              chapter: chapter,
              prompt: _value(b['data']['text']),
              answer: _value(b['data']['answer'])
            )
    }.toList();

List<_Task> _collectTasks(List<Map<String, dynamic>> rows) {
  final result = <_Task>{};
  for (final (chapter, blocks) in _lessons(rows)) {
    List<String> all(String type) => [
          for (final b in blocks)
            if (b['type'] == type && _value(b['data']['text']).isNotEmpty)
              _value(b['data']['text'])
        ];
    final reminder = [
      for (final type in ['summary', 'definition', 'text', 'objective'])
        ...all(type)
    ].firstOrNull;
    final example = all('example').join('\n\n');
    // Sans repère dans la leçon, l’élève n’aurait rien à comparer.
    if (reminder == null && example.isEmpty) continue;
    void add(String label, String prompt) => result.add((
          chapter: chapter,
          label: label,
          prompt: prompt,
          reminder: reminder ?? '',
          example: example
        ));
    final before = result.length;
    for (final text in all('guided')) {
      add('Avec un appui', text);
    }
    for (final text in all('practice')) {
      add('À toi de jouer', text);
    }
    if (result.length > before || example.isEmpty) continue;
    final situation = all('situation'), goal = all('objective');
    if (situation.isEmpty || goal.isEmpty) continue;
    add('Situation à explorer',
        '${situation.first}\n\nObjectif · ${goal.first}\n\nQuelle démarche proposes-tu ?');
  }
  return result.toList();
}

/// Session liée au compte et au parcours qui l’ont ouverte.
mixin _SelfStudy<T extends StatefulWidget> on _Pace<T> {
  final _owner = account.id, _track = study.label;
  final _scroll = ScrollController();
  bool _ended = false, _done = false;

  void _verify() {
    if (mounted &&
        (_owner != account.id || (_track.isNotEmpty && _track != study.label)))
      setState(() => _ended = true);
  }

  @override
  void initState() {
    super.initState();
    account.addListener(_verify);
    study.addListener(_verify);
  }

  @override
  void dispose() {
    account.removeListener(_verify);
    study.removeListener(_verify);
    release();
    _scroll.dispose();
    super.dispose();
  }

  /// Une étape à la fois, même si l’élève appuie deux fois.
  void _step(VoidCallback change) {
    if (held || _ended) return;
    hold();
    setState(change);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Widget _frame(String title, String subject, double progress, String leave,
          List<Widget> Function() children) =>
      LeaveGuard(
          active: !_done && !_ended,
          message: leave,
          child: Scaffold(
              backgroundColor: const Color(0xfff8f8fd),
              appBar: AppBar(
                  backgroundColor: Colors.white,
                  foregroundColor: _ink,
                  surfaceTintColor: Colors.white,
                  title: Text(title, style: _h.copyWith(fontSize: 19))),
              body: SafeArea(
                  child: Center(
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 760),
                          child: ListView(
                              controller: _scroll,
                              padding:
                                  const EdgeInsets.fromLTRB(16, 18, 16, 42),
                              children: [
                                if (_ended) ...[
                                  const Text('Session terminée', style: _h),
                                  _space,
                                  const Text(
                                      'Rouvre tes activités depuis ton compte.',
                                      style: _body)
                                ] else ...[
                                  Text(subject,
                                      style: _bold.copyWith(color: _purple)),
                                  const SizedBox(height: 10),
                                  if (!_done) ...[
                                    TweenAnimationBuilder<double>(
                                        tween: Tween(begin: 0, end: progress),
                                        duration: _time(350),
                                        builder: (_, v, __) =>
                                            LinearProgressIndicator(
                                                value: v,
                                                minHeight: 7,
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                                backgroundColor:
                                                    const Color(0xffe6e2fa),
                                                color: _purple)),
                                    _space,
                                  ],
                                  ...children(),
                                ]
                              ]))))));

  Duration _time(int ms) =>
      Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : ms);

  Widget _panel(List<Widget> children, {Color color = Colors.white}) =>
      Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: color == Colors.white ? _edge : color)),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children));

  Widget _action(String label, IconData icon, VoidCallback? action,
          {bool main = true}) =>
      FilledButton.icon(
          style: FilledButton.styleFrom(
              minimumSize: const Size(48, 54),
              backgroundColor: main ? _purple : _soft,
              foregroundColor: main ? Colors.white : _purple,
              textStyle: _bold.copyWith(fontSize: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18))),
          onPressed: action,
          icon: Icon(icon, size: 20),
          label: Text(label, textAlign: TextAlign.center));

  Widget _notice() => _panel([
        const Row(children: [
          Icon(Icons.self_improvement_rounded, color: _purple),
          SizedBox(width: 10),
          Expanded(child: Text('Ton propre bilan', style: _h))
        ]),
        const SizedBox(height: 8),
        const Text(
            'C’est une auto-évaluation, pas une note. Rien n’est enregistré.',
            style: _body)
      ], color: _soft);
}

class _FlipSession extends StatefulWidget {
  const _FlipSession({required this.cards, required this.subject});
  final List<_Flip> cards;
  final String subject;
  @override
  State<_FlipSession> createState() => _FlipSessionState();
}

class _FlipSessionState extends State<_FlipSession> with _Pace, _SelfStudy {
  late List<_Flip> _deck = widget.cards, _queue = _deck;
  final _known = <_Flip>{}, _missed = <_Flip>{};
  final _again = <_Flip>[];
  int _at = 0, _pass = 1;
  bool _shown = false;

  void _judge(bool known) => _step(() {
        final card = _queue[_at];
        if (known) {
          _known.add(card);
        } else {
          _missed.add(card);
          _again.add(card);
        }
        _shown = false;
        if (++_at < _queue.length) return;
        if (_again.isEmpty) {
          _done = true;
        } else {
          _queue = List.of(_again);
          _again.clear();
          _at = 0;
          _pass++;
        }
      });

  void _restart(List<_Flip> cards) => _step(() {
        _deck = List.of(cards)..shuffle();
        _queue = _deck;
        _known.clear();
        _missed.clear();
        _again.clear();
        _at = 0;
        _pass = 1;
        _shown = _done = false;
      });

  @override
  Widget build(BuildContext context) => _frame(
      'Cartes mémoire',
      widget.subject,
      _known.length / _deck.length,
      'Tu perdras le tri de tes cartes. Aucune note n’est en jeu.',
      _done ? _summary : _card);

  List<Widget> _card() {
    final card = _queue[_at];
    return [
      Text('Carte ${_at + 1} / ${_queue.length}', style: _bold),
      if (_pass > 1) ...[
        const SizedBox(height: 6),
        const Text('Tu reprends les cartes à revoir.', style: _body),
      ],
      const SizedBox(height: 12),
      _FlipCard(key: ValueKey((_pass, _at)), card: card, shown: _shown),
      _space,
      if (!_shown)
        _action('Retourner la carte', Icons.flip_rounded,
            () => _step(() => _shown = true))
      else ...[
        const Text('Sois honnête : avais-tu la bonne réponse en tête ?',
            style: _body, textAlign: TextAlign.center),
        const SizedBox(height: 10),
        _action('Je savais', Icons.check_rounded, () => _judge(true)),
        const SizedBox(height: 10),
        _action('À revoir', Icons.replay_rounded, () => _judge(false),
            main: false),
      ],
      const SizedBox(height: 8),
      if (_known.isNotEmpty || _missed.isNotEmpty)
        TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => _step(() => _done = true),
            child: const Text('Terminer maintenant')),
    ];
  }

  List<Widget> _summary() {
    final direct = _known.where((c) => !_missed.contains(c)).length;
    return [
      _notice(),
      _space,
      _panel([
        Text(
            direct > 1
                ? '$direct cartes sues dès le premier passage'
                : '$direct carte sue dès le premier passage',
            style: _bold),
        const SizedBox(height: 6),
        Text(
            _missed.isEmpty
                ? 'Aucune carte à revoir.'
                : '${_count(_missed.length, "carte")} à revoir au moins une fois',
            style: _body),
        for (final card in _missed) ...[
          const Divider(height: 26, color: _edge),
          if (card.chapter.isNotEmpty)
            Text(card.chapter, style: _bold.copyWith(color: _purple)),
          const SizedBox(height: 4),
          Text(card.prompt, style: _bold),
          const SizedBox(height: 4),
          Text(card.answer, style: _body),
        ]
      ]),
      _space,
      if (_missed.isNotEmpty) ...[
        _action('Reprendre ces cartes (${_missed.length})',
            Icons.replay_rounded, () => _restart(_missed.toList())),
        const SizedBox(height: 10),
      ],
      _action('Choisir une autre série', Icons.tune_rounded,
          () => Navigator.of(context).pop(),
          main: _missed.isEmpty),
    ];
  }
}

class _FlipCard extends StatelessWidget {
  const _FlipCard({super.key, required this.card, required this.shown});
  final _Flip card;
  final bool shown;

  Widget _face(String label, String text, Color color, IconData icon) =>
      Container(
          constraints: const BoxConstraints(minHeight: 230),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: _edge)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(icon, color: _purple, size: 20),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(label, style: _bold.copyWith(color: _purple)))
            ]),
            if (card.chapter.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(card.chapter, style: _body.copyWith(fontSize: 13)),
            ],
            const SizedBox(height: 18),
            Text(text, style: _h.copyWith(fontSize: 20)),
          ]));

  @override
  Widget build(BuildContext context) => _Enter(
      child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: shown ? 1 : 0),
          duration: Duration(
              milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 420),
          curve: Curves.easeInOutCubic,
          builder: (_, t, __) {
            final back = t >= .5;
            return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, .0012)
                  ..rotateY(math.pi * (back ? t - 1 : t)),
                child: back
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                            Semantics(
                                liveRegion: true,
                                child: _face('Réponse', card.answer, _soft,
                                    Icons.lightbulb_outline_rounded)),
                            const SizedBox(height: 10),
                            Text('Question · ${card.prompt}', style: _body)
                          ])
                    : _face('Réfléchis avant de retourner', card.prompt,
                        Colors.white, Icons.psychology_alt_outlined));
          }));
}

class _TaskSession extends StatefulWidget {
  const _TaskSession({required this.tasks, required this.subject});
  final List<_Task> tasks;
  final String subject;
  @override
  State<_TaskSession> createState() => _TaskSessionState();
}

class _TaskSessionState extends State<_TaskSession> with _Pace, _SelfStudy {
  final _draft = TextEditingController();
  final _drafts = <int, String>{};
  final _helped = <int>{}, _solved = <int>{};
  final _verdicts = <int, bool>{};
  late List<int> _todo = [for (int i = 0; i < widget.tasks.length; i++) i];
  int _rank = 0;
  int get _at => _todo[_rank];

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  void _go(int step) {
    FocusScope.of(context).unfocus();
    _rank = step;
    _draft.text = _drafts[_at] ?? '';
  }

  void _judge(bool ok) => _step(() {
        _verdicts[_at] = ok;
        if (_rank + 1 < _todo.length) {
          _go(_rank + 1);
        } else {
          FocusScope.of(context).unfocus();
          _done = true;
        }
      });

  @override
  Widget build(BuildContext context) => _frame(
      'Exercices guidés',
      widget.subject,
      _rank / _todo.length,
      'Tes brouillons seront effacés. Aucune note n’est en jeu.',
      _done ? _summary : _task);

  Widget _reveal(String button, IconData icon, Set<int> opened, String title,
          String text, [String? note]) =>
      Padding(
          padding: const EdgeInsets.only(top: 10),
          child: opened.contains(_at)
              ? Semantics(
                  liveRegion: true,
                  child: _Enter(
                      shift: 0,
                      child: _panel([
                        Text(title, style: _bold.copyWith(color: _purple)),
                        const SizedBox(height: 8),
                        Text(text, style: _body.copyWith(color: _ink)),
                        if (note != null) ...[
                          const SizedBox(height: 8),
                          Text(note, style: _body.copyWith(fontSize: 13))
                        ]
                      ], color: _soft)))
              : _action(button, icon, () => setState(() => opened.add(_at)),
                  main: false));

  List<Widget> _task() {
    final task = widget.tasks[_at];
    return [
      Text('Exercice ${_rank + 1} / ${_todo.length}', style: _bold),
      const SizedBox(height: 12),
      _Enter(
          key: ValueKey(_at),
          child: _panel([
            Text(
                [task.label, if (task.chapter.isNotEmpty) task.chapter]
                    .join(' · '),
                style: _bold.copyWith(color: _purple)),
            const SizedBox(height: 10),
            Text(task.prompt, style: _h.copyWith(fontSize: 19)),
            _space,
            TextField(
                controller: _draft,
                minLines: 4,
                maxLines: 12,
                onChanged: (v) => _drafts[_at] = v,
                decoration: const InputDecoration(
                    labelText: 'Mon brouillon',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder())),
            const SizedBox(height: 8),
            const Text(
                'Ton brouillon reste sur cet écran : il n’est ni enregistré ni corrigé.',
                style: _body),
          ])),
      if (task.reminder.isNotEmpty)
        _reveal('Voir une aide', Icons.lightbulb_outline_rounded, _helped,
            'Rappel de la leçon', task.reminder),
      if (task.example.isNotEmpty)
        _reveal(
            'Voir l’exemple de la leçon',
            Icons.menu_book_outlined,
            _solved,
            'Exemple de la leçon',
            task.example,
            'Compare surtout la démarche : les données peuvent différer de ton exercice.'),
      const SizedBox(height: 22),
      const Text('Comment ça s’est passé ?',
          style: _bold, textAlign: TextAlign.center),
      const SizedBox(height: 10),
      _action('J’ai réussi', Icons.check_rounded, () => _judge(true)),
      const SizedBox(height: 10),
      _action('À retravailler', Icons.replay_rounded, () => _judge(false),
          main: false),
      if (_rank > 0)
        TextButton.icon(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => _step(() => _go(_rank - 1)),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Exercice précédent')),
    ];
  }

  List<Widget> _summary() => [
        _notice(),
        _space,
        for (final (i, task) in widget.tasks.indexed) ...[
          _panel([
            Row(children: [
              Icon(
                  _verdicts[i] == true
                      ? Icons.check_circle
                      : Icons.replay_rounded,
                  color: _verdicts[i] == true ? _green : _berry),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(
                      _verdicts[i] == true
                          ? 'Réussi selon toi'
                          : 'À retravailler',
                      style: _bold))
            ]),
            const SizedBox(height: 8),
            if (task.chapter.isNotEmpty)
              Text(task.chapter, style: _bold.copyWith(color: _purple)),
            const SizedBox(height: 4),
            Text(task.prompt, style: _body),
            if ((_drafts[i] ?? '').trim().isNotEmpty) ...[
              const Divider(height: 24, color: _edge),
              Text('Mon brouillon', style: _bold),
              const SizedBox(height: 4),
              SelectableText(_drafts[i]!.trim(), style: _body),
            ]
          ]),
          const SizedBox(height: 10),
        ],
        if (_verdicts.containsValue(false)) ...[
          _action(
              'Reprendre les exercices à retravailler',
              Icons.replay_rounded,
              () => _step(() {
                    _done = false;
                    _todo = [
                      for (final e in _verdicts.entries)
                        if (!e.value) e.key
                    ]..sort();
                    _go(0);
                  })),
          const SizedBox(height: 10),
        ],
        _action('Choisir une autre série', Icons.tune_rounded,
            () => Navigator.of(context).pop(),
            main: !_verdicts.containsValue(false)),
      ];
}
