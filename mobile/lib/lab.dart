import 'dart:math' as math;

import 'package:flutter/material.dart';

typedef _Control = (String, double, double, int, double, String);

class _Experiment {
  final String title, intro, phase, note, question, why;
  final List<_Control> controls;
  final List<String> choices;
  final int correct;
  const _Experiment(this.title, this.intro, this.controls, this.phase,
      this.note, this.question, this.choices, this.correct, this.why);
}

const _models = {
  "lens": _Experiment(
      "Lentille convergente",
      "Règle la focale à 25 cm, puis déplace l’écran pour obtenir une tache de diamètre minimal.",
      [
        ("Focale f′", 10, 50, 40, 20, "cm"),
        ("Distance écran", 10, 50, 40, 30, "cm")
      ],
      "Trajet des rayons",
      "Lentille mince dans l’air. Un faisceau parallèle de 10 mm de diamètre converge en F′. L’échelle verticale est amplifiée. Le tracé est progressif, sans simulation de la vitesse de la lumière. Diffraction et aberrations négligées.",
      "Quelle est la vergence pour f′ = 20 cm ?",
      ["+5 δ", "+0,05 δ", "+20 δ"],
      0,
      "20 cm = 0,20 m. C = 1 / 0,20 = +5 dioptries."),
  "foodweb": _Experiment(
      "Réseau du manioc",
      "Réduis le nombre d’oiseaux à zéro. Compare les effectifs de chenilles au jour 30, à nombre de lézards constant.",
      [("Oiseaux", 0, 4, 4, 2, ""), ("Lézards", 0, 4, 4, 1, "")],
      "Jour",
      "Manioc → chenilles → oiseaux et lézards. La flèche signifie « est mangé par ». Modèle fictif à prédateurs fixes. Chaque jour, la variation relative des chenilles vaut 0,15 × (1 − effectif / 200) − 0,03 × oiseaux − 0,02 × lézards. Les hypothèses et les paramètres demanderaient une vérification sur le terrain.",
      "Qui consomme directement le manioc dans ce modèle ?",
      ["Le lézard", "La chenille", "L’oiseau"],
      1,
      "La chenille se nourrit des feuilles. L’oiseau et le lézard sont ici ses prédateurs."),
  "ohm": _Experiment(
      "Circuit en courant continu",
      "Double la résistance à tension constante. Observe le courant et la puissance dissipée.",
      [
        ("Tension U", 0, 12, 12, 6, "V"),
        ("Résistance R", 10, 100, 18, 20, "Ω")
      ],
      "Position des repères",
      "Source et ampèremètre idéaux, conducteur ohmique à température constante. Les points indiquent le sens conventionnel du courant. Leur vitesse est illustrative.",
      "À 6 V, quel courant traverse 20 Ω ?",
      ["0,03 A", "0,30 A", "3,00 A"],
      1,
      "I = U / R = 6 / 20 = 0,30 A."),
  "projectile": _Experiment(
      "Trajectoire et énergie",
      "Lance une balle à 30°, puis à 60°, à vitesse initiale identique. Compare la portée et la hauteur maximale.",
      [
        ("Vitesse initiale", 10, 24, 14, 20, "m/s"),
        ("Angle de tir", 15, 75, 60, 45, "°")
      ],
      "Temps de vol",
      "Masse de 1 kg, sol horizontal, sans frottement. g = 9,81 m/s². Énergie potentielle nulle au sol. Les composantes horizontale et verticale de la vitesse sont représentées par des flèches.",
      "À vitesse initiale donnée, quel angle maximise la portée sur ce terrain ?",
      ["30°", "60°", "45°"],
      2,
      "La portée vaut v₀² sin(2θ) / g. Le sinus atteint 1 pour 2θ = 90°."),
  "derivative": _Experiment(
      "Pente de la tangente",
      "Fais glisser le point sur la courbe de f(x) = x³ − ax. Repère les deux tangentes horizontales.",
      [("Coefficient a", 1, 5, 4, 4, "")],
      "Abscisse x",
      "La droite orange est tangente à la courbe bleue. Les deux points blancs correspondent à x = ±√(a/3). Unités graphiques différentes sur les deux axes.",
      "Pour a = 4, que vaut la dérivée en x = 2 ?",
      ["8", "0", "12"],
      0,
      "f′(x) = 3x² − a, donc f′(2) = 3 × 4 − 4 = 8."),
};

