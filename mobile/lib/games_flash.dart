part of 'games.dart';

class CalcGame extends GameWidget {
  const CalcGame(
      {super.key, required super.rows, required super.subject, super.random});
  @override
  State<CalcGame> createState() => _CalcState();
}

class _CalcState extends _GameState<CalcGame> {
  static const untimed = 15;
  final log = <(Calc, Ratio)>[];
  final asked = <String>{};
  Calc? current;
  Ratio? wrong;
  late final (int, int) range = calcRange(study.exam);
  late int level = range.$1;
  int streak = 0;

  @override
  _Art get art => _Art.calc;
  @override
  String get name => 'Calcul éclair';
  @override
  String get rule =>
      'Calcule de tête et choisis le bon résultat. Trois réussites de suite augmentent la difficulté.';
  @override
  int? get seconds => 60;
  @override
  bool get reading => wrong != null;
  @override
  (int, int) get result =>
      (log.where((e) => e.$1.value == e.$2).length, log.length);
  @override
  String get recordSubject => 'Mathématiques';
  @override
  String get advice {
    final rules = {
      for (final (c, given) in log)
        if (c.value != given) c.rule
    };
    return rules.isEmpty
        ? 'Tes automatismes sont solides. Rejoue pour gagner en vitesse sans perdre en précision.'
        : rules.join(' ');
  }

  @override
  List<Learned> get learned => [
        for (final (c, given) in log)
          Learned(
              c.value == given,
              c.prompt,
              '= ${c.value}',
              c.value == given
                  ? ''
                  : 'Tu avais choisi $given. ${c.steps.join(' ; ')}.')
      ];

  @override
  void deal() {
    log.clear();
    asked.clear();
    wrong = null;
    level = range.$1;
    streak = 0;
    _draw();
  }

  void _draw() {
    Calc next = drawCalc(rng, level);
    for (int i = 0; i < 30 && asked.contains(next.prompt); i++) {
      next = drawCalc(rng, level);
    }
    asked.add(next.prompt);
    current = next;
  }

  void choose(Ratio value) {
    if (phase != _Phase.playing || ended || paused || reading) return;
    final ok = value == current!.value;
    setState(() {
      log.add((current!, value));
      if (ok) {
        if (++streak % 3 == 0) level = math.min(range.$2, level + 1);
      } else {
        streak = 0;
        level = math.max(range.$1, level - 1);
        wrong = value;
      }
    });
    if (ok) next();
  }

  void next() {
    if (!counting && log.length >= untimed) {
      finish();
      return;
    }
    top();
    setState(() {
      wrong = null;
      _draw();
    });
  }

  @override
  Widget board(BuildContext context) {
    final c = current!;
    return page([
      progress(log.length, counting ? 0 : untimed, unit: 'calcul'),
      const SizedBox(height: 10),
      Semantics(
          liveRegion: true,
          child: Text(
              'Niveau ${level - range.$1 + 1} · ${log.isEmpty ? 'À toi de jouer' : wrong != null ? 'À corriger' : streak == 0 ? 'Nouvelle série' : 'Exact, série de $streak'}',
              style: _text)),
      _panel([
        AnimatedSwitcher(
            duration: _ms(context, 200),
            child: SizedBox(
                key: ValueKey(c.prompt),
                width: double.infinity,
                child: Text(c.prompt,
                    textAlign: TextAlign.center,
                    style: _title.copyWith(fontSize: 30))))
      ]),
      if (wrong == null)
        for (final o in c.options)
          Padding(
              padding: const EdgeInsets.only(top: 10),
              child: OutlinedButton(
                  key: ValueKey('choix-$o'),
                  onPressed: () => choose(o),
                  style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 56)),
                  child: Text('$o', style: _title.copyWith(fontSize: 20))))
      else ...[
        _verdict(false, 'Tu as choisi $wrong. La réponse est ${c.value}.', [
          for (final s in c.steps) Text(s, style: _strong),
          Text(c.rule, style: _text)
        ]),
        _action('Continuer', next)
      ],
      if (wrong == null && log.isNotEmpty)
        TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: finish,
            child: const Text('Terminer la partie'))
    ]);
  }
}

