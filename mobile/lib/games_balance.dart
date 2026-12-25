part of 'games.dart';

class BalanceGame extends GameWidget {
  const BalanceGame(
      {super.key, required super.rows, required super.subject, super.random});
  @override
  State<BalanceGame> createState() => _BalanceState();
}

class _BalanceState extends _GameState<BalanceGame> {
  static const count = 4;
  final done = <(List<String>, int, bool)>[];
  List<String> trail = [];
  late Scale scale;
  bool slip = false;
  String message = '';
  int moves = 0;

  /// −1, 0 ou 1 : côté entraîné vers le bas par un geste impossible.
  double tilt = 0;

  @override
  _Art get art => _Art.balance;
  @override
  String get name => 'La balance';
  @override
  String get rule =>
      'Retire la même quantité des deux plateaux jusqu’à trouver la masse d’une boîte x. Une équation résolue sans geste impossible rapporte un point.';
  @override
  (int, int) get result => (done.where((e) => e.$3).length, done.length);
  @override
  String get recordSubject => 'Mathématiques';
  @override
  String get advice =>
      'Retirer ou partager de la même façon des deux côtés garde l’égalité vraie. Isole d’abord les boîtes x, puis partage.';
  @override
  List<Learned> get learned => [
        for (final (steps, x, ok) in done)
          Learned(ok, steps.first, 'x = $x', steps.join('\n'))
      ];

  @override
  void deal() {
    done.clear();
    _draw();
  }

  void _draw() {
    scale = Scale.draw(rng, done.length);
    trail = ['$scale'];
    slip = false;
    tilt = 0;
    message = 'Les deux plateaux sont en équilibre.';
  }

  void act(Scale? next, String success, String refusal, double lean) {
    if (ended || phase != _Phase.playing || scale.solved) return;
    setState(() {
      moves++;
      if (next == null) {
        slip = true;
        tilt = lean;
        message = refusal;
        return;
      }
      tilt = 0;
      scale = next;
      trail.add('$scale');
      message = success;
      if (scale.solved) done.add((List.of(trail), scale.d, !slip));
    });
  }

  void box() => act(
      scale.takeBox(),
      'Une boîte x retirée de chaque côté : l’équilibre est conservé.',
      'Il n’y a plus de boîte à droite. En retirer une seulement à gauche romprait l’équilibre.',
      1);
  void units(int n) => act(
      scale.takeUnits(n),
      '${_some(n, 'unité')} en moins de chaque côté : l’équilibre est conservé.',
      'Le plateau gauche n’a pas $n en réserve. Retirer $n seulement à droite romprait l’équilibre.',
      -1);
  void share() => act(
      scale.share(),
      '${trail.last} : partagé en ${scale.a} parts égales.',
      'Isole d’abord les boîtes à gauche et les unités à droite avant de partager.',
      0);

  void next() {
    if (done.length == count) {
      finish();
      return;
    }
    top();
    setState(_draw);
  }

  @override
  Widget board(BuildContext context) => page([
        progress(scale.solved ? done.length - 1 : done.length, count,
            unit: 'équation'),
        Semantics(
            label:
                'Balance. Plateau gauche : ${Scale.side(scale.a, scale.b)}. Plateau droit : ${Scale.side(scale.c, scale.d)}.',
            image: true,
            child: SizedBox(
                height: 210,
                child: TweenAnimationBuilder<double>(
                    key: ValueKey(moves),
                    tween: Tween(begin: 0, end: 1),
                    duration: _ms(context, 700),
                    builder: (_, v, __) {
                      // Oscillation amortie : le fléau revient à l’équilibre.
                      final swing = math.sin(v * math.pi * 3) * (1 - v);
                      return CustomPaint(
                          size: Size.infinite,
                          painter: _BalancePainter(
                              scale,
                              tilt == 0
                                  ? swing * .05 * (moves == 0 ? 0 : 1)
                                  : tilt * .16 * math.sin(v * math.pi)));
                    }))),
        Text('$scale',
            textAlign: TextAlign.center, style: _title.copyWith(fontSize: 26)),
        if (scale.solved) ...[
          _verdict(
              done.last.$3,
              done.last.$3
                  ? 'Une boîte pèse ${scale.d} : équation résolue !'
                  : 'x = ${scale.d}. Relis les gestes possibles.',
              [
                for (final s in trail) Text(s, style: _strong),
                Text(_check(trail.first, scale.d), style: _text)
              ]),
          _action(done.length == count ? 'Voir mon bilan' : 'Équation suivante',
              next)
        ] else ...[
          const SizedBox(height: 8),
          Semantics(
              liveRegion: true,
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(
                    slip && tilt != 0
                        ? Icons.warning_amber_rounded
                        : Icons.balance_rounded,
                    color: slip && tilt != 0 ? _berry : jade,
                    size: 20),
                const SizedBox(width: 8),
                Flexible(child: Text(message, style: _text))
              ])),
          _action('Retirer une boîte x de chaque côté', box,
              icon: Icons.remove_rounded, quiet: true),
          _action('Retirer 1 de chaque côté', () => units(1),
              icon: Icons.remove_rounded, quiet: true),
          if (scale.d >= 5)
            _action('Retirer 5 de chaque côté', () => units(5),
                icon: Icons.remove_rounded, quiet: true),
          _action('Partager en parts égales', share,
              icon: Icons.call_split_rounded)
        ]
      ]);

  String _check(String start, int x) {
    final sides = start.split(' = ');
    return 'Vérification avec x = $x : ${sides.map((s) => s.replaceAllMapped(RegExp(r'(\d*)x'), (m) => m[1]!.isEmpty ? '$x' : '${m[1]} × $x')).join(' = ')}.';
  }
}