String _n(double v, [int digits = 2]) =>
    (v.abs() < 0.5 * math.pow(10, -digits) ? 0.0 : v)
        .toStringAsFixed(digits)
        .replaceAll('.', ',')
        .replaceAll('-', '−');

/// Measurements in SI units. Phase is normalized to the displayed interval.
class LabFrame {
  final String model;
  final double a, b, phase;
  late final double duration;
  late final double power, diameter;
  late final int day;
  late final List<double> counts;
  late final String cursor;
  late final List<String> values;
  late final double x,
      y,
      vx,
      vy,
      range,
      height,
      slope,
      current,
      kinetic,
      potential;

  LabFrame(this.model, this.a, this.b, this.phase) {
    switch (model) {
      case 'lens':
        duration = 4;
        cursor = '${_n(100 * phase, 0)} %';
        power = 100 / a;
        diameter = 10 * (1 - b / a).abs();
        values = [
          'C = 1/f′ = +${_n(power)} dioptries',
          'Tache sur l’écran · ${_n(diameter)} mm',
          b == a
              ? 'Écran au foyer F′'
              : b < a
                  ? 'Écran avant F′'
                  : 'Écran après F′'
        ];
        break;
      case 'foodweb':
        duration = 9;
        day = (phase * 30).round();
        cursor = day.toString();
        counts = [50];
        for (int i = 0; i < 30; i++) {
          final c = counts[i];
          counts.add(c * (1 + .15 * (1 - c / 200) - .03 * a - .02 * b));
        }
        values = [
          'Chenilles au jour $day ≈ ${_n(counts[day], 0)}',
          'Départ · 50  /  Jour 30 ≈ ${_n(counts[30], 0)}'
        ];
        break;
      case 'ohm':
        current = a / b;
        duration = current == 0 ? double.infinity : 1.2 / current;
        cursor = '${_n(100 * phase, 0)} %';
        values = [
          'I = U/R = ${_n(current, 3)} A',
          'P = UI = ${_n(a * current, 3)} W'
        ];
        break;
      case 'projectile':
        const g = 9.81;
        final angle = b * math.pi / 180;
        vx = a * math.cos(angle);
        final initialY = a * math.sin(angle);
        duration = 2 * initialY / g;
        final time = phase * duration;
        vy = initialY - g * time;
        x = vx * time;
        y = 0.5 * g * time * (duration - time);
        range = vx * duration;
        height = initialY * initialY / (2 * g);
        kinetic = (vx * vx + vy * vy) / 2;
        potential = g * y;
        cursor = '${_n(time)} s';
        values = [
          'x = ${_n(x)} m · y = ${_n(y)} m',
          'vₓ = ${_n(vx)} m/s · vᵧ = ${_n(vy)} m/s',
          'Portée ${_n(range)} m · Sommet ${_n(height)} m',
          'Ec = ${_n(kinetic)} J · Eₚ = ${_n(potential)} J',
          'Énergie totale ${_n(kinetic + potential)} J'
        ];
        break;
      case 'derivative':
        x = 4 * phase - 2;
        y = x * x * x - a * x;
        slope = 3 * x * x - a;
        duration = 8;
        cursor = _n(x);
        values = [
          'f(x) = ${_n(y)}',
          'f′(x) = ${_n(slope)}',
          'Tangente horizontale en x ≈ ±${_n(math.sqrt(a / 3), 3)}'
        ];
        break;
      default:
        throw ArgumentError.value(model);
    }
  }
}

class ScienceLab extends StatelessWidget {
  final String model;
  const ScienceLab({super.key, required this.model});
  @override
  Widget build(BuildContext context) => _models.containsKey(model)
      ? _ExperimentView(key: ValueKey(model), model: model)
      : const Text('Simulation incompatible.');
}

class _ExperimentView extends StatefulWidget {
  final String model;
  const _ExperimentView({super.key, required this.model});
  @override
  State<_ExperimentView> createState() => _ExperimentState();
}