class ClaimGame extends GameWidget {
  const ClaimGame(
      {super.key, required super.rows, required super.subject, super.random});
  @override
  State<ClaimGame> createState() => _ClaimState();
}

class _ClaimState extends _CourseGameState<ClaimGame> {
  List<Claim> claims = [];
  final given = <bool>[];
  bool answered = false;
  Claim get claim => claims[answered ? given.length - 1 : given.length];

  @override
  Map<String, List<Fact>> readBank() => claimBank(widget.rows);
  @override
  _Art get art => _Art.claims;
  @override
  String get name => 'Vrai ou faux ?';
  @override
  String get rule =>
      'Une question, une réponse proposée : est-elle vraie ou fausse ?';
  @override
  int? get seconds => 120;
  @override
  bool get reading => answered;
  @override
  (int, int) get result => (
        given.indexed.where((e) => claims[e.$1].truth == e.$2).length,
        given.isEmpty ? 0 : claims.length
      );
  @override
  String get advice => given.length < claims.length && given.isNotEmpty
      ? 'Le temps est écoulé : ${_some(claims.length - given.length, 'affirmation')} sans réponse. Rejoue sans chronomètre pour prendre le temps de lire.'
      : 'Avant de répondre, cherche la bonne réponse sans regarder la proposition. Tu éviteras de te laisser influencer.';
  @override
  List<Learned> get learned => [
        for (final (i, c) in claims.indexed)
          Learned(
              i < given.length && given[i] == c.truth,
              c.fact.question,
              c.proposal == null
                  ? 'C’est ${c.truth ? 'vrai' : 'faux'}.'
                  : 'Bonne réponse : ${c.fact.answer}',
              c.fact.note)
      ];

  @override
  void deal() {
    claims = drawClaims(rng, facts);
    given.clear();
    answered = false;
  }

  void judge(bool value) {
    if (phase != _Phase.playing || ended || paused || answered) return;
    setState(() {
      given.add(value);
      answered = true;
    });
  }

  void next() {
    if (given.length == claims.length) {
      finish();
      return;
    }
    top();
    setState(() => answered = false);
  }

  @override
  Widget board(BuildContext context) {
    final c = claim, ok = answered && given.last == c.truth;
    return page([
      progress(answered ? given.length - 1 : given.length, claims.length,
          unit: 'affirmation'),
      _panel([
        Text(c.fact.question,
            style:
                c.proposal == null ? _title.copyWith(fontSize: 19) : _strong),
        if (c.proposal != null) ...[
          const SizedBox(height: 12),
          const Text('Réponse proposée', style: _text),
          const SizedBox(height: 2),
          Text(c.proposal!, style: _title.copyWith(fontSize: 20, color: iris))
        ]
      ]),
      if (!answered)
        Row(children: [
          for (final (value, label, icon) in [
            (true, 'Vrai', Icons.check_rounded),
            (false, 'Faux', Icons.close_rounded)
          ]) ...[
            if (!value) const SizedBox(width: 12),
            Expanded(
                child: Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: FilledButton.icon(
                        onPressed: () => judge(value),
                        style: FilledButton.styleFrom(
                            backgroundColor: value ? jade : _berry,
                            minimumSize: const Size(48, 60)),
                        icon: Icon(icon),
                        label: Text(label))))
          ]
        ])
      else ...[
        _verdict(
            ok,
            '${ok ? 'Exact' : 'Pas tout à fait'} : c’est ${c.truth ? 'vrai' : 'faux'}.',
            [
              if (!c.truth && c.proposal != null)
                Text('Bonne réponse : ${c.fact.answer}', style: _strong),
              if (c.fact.note.isNotEmpty) Text(c.fact.note, style: _text)
            ]),
        _action(
            given.length == claims.length
                ? 'Voir mon bilan'
                : 'Affirmation suivante',
            next)
      ]
    ]);
  }
}
