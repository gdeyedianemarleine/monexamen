import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'lab.dart';
import 'lab3d.dart';

const _titles = {
  'tir': 'Le vol d’une balle',
  'tangente': 'De la sécante à la tangente',
  'proportion': 'Le prix est-il proportionnel ?',
};

/// Closed lookup. A remote or unknown URI never becomes a player in offline mode.
Widget localMedia(Uri source, bool video) {
  for (final key in _titles.keys) {
    if (video &&
        source.toString() == 'https://monexamen.vercel.app/media/$key.mp4') {
      return _Capsule(key, key: ValueKey(key));
    }
  }
  return const Text('Ce média ne fait pas partie des animations embarquées.');
}

class OfflineAnimations extends StatefulWidget {
  const OfflineAnimations({super.key});
  @override
  State<OfflineAnimations> createState() => _AnimationsState();
}

class _AnimationsState extends State<OfflineAnimations> {
  String model = 'tir';
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Animations')),
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
                      children: [
                        const Text('Trois capsules hors ligne',
                            style: TextStyle(
                                fontSize: 22, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        Wrap(spacing: 6, children: [
                          for (final item in const {
                            'tir': 'Tir',
                            'tangente': 'Tangente',
                            'proportion': 'Prix'
                          }.entries)
                            ChoiceChip(
                                label: Text(item.value),
                                selected: model == item.key,
                                onSelected: (_) =>
                                    setState(() => model = item.key))
                        ]),
                        const SizedBox(height: 12),
                        _Capsule(model, key: ValueKey(model)),
                        const SizedBox(height: 20),
                        Text('À toi de manipuler',
                            style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 6),
                        FilledButton.icon(
                            icon: const Icon(Icons.view_in_ar),
                            label: const Text('Laboratoire 3D'),
                            onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                    builder: (_) => const Lab3D()))),
                        for (final item in const {
                          'projectile': 'Trajectoire et énergie',
                          'derivative': 'Pente de la tangente',
                          'lens': 'Lentille convergente',
                          'ohm': 'Circuit électrique',
                          'foodweb': 'Réseau du manioc'
                        }.entries)
                          Card(
                              child: ExpansionTile(
                                  title: Text(item.value),
                                  childrenPadding: const EdgeInsets.all(14),
                                  children: [ScienceLab(model: item.key)])),
                      ])))));
}

const _mint = Color(0xff73f4d6), _gold = Color(0xffffc47a);
const _captions = {
  'tir': [
    'La balle part à 6 m/s horizontalement et 10 m/s vers le haut. On néglige les frottements et on prend g = 10 m/s².',
    'Au sommet, après 1 s, la vitesse verticale est nulle. La balle avance encore à 6 m/s. Sa hauteur vaut 10 × 1 − 5 × 1² = 5 m.',
    'La pesanteur accélère la descente. La hauteur y = 10t − 5t² redevient nulle à t = 2 s.',
    'La portée horizontale vaut 6 × 2 = 12 m. Les deux moitiés de la trajectoire sont symétriques.',
  ],
  'tangente': [
    'Sur f(x) = x²/2, la sécante relie A(1 ; 0,5) à B(2 ; 2). Sa pente vaut (2 − 0,5) / (2 − 1) = 1,5.',
    'B se rapproche de A. Pour un écart h non nul entre les abscisses, la pente vaut [f(1 + h) − f(1)] / h = 1 + h/2.',
    'Quand h tend vers 0, la pente tend vers 1. C’est la dérivée en 1. On ne divise jamais par zéro.',
    'La tangente passe par A et monte d’une unité quand x augmente de 1. Son équation est y = 0,5 + (x − 1) = x − 0,5.',
  ],
  'proportion': [
    'Un cahier coûte 250 F CFA. Il n’y a ni frais fixes ni remise.',
    'Trois cahiers coûtent trois fois le prix d’un cahier. On multiplie la quantité par 250.',
    'Pour cinq cahiers, vérifie le prix par cahier. 1 250 ÷ 5 = 250, comme 750 ÷ 3 = 250.',
    'Pour six cahiers, on peut doubler le prix de trois cahiers. 750 × 2 = 1 500 F CFA. Vérifie avec 6 × 250.',
  ],
};