class _ExperimentState extends State<_ExperimentView>
    with SingleTickerProviderStateMixin {
  late final _Experiment config = _models[widget.model]!;
  late final AnimationController clock = AnimationController(
      vsync: this, animationBehavior: AnimationBehavior.preserve);
  late List<double> parameters = config.controls.map((c) => c.$5).toList();
  String feedback = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Une page masquée ou un mouvement réduit arrêtent la lecture en cours.
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.of(context) ||
        !Visibility.of(context)) {
      clock.stop();
    }
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  void play(LabFrame sample) {
    setState(() {
      if (MediaQuery.disableAnimationsOf(context)) {
        clock.stop();
        // Dixièmes entiers, sinon le dernier pas s’arrête juste avant 100 %.
        clock.value =
            clock.value >= 1 ? 0 : ((clock.value * 10 + 1e-6).floor() + 1) / 10;
      } else if (clock.isAnimating) {
        clock.stop();
      } else {
        if (clock.value == 1) clock.reset();
        clock.duration =
            Duration(microseconds: (sample.duration * 1000000).round());
        if (widget.model == 'ohm') {
          clock.repeat();
        } else {
          clock.forward();
        }
      }
    });
  }

  void reset() {
    setState(() {
      clock.reset();
      parameters = config.controls.map((c) => c.$5).toList();
      feedback = '';
    });
  }

  Widget control(int i) {
    final c = config.controls[i];
    final value = '${parameters[i].round()} ${c.$6}';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${c.$1} · $value'),
      Slider(
          min: c.$2,
          max: c.$3,
          divisions: c.$4,
          value: parameters[i],
          semanticFormatterCallback: (_) => '${c.$1} $value',
          onChanged: (v) => setState(() {
                clock.stop();
                parameters[i] = v.roundToDouble();
              })),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(config.title, style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      Text(config.intro),
      const SizedBox(height: 12),
      AnimatedBuilder(
          animation: clock,
          builder: (context, child) {
            final sample = LabFrame(
                widget.model, parameters.first, parameters.last, clock.value);
            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: RepaintBoundary(
                          child: AspectRatio(
                              aspectRatio: 360 / 210,
                              child: Semantics(
                                  image: true,
                                  label: 'Schéma · ${config.title}',
                                  child: CustomPaint(
                                      painter: _Diagram(sample)))))),
                  Container(
                      decoration: BoxDecoration(
                          color: const Color(0xffedf3ff),
                          borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(sample.values.join('\n'),
                          style: const TextStyle(
                              color: Color(0xff152b57),
                              fontWeight: FontWeight.w600))),
                  if (child != null) child,
                  Text('${config.phase} · ${sample.cursor}'),
                  Slider(
                      value: clock.value,
                      divisions: 1000,
                      semanticFormatterCallback: (_) =>
                          '${config.phase} ${sample.cursor}',
                      onChanged: (v) => setState(() {
                            clock.value = v;
                          })),
                  Wrap(spacing: 8, children: [
                    FilledButton(
                        onPressed: sample.duration.isFinite
                            ? () => play(sample)
                            : null,
                        child: Text(MediaQuery.disableAnimationsOf(context)
                            ? "Pas à pas"
                            : clock.isAnimating
                                ? 'Pause'
                                : clock.value == 1
                                    ? 'Rejouer'
                                    : 'Animer')),
                    OutlinedButton(
                        onPressed: reset, child: const Text('Réinitialiser'))
                  ])
                ]);
          },
          child: Column(children: [
            for (int i = 0; i < parameters.length; i++) control(i)
          ])),
      const SizedBox(height: 12),
      Text(config.note),
      ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Teste ta compréhension'),
          children: [
            Text(config.question),
            Wrap(spacing: 6, children: [
              for (final entry in config.choices.asMap().entries)
                OutlinedButton(
                    onPressed: () => setState(() {
                          feedback = (entry.key == config.correct
                                  ? 'Exact ! '
                                  : 'À revoir. ') +
                              config.why;
                        }),
                    child: Text(entry.value)),
            ]),
            Semantics(
                liveRegion: true,
                child: AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 300),
                    child: feedback.isEmpty
                        ? const SizedBox.shrink()
                        : Container(
                            key: ValueKey(feedback),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                                color: feedback.startsWith("Exact")
                                    ? const Color(0xffdcf9ed)
                                    : const Color(0xffffedd0),
                                borderRadius: BorderRadius.circular(16)),
                            child: Text(feedback,
                                style: const TextStyle(
                                    color: Color(0xff162348), height: 1.45)))))
          ]),
    ]);
  }
}

