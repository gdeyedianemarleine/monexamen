part of 'practice.dart';

/// The pilot moves one stage for each completed challenge. Reward currency is
/// independent of the lesson's grading scale.
class _Flight extends StatelessWidget {
  const _Flight(
      {required this.fraction,
      required this.stars,
      required this.streak,
      this.finished = false});
  final double fraction;
  final int stars, streak;
  final bool finished;
  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final title = finished ? 'Orion atteint !' : 'Mission Orion';
    return Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xff251841),
                  Color(0xff34217c),
                  Color(0xff6746f6)
                ])),
        padding: const EdgeInsets.fromLTRB(16, 15, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(title,
                    style: _h.copyWith(color: Colors.white, fontSize: 19))),
            const SizedBox(width: 6),
            AnimatedSwitcher(
                duration: Duration(milliseconds: reduce ? 0 : 320),
                transitionBuilder: (child, animation) => ScaleTransition(
                    scale: CurvedAnimation(
                        parent: animation, curve: Curves.easeOutBack),
                    child: child),
                child: Container(
                    key: ValueKey(stars),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                    decoration: BoxDecoration(
                        color: const Color(0xfffee591),
                        borderRadius: BorderRadius.circular(20)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.star_rounded,
                          color: Color(0xff8d4904), size: 20),
                      const SizedBox(width: 4),
                      Text('$stars',
                          semanticsLabel: _count(stars, 'étoile'), style: _bold)
                    ])))
          ]),
          TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: fraction),
              duration: Duration(milliseconds: reduce ? 0 : 750),
              curve: Curves.easeInOutCubic,
              builder: (_, value, child) => CustomPaint(
                  size: const Size(double.infinity, 108),
                  painter: _Sky(value, finished))),
          Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.local_fire_department_rounded,
                      size: 19, color: Color(0xffffaf47)),
                  Flexible(
                      child: Text(
                          finished
                              ? 'Meilleure série · $streak'
                              : 'Série · $streak',
                          style: _bold.copyWith(color: Colors.white))),
                ]),
                if (!finished)
                  Text('Prochain gain +${math.min(streak + 1, 3)} ★',
                      style: _bold.copyWith(color: const Color(0xffffdf86))),
              ])
        ]));
  }
}

class _Sky extends CustomPainter {
  _Sky(this.fraction, this.finished);
  final double fraction;
  final bool finished;
  @override
  bool shouldRepaint(_Sky previous) =>
      fraction != previous.fraction || finished != previous.finished;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final rng = math.Random(902);
    final p = Paint();
    void spark(Offset origin, double r, Color color) {
      final star = Path();
      for (int i = 0; i < 8; i++) {
        final theta = i * math.pi / 4;
        final radius = i.isEven ? r : r * .28;
        final pt = origin + Offset.fromDirection(theta, radius);
        if (i == 0) {
          star.moveTo(pt.dx, pt.dy);
        } else {
          star.lineTo(pt.dx, pt.dy);
        }
      }
      canvas.drawPath(star..close(), p..color = color);
    }

    for (int i = 0; i < 42; i++) {
      final point = Offset(rng.nextDouble() * w, rng.nextDouble() * 98 + 5);
      final tone = Colors.white.withAlpha(55 + rng.nextInt(140));
      if (i % 7 == 0) {
        spark(point, 3 + rng.nextDouble() * 3, tone);
      } else {
        canvas.drawCircle(point, .6 + rng.nextDouble(), p..color = tone);
      }
    }
    final target = Offset(w - 35, 39);
    final planet = Rect.fromCircle(center: target, radius: 22);
    canvas.save();
    canvas.translate(target.dx, target.dy);
    canvas.rotate(-.36);
    canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 69, height: 16),
        Paint()
          ..color = const Color(0xffef92e5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5);
    canvas.restore();
    canvas.drawCircle(
        target,
        22,
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xffffeea9), _orange, Color(0xffed3587)])
              .createShader(planet));
    canvas.save();
    canvas.translate(target.dx, target.dy);
    canvas.rotate(-.36);
    canvas.drawArc(
        Rect.fromCenter(center: Offset.zero, width: 69, height: 16),
        0,
        math.pi,
        false,
        Paint()
          ..color = const Color(0xffffd0ee)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4);
    canvas.restore();
    Offset point(double t) => Offset(38 + math.max(0.0, w - 104) * t,
        62 - 17 * t - 16 * math.sin(t * math.pi * 2));
    final path = Path()..moveTo(38, 62);
    for (int i = 1; i <= 80; i++) {
      final pos = point(i / 80);
      path.lineTo(pos.dx, pos.dy);
    }
    final track = path.computeMetrics().first;
    for (double start = 0; start < track.length; start += 10) {
      canvas.drawPath(
          track.extractPath(start, start + 4),
          Paint()
            ..strokeWidth = 2
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..color = Colors.white.withAlpha(140));
    }
    canvas.drawPath(
        track.extractPath(0, track.length * fraction),
        Paint()
          ..strokeWidth = 3
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xffffcf55));
    for (int i = 1; i < 5; i++) {
      final lit = i <= fraction * 5;
      spark(point(i / 5), lit ? 7 : 5,
          lit ? const Color(0xffffed70) : Colors.white);
    }
    final pilot = point(fraction);
    canvas.save();
    canvas.translate(pilot.dx, pilot.dy);
    canvas.rotate(-.20 - .28 * math.cos(2 * math.pi * fraction));
    final flame = Path()
      ..moveTo(-14, -7)
      ..quadraticBezierTo(-28, -6, -35, 0)
      ..quadraticBezierTo(-28, 6, -14, 7)
      ..close();
    canvas.drawPath(flame, p..color = _orange);
    canvas.drawOval(const Rect.fromLTRB(-28, -3, -12, 3),
        p..color = const Color(0xffffde62));
    final fins = Path()
      ..moveTo(-13, -6)
      ..lineTo(-19, -19)
      ..quadraticBezierTo(-6, -18, 1, -9)
      ..lineTo(1, 9)
      ..quadraticBezierTo(-6, 18, -19, 19)
      ..lineTo(-13, 6)
      ..close();
    canvas.drawPath(fins, p..color = const Color(0xffff5077));
    final hull = Path()
      ..moveTo(-15, -8)
      ..quadraticBezierTo(9, -17, 26, 0)
      ..quadraticBezierTo(9, 17, -15, 8)
      ..close();
    canvas.drawPath(hull, p..color = Colors.white);
    canvas.drawCircle(
        const Offset(7, 0), 7, p..color = const Color(0xff242150));
    canvas.drawCircle(
        const Offset(7, 0), 4.8, p..color = const Color(0xff69e5fb));
    canvas.drawCircle(const Offset(8, -1.5), 1.6, p..color = Colors.white);
    canvas.restore();
    if (finished) {
      for (int i = 0; i < 14; i++) {
        spark(
            pilot +
                Offset.fromDirection(
                    i * math.pi / 7, 32 + rng.nextDouble() * 11),
            4,
            i.isEven ? Colors.white : const Color(0xffffdf78));
      }
    }
  }
}