class _Capsule extends StatefulWidget {
  final String model;
  const _Capsule(this.model, {super.key});
  @override
  State<_Capsule> createState() => _CapsuleState();
}

class _CapsuleState extends State<_Capsule>
    with SingleTickerProviderStateMixin {
  late final clock =
      AnimationController(vsync: this, duration: const Duration(seconds: 24));
  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  void seek(double phase) => setState(() => clock.value = phase.clamp(0, 1));
  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final model = widget.model;
    return Container(
        decoration: BoxDecoration(
            color: const Color(0xff141933),
            borderRadius: BorderRadius.circular(24)),
        padding: const EdgeInsets.all(16),
        child: DefaultTextStyle(
            style: const TextStyle(
                fontSize: 16, height: 1.35, color: Colors.white),
            child: AnimatedBuilder(
                animation: clock,
                builder: (context, _) {
                  final t = clock.value * 4;
                  final stage = math.min(t.floor(), 3);
                  final scene = _Scene(model, t);
                  return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                            '${model == "proportion" ? "BEPC" : "BAC"}   •   Étape ${stage + 1} sur 4',
                            style: const TextStyle(
                                color: _mint, fontWeight: FontWeight.bold)),
                        Text(_titles[model]!,
                            style: const TextStyle(
                                fontSize: 20, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 10),
                        RepaintBoundary(
                            child: AspectRatio(
                                aspectRatio: 2,
                                child: CustomPaint(painter: scene))),
                        Text(scene.measure,
                            style: const TextStyle(
                                color: _gold, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 10),
                        Text(_captions[model]![stage]),
                        Slider(
                            value: clock.value,
                            activeColor: _mint,
                            semanticFormatterCallback: (v) =>
                                'Étape ${math.min(4, (v * 4).floor() + 1)} sur 4',
                            onChanged: seek),
                        Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              IconButton(
                                  color: Colors.white,
                                  tooltip: 'Étape précédente',
                                  onPressed: stage == 0
                                      ? null
                                      : () => seek((stage - 1) / 4),
                                  icon: const Icon(Icons.skip_previous)),
                              FilledButton(
                                  onPressed: () {
                                    if (reduced) {
                                      seek(stage == 3 ? 0 : (stage + 1) / 4);
                                      return;
                                    }
                                    setState(() {
                                      if (clock.isAnimating) {
                                        clock.stop();
                                      } else {
                                        if (clock.isCompleted) clock.reset();
                                        clock.forward();
                                      }
                                    });
                                  },
                                  child: Text(reduced
                                      ? (stage == 3 ? 'Rejouer' : 'Pas à pas')
                                      : clock.isAnimating
                                          ? 'Pause'
                                          : clock.isCompleted
                                              ? 'Rejouer'
                                              : 'Lire')),
                              IconButton(
                                  color: Colors.white,
                                  tooltip: 'Étape suivante',
                                  onPressed: stage == 3
                                      ? null
                                      : () => seek((stage + 1) / 4),
                                  icon: const Icon(Icons.skip_next)),
                            ])
                      ]);
                })));
  }
}