class _Diagram extends CustomPainter {
  final LabFrame s;
  const _Diagram(this.s);
  static const blue = Color(0xff83dafa),
      white = Color(0xfff8fafc),
      amber = Color(0xffffbe64),
      dim = Color(0xffa4b8d2),
      grid = Color(0xff344262),
      navy = Color(0xff111e40);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 360, size.height / 210);
    canvas.clipRect(const Rect.fromLTWH(0, 0, 360, 210));
    const field = Rect.fromLTWH(0, 0, 360, 210);
    canvas.drawRect(
        field,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xff152047),
                Color(0xff10294b),
                Color(0xff181d46)
              ]).createShader(field));
    final speck = Paint()..color = const Color(0x21a3bfff);
    for (int j = 0; j < 14; j++) {
      for (int i = 0; i < 24; i++) {
        canvas.drawCircle(Offset(7 + i * 15.0, 7 + j * 15.0), .65, speck);
      }
    }
    Paint stroke(Color c, double w) => Paint()
      ..color = c
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    void line(double x, double y, double u, double v,
        [Color color = white, double width = 2]) {
      canvas.drawLine(Offset(x, y), Offset(u, v), stroke(color, width));
    }

    void dot(double x, double y, double radius, Color color) {
      if (radius <= 6) {
        final halo = Rect.fromCircle(center: Offset(x, y), radius: radius * 3);
        canvas.drawOval(
            halo,
            Paint()
              ..shader = RadialGradient(colors: [
                color.withValues(alpha: .5),
                color.withValues(alpha: 0)
              ]).createShader(halo));
      }
      canvas.drawCircle(Offset(x, y), radius, Paint()..color = color);
    }

    void text(String label, double x, double y, [Color color = dim]) {
      final p = TextPainter(
          text: TextSpan(
              text: label,
              style: TextStyle(
                  fontFamily: "Roboto",
                  fontFamilyFallback: const ["DejaVu"],
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: color)),
          textDirection: TextDirection.ltr)
        ..layout();
      p.paint(canvas, Offset(x - p.width / 2, y - p.height * .8));
      p.dispose();
    }

    void arrow(double x, double y, double dx, double dy) {
      if (dx * dx + dy * dy < 16) return;
      final theta = math.atan2(dy, dx), u = x + dx, v = y + dy;
      line(x, y, u, v, amber);
      for (final angle in [theta - .5, theta + .5]) {
        line(u, v, u - 5 * math.cos(angle), v - 5 * math.sin(angle), amber);
      }
    }

    if (s.model == 'lens') {
      final screen = 108 + s.b * 4.5, focus = 108 + s.a * 4.5;
      line(12, 105, 348, 105, dim, 1);
      final lens = Path()
        ..moveTo(108, 30)
        ..quadraticBezierTo(80, 105, 108, 180)
        ..quadraticBezierTo(136, 105, 108, 30)
        ..close();
      canvas.drawPath(lens, Paint()..color = blue.withValues(alpha: .24));
      line(108, 30, 108, 180, blue, 4);
      for (final d in [-1.0, 1.0]) {
        line(108, 30, 108 + 10 * d, 44, blue, 3);
        line(108, 180, 108 + 10 * d, 166, blue, 3);
      }
      line(screen, 20, screen, 190, white, 3);
      for (final h in [-20.0, -10.0, 0.0, 10.0, 20.0]) {
        line(12, 105 + h, 108, 105 + h, amber, 1.4);
        line(108, 105 + h, screen, 105 + h * (1 - s.b / s.a), amber, 1.4);
        final x = 12 + (screen - 12) * s.phase;
        dot(x, 105 + h * (1 - math.max(0.0, x - 108) / (4.5 * s.a)), 3, white);
      }
      dot(focus, 105, 4, blue);
      text('F′', focus + 10, 94, blue);
      text('O', 99, 122, blue);
      text('Écran', screen, 16, white);
      text('Lentille', 108, 202, blue);
    } else if (s.model == 'foodweb') {
      text('Manioc', 35, 42, white);
      text('Chenilles', 160, 42, white);
      text('Oiseaux × ${s.a.round()}', 298, 25, white);
      text('Lézards × ${s.b.round()}', 298, 61, white);
      arrow(68, 37, 50, 0);
      if (s.a > 0) arrow(201, 37, 43, -16);
      if (s.b > 0) arrow(201, 37, 43, 19);
      double px(int i) => 36.0 + i * 10;
      double py(double value) => 178 - value * .45;
      for (final count in [0.0, 100.0, 200.0]) {
        line(36, py(count), 336, py(count), grid, 1);
        text(count.toStringAsFixed(0), 16, py(count) + 4);
      }
      text('Chenilles', 75, 82);
      text('Jour', 183, 202);
      for (final day in [0, 10, 20, 30]) {
        text(day.toString(), px(day), 197);
      }
      for (int i = 1; i <= 30; i++) {
        line(px(i - 1), py(s.counts[i - 1]), px(i), py(s.counts[i]),
            i <= s.day ? blue : dim, i <= s.day ? 3 : 1);
      }
      dot(px(s.day), py(s.counts[s.day]), 5, amber);
    } else if (s.model == 'ohm') {
      line(45, 50, 315, 50);
      line(315, 50, 315, 165);
      line(315, 165, 45, 165);
      line(45, 50, 45, 99);
      line(45, 113, 45, 165);
      line(26, 99, 64, 99, amber, 4);
      line(36, 113, 54, 113, blue, 4);
      text('+', 22, 88, amber);
      text('−', 22, 128, blue);
      text('U', 73, 110);
      text('R', 180, 24);
      canvas.drawRect(
          const Rect.fromLTWH(135, 37, 90, 26), Paint()..color = amber);
      text('P = UI', 180, 55, navy);
      dot(315, 106, 20, blue);
      dot(315, 106, 17, navy);
      text('A', 315, 111, white);
      if (s.current > 0) {
        for (int i = 0; i < 3; i++) {
          final x = (i + s.phase) * 30;
          dot(45 + x, 50, 4, blue);
          dot(225 + x, 50, 4, blue);
          for (int j = 0; j < 3; j++) {
            dot(315 - x - j * 90, 165, 4, blue);
          }
        }
        arrow(60, 30, 50, 0);
        text('I', 85, 20, amber);
      } else {
        text('I = 0', 85, 30);
      }
      text('Ampèremètre', 281, 195);
    } else if (s.model == 'projectile') {
      for (int i = 0; i <= 6; i++) {
        if (i.isEven) {
          line(36, 172.0 - 25 * i, 336, 172.0 - 25 * i, grid, 1);
          text('${i * 5}', 16, 177.0 - 25 * i);
        }
        line(36.0 + 50 * i, 22, 36.0 + 50 * i, 172, grid, 1);
        text('${i * 10}', 36.0 + 50 * i, 191);
      }
      text('x (m)', 299, 205);
      text('y (m)', 44, 15);
      line(36, 172, 336, 172, dim);
      line(36, 22, 36, 172, dim);
      final path = Path()
        ..moveTo(36, 172)
        ..quadraticBezierTo(
            36 + s.range * 2.5, 172 - 10 * s.height, 36 + s.range * 5, 172);
      canvas.drawPath(path, stroke(blue, 2.5));
      final x = 36 + s.x * 5, y = 172 - s.y * 5;
      // Trail points use the same ballistic trajectory at earlier times.
      for (int i = 1; i <= 8; i++) {
        final phase = s.phase - i * .017;
        if (phase <= 0) break;
        final previous = Offset(36 + s.range * 5 * phase,
            172 - 20 * s.height * phase * (1 - phase));
        canvas.drawCircle(previous, 4 - i * .35,
            Paint()..color = amber.withValues(alpha: 1 - i * .11));
      }
      arrow(x, y, s.vx * 1.35, 0);
      arrow(x, y, 0, -s.vy * 1.35);
      dot(x, y, 6, amber);
    } else {
      double px(double x) => 180 + x * 76;
      double py(double y) => 105 - y * 11;
      double f(double x) => x * x * x - s.a * x;
      for (int i = -2; i <= 2; i++) {
        final x = px(i.toDouble());
        line(x, 14, x, 196, i == 0 ? dim : grid, 1);
        if (i != 0) text(_n(i.toDouble(), 0), x, 123);
      }
      for (int i = -8; i <= 8; i += 2) {
        final y = py(i.toDouble());
        line(28, y, 332, y, i == 0 ? dim : grid, 1);
        if (i != 0) text(_n(i.toDouble(), 0), 14, y + 4);
      }
      text('x', 346, 109);
      text('y', 194, 13);
      final path = Path()..moveTo(px(-2), py(f(-2)));
      for (int i = 1; i <= 200; i++) {
        final x = -2 + i / 50;
        path.lineTo(px(x), py(f(x)));
      }
      canvas.drawPath(path, stroke(blue, 3));
      line(px(-2), py(s.y + s.slope * (-2 - s.x)), px(2),
          py(s.y + s.slope * (2 - s.x)), amber);
      for (final x in [-math.sqrt(s.a / 3), math.sqrt(s.a / 3)]) {
        dot(px(x), py(f(x)), 4, white);
      }
      dot(px(s.x), py(s.y), 6, amber);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Diagram oldDelegate) => oldDelegate.s != s;
}