class _Scene extends CustomPainter {
  final String model;
  final double t;
  const _Scene(this.model, this.t);
  // Time is held at the summit and on landing to read the explanation.
  double get time => t < 1
      ? t
      : t <= 2
          ? 1
          : math.min(2, t - 1);
  double get h => (1 - 0.75 * (t - 1).clamp(0, 1)) * (1 - (t - 2).clamp(0, 1));
  int get count => t < 1
      ? 1
      : t < 2
          ? 3
          : t < 3
              ? 5
              : 6;
  String decimal(double n) => n.toStringAsFixed(2).replaceAll('.', ',');
  String get measure => switch (model) {
        'tir' =>
          't = ${decimal(time)} s   •   x = ${decimal(6 * time)} m   •   y = ${decimal(5 * time * (2 - time))} m',
        'tangente' => h == 0
            ? 'Tangente   •   pente = 1'
            : 'Sécante   •   pente ≈ ${decimal(1 + h / 2)}',
        _ => '$count × 250 = ${count * 250} F CFA'
      };
  @override
  bool shouldRepaint(_Scene old) => old.model != model || old.t != t;
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 340);
    c.clipRect(const Rect.fromLTWH(0, 0, 340, 170));
    final pen = Paint()..strokeCap = StrokeCap.round;
    void line(Offset a, Offset b, Color color, [double w = 2]) => c.drawLine(
        a,
        b,
        pen
          ..strokeWidth = w
          ..color = color);
    void dot(Offset a, Color color) {
      c.drawCircle(a, 9, pen..color = color.withAlpha(60));
      c.drawCircle(a, 5, pen..color = color);
    }

    void label(String s, double x, double y) {
      final p = TextPainter(
          text: TextSpan(
              text: s,
              style: const TextStyle(
                  fontSize: 14,
                  color: Colors.white,
                  fontWeight: FontWeight.bold)),
          textDirection: TextDirection.ltr)
        ..layout();
      p.paint(c, Offset(x, y));
      p.dispose();
    }

    if (model == 'proportion') {
      for (int i = 0; i < count; i++) {
        final x = 9.0 + 54 * i;
        final dy = 10 * (1 - ((t % 1) * 4).clamp(0, 1));
        final y = 32.0 + ((i == count - 1 && t < 4) ? dy : 0.0);
        c.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(x, y + 4, 44, 73), const Radius.circular(6)),
            pen..color = Colors.white);
        c.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(x, y, 44, 73), const Radius.circular(6)),
            pen
              ..color = const [
                Color(0xff6746f6),
                Color(0xff078877),
                Color(0xffa15827)
              ][i % 3]);
        for (int j = 0; j < 6; j++) {
          line(Offset(x - 2, y + 9 + 11 * j), Offset(x + 5, y + 9 + 11 * j),
              Colors.white, 1.5);
        }
        label('${i + 1}', x + 20, y + 20);
        label('250', x + 10, y + 82);
      }
    } else {
      const faint = Color(0xff333b60);
      for (int i = 0; i <= 12; i++) {
        line(Offset(30 + 23.0 * i, 10), Offset(30 + 23.0 * i, 140), faint, 1);
      }
      for (int j = 0; j <= 5; j++) {
        line(Offset(30, 140 - 23.0 * j), Offset(320, 140 - 23.0 * j), faint, 1);
      }
      final shot = model == 'tir';
      final axis = shot ? 30.0 : 168.0;
      line(Offset(axis, 10), Offset(axis, 145), Colors.white70, 1);
      line(const Offset(24, 140), const Offset(320, 140), Colors.white70, 1);
      label('0', axis - 10, 145);
      Offset point(double x) => shot
          ? Offset(30 + 138 * x, 140 - 115 * x * (2 - x))
          : Offset(168 + 69 * x, 140 - 27 * x * x);
      for (int i = 0; i < 128; i++) {
        final a = shot ? i / 64 : (i - 64) / 30;
        final b = a + (shot ? 1 / 64 : 1 / 30);
        line(point(a), point(b),
            shot && a > time ? const Color(0xff777caa) : _mint, 2.5);
      }
      if (shot) {
        final ball = point(time);
        line(ball, Offset(ball.dx, 140), _gold.withAlpha(140), 1);
        dot(ball, _gold);
        label('5 m', 0, 16);
        label('6 m', 154, 145);
        label('12 m', 284, 145);
      } else {
        Offset secant(double x) =>
            Offset(168 + 69 * x, 140 - 54 * (.5 + (x - 1) * (1 + h / 2)));
        line(secant(0), secant(2.4), _gold, 2.5);
        dot(point(1), Colors.white);
        label('A', 213, 88);
        label('1', 232, 145);
        if (h > .05) {
          dot(point(1 + h), _gold);
          label('B', point(1 + h).dx + 9, point(1 + h).dy - 5);
        }
        label('2', 302, 145);
      }
    }
    c.restore();
  }
}
