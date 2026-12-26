part of 'games.dart';

enum _Art {
  memory,
  word,
  claims,
  orion,
  pairs,
  calc,
  order,
  balance,
  books,
  race,
  glossary,
  method,
  steps,
  duel
}

class _GameArt extends StatelessWidget {
  const _GameArt(this.art, {required this.radius});
  final _Art art;
  final double radius;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
      child: RepaintBoundary(
          child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: CustomPaint(
                  size: Size.infinite, painter: _ArtPainter(art)))));
}

const _teal = Color(0xff55d8c1);
const _rose = Color(0xffff7fa5);

class _ArtPainter extends CustomPainter {
  const _ArtPainter(this.art);
  final _Art art;
  static final _fill = Paint()..isAntiAlias = true;

  static void _write(Canvas c, String text, Offset center, double size,
      [Color color = ink]) {
    final painter = TextPainter(
        text: TextSpan(
            text: text,
            style: TextStyle(
                fontFamily: 'Roboto',
                fontFamilyFallback: const ['DejaVu'],
                fontSize: size,
                fontWeight: FontWeight.w800,
                color: color)),
        textDirection: TextDirection.ltr)
      ..layout();
    painter.paint(c, center - Offset(painter.width / 2, painter.height / 2));
    painter.dispose();
  }

  static void _box(Canvas c, Rect r, Color color, [double radius = 8]) =>
      c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)),
          _fill..color = color);

  /// Dessine dans un repère 100 × 100 centré sur l’origine.
  @override
  void paint(Canvas c, Size size) {
    final tone = switch (art) {
      _Art.memory || _Art.orion => const Color(0xff34217c),
      _Art.word => const Color(0xffdff5e9),
      _Art.claims => const Color(0xffffe9c2),
      _Art.pairs => const Color(0xffd9f5ef),
      _Art.calc => const Color(0xffe6e0ff),
      _Art.order => const Color(0xffffe1ea),
      _Art.balance => const Color(0xffdcecff),
      _Art.books => const Color(0xff34217c),
      _Art.race => const Color(0xffffe9c2),
      _Art.glossary => const Color(0xffdff5e9),
      _Art.method => const Color(0xffe6e0ff),
      _Art.steps => const Color(0xffdcecff),
      _Art.duel => const Color(0xffffe1ea),
    };
    c.drawRect(Offset.zero & size, _fill..color = tone);
    c.save();
    c.translate(size.width / 2, size.height / 2);
    c.scale(size.shortestSide / 100);
    switch (art) {
      case _Art.memory:
        for (final (x, angle, color, text) in [
          (-19.0, -.16, Colors.white, '?'),
          (17.0, .13, sun, '!')
        ]) {
          c.save();
          c.translate(x, x < 0 ? -3 : 4);
          c.rotate(angle);
          _box(c, const Rect.fromLTWH(-17, -26, 34, 52), color);
          _write(c, text, Offset.zero, 30, iris);
          c.restore();
        }
      case _Art.word:
        for (final (i, l) in ['M', 'O', 'T'].indexed) {
          final r = Rect.fromLTWH(-42 + i * 29.0, -15, 26, 30);
          _box(c, r, i == 1 ? Colors.white : jade, 7);
          _write(
              c, i == 1 ? '?' : l, r.center, 20, i == 1 ? iris : Colors.white);
        }
        c.drawCircle(const Offset(30, -31), 8, _fill..color = sun);
      case _Art.claims:
        for (final (x, ok) in [(-20.0, true), (20.0, false)]) {
          c.drawCircle(Offset(x, ok ? -7 : 7), 19,
              _fill..color = ok ? jade : const Color(0xffb81f50));
          final line = Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round;
          if (ok) {
            c.drawPath(
                Path()
                  ..moveTo(-28, -7)
                  ..lineTo(-22, 0)
                  ..lineTo(-11, -14),
                line);
          } else {
            c.drawLine(const Offset(13, 0), const Offset(27, 14), line);
            c.drawLine(const Offset(27, 0), const Offset(13, 14), line);
          }
        }
      case _Art.orion:
        for (final (x, y, r) in [
          (-34.0, -28.0, 2.0),
          (30.0, -34.0, 2.6),
          (36.0, 12.0, 1.8),
          (-30.0, 20.0, 2.4),
          (4.0, -40.0, 1.6)
        ]) {
          c.drawCircle(Offset(x, y), r, _fill..color = Colors.white);
        }
        c.save();
        c.rotate(.6);
        c.drawPath(
            Path()
              ..moveTo(-7, 18)
              ..lineTo(0, 38)
              ..lineTo(7, 18)
              ..close(),
            _fill..color = sun);
        c.drawPath(
            Path()
              ..moveTo(-20, 22)
              ..lineTo(0, -4)
              ..lineTo(20, 22)
              ..close(),
            _fill..color = _rose);
        c.drawOval(
            const Rect.fromLTWH(-12, -34, 24, 56), _fill..color = Colors.white);
        c.drawCircle(const Offset(0, -10), 6, _fill..color = iris);
        c.restore();
      case _Art.pairs:
        for (final (x, y, color) in [
          (-24.0, -16.0, iris),
          (-24.0, 16.0, const Color(0xffff8937)),
          (24.0, -16.0, const Color(0xffff8937)),
          (24.0, 16.0, iris)
        ]) {
          _box(c, Rect.fromCenter(center: Offset(x, y), width: 30, height: 22),
              color, 7);
        }
        final link = Paint()
          ..color = ink
          ..strokeWidth = 3;
        c.drawLine(const Offset(-9, -16), const Offset(9, 16), link);
        c.drawLine(const Offset(-9, 16), const Offset(9, -16), link);
      case _Art.calc:
        for (final (x, y, s, color) in [
          (-20.0, -19.0, '+', iris),
          (20.0, -19.0, '×', jade),
          (-20.0, 19.0, '%', const Color(0xffb81f50)),
          (20.0, 19.0, '÷', ink)
        ]) {
          _box(c, Rect.fromCenter(center: Offset(x, y), width: 35, height: 33),
              Colors.white, 9);
          _write(c, s, Offset(x, y), 25, color);
        }
      case _Art.order:
        for (int i = 0; i < 3; i++) {
          final r = Rect.fromLTWH(-34, -33 + i * 24.0, 40 + i * 14.0, 19);
          _box(c, r, [sun, _teal, iris][i], 6);
          _write(c, '${i + 1}', Offset(-24, r.center.dy), 14,
              i == 2 ? Colors.white : ink);
        }
      case _Art.balance:
        _BalancePainter(const Scale(1, 0, 0, 3), .09, small: true)
            .paint(c..translate(-50, -48), const Size(100, 96));
      case _Art.books:
        for (final (x, w, h, color) in [
          (-34.0, 16.0, 56.0, iris),
          (-16.0, 20.0, 64.0, sun),
          (6.0, 14.0, 50.0, _teal)
        ]) {
          _box(c, Rect.fromLTWH(x, 30 - h, w, h), color, 4);
          _box(c, Rect.fromLTWH(x + 3, 38 - h, w - 6, 5), Colors.white, 2);
        }
        c.save();
        c.translate(28, 5);
        c.rotate(-.2);
        _box(c, const Rect.fromLTWH(-6, -27, 14, 54), _rose, 4);
        c.restore();
        _box(c, const Rect.fromLTWH(-40, 31, 82, 5), Colors.white, 2);
      case _Art.race:
        _box(c, const Rect.fromLTWH(-6, -38, 12, 12), ink, 3);
        c.drawCircle(const Offset(0, 4), 31, _fill..color = ink);
        c.drawCircle(const Offset(0, 4), 25, _fill..color = Colors.white);
        c.drawArc(const Rect.fromLTWH(-20, -16, 40, 40), -math.pi / 2,
            math.pi * 1.2, true, _fill..color = sun);
        c.drawLine(
            const Offset(0, 4),
            const Offset(0, -13),
            Paint()
              ..color = iris
              ..strokeWidth = 4
              ..strokeCap = StrokeCap.round);
        c.drawCircle(const Offset(0, 4), 4, _fill..color = iris);
      case _Art.glossary:
        for (final (y, color) in [(-22.0, iris), (0.0, jade), (22.0, ink)]) {
          _box(
              c,
              Rect.fromCenter(center: Offset(-24, y), width: 24, height: 16),
              color,
              5);
          _box(c, Rect.fromCenter(center: Offset(17, y), width: 44, height: 16),
              Colors.white, 5);
          _box(c, Rect.fromCenter(center: Offset(13, y), width: 28, height: 4),
              color, 2);
        }
      case _Art.method:
        for (int i = 0; i < 3; i++) {
          final y = -24.0 + i * 24;
          if (i < 2) {
            _box(c, Rect.fromLTWH(-28, y, 4, 24), const Color(0xffa99be8), 2);
          }
          c.drawCircle(Offset(-26, y), 10, _fill..color = i == 1 ? sun : iris);
          _write(
              c, '${i + 1}', Offset(-26, y), 12, i == 1 ? ink : Colors.white);
          _box(c, Rect.fromLTWH(-9, y - 8, 46, 16), Colors.white, 5);
        }
      case _Art.steps:
        for (int i = 0; i < 3; i++) {
          _box(
              c,
              Rect.fromLTWH(-36 + i * 25.0, 18 - i * 17.0, 22, 16 + i * 17.0),
              [_teal, iris, sun][i],
              4);
        }
        _write(c, '15', const Offset(-22, -20), 24, ink);
      case _Art.duel:
        for (final (x, color, text) in [
          (-19.0, iris, '1'),
          (19.0, jade, '2')
        ]) {
          c.drawCircle(Offset(x, -14), 13, _fill..color = color);
          _box(c, Rect.fromLTWH(x - 17, 3, 34, 28), color, 12);
          _write(c, text, Offset(x, 16), 17, Colors.white);
        }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.art != art;
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.value);
  final double value;
  @override
  void paint(Canvas c, Size size) {
    final r = Rect.fromLTWH(7, 7, size.width - 14, size.height - 14);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xffebe8fa);
    c.drawArc(r, 0, math.pi * 2, false, p);
    if (value > 0) {
      c.drawArc(r, -math.pi / 2, math.pi * 2 * value, false, p..color = jade);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value;
}

class _CardBackPainter extends CustomPainter {
  const _CardBackPainter();
  @override
  void paint(Canvas c, Size size) {
    final p = Paint()
      ..color = const Color(0x24ffffff)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (int i = 1; i < 6; i++) {
      c.drawCircle(Offset(size.width, size.height), i * 24, p);
    }
  }

  @override
  bool shouldRepaint(_CardBackPainter old) => false;
}

/// L’arbre grandit avec la part de lettres trouvées.
class _TreePainter extends CustomPainter {
  const _TreePainter(this.growth);
  final double growth;
  @override
  void paint(Canvas c, Size size) {
    final g = growth.clamp(0.0, 1.15), p = Paint()..isAntiAlias = true;
    c.translate(size.width / 2, size.height - 12);
    c.drawOval(const Rect.fromLTWH(-74, -5, 148, 16),
        p..color = const Color(0xffcdebd9));
    final h = 16 + 50 * g;
    c.drawPath(
        Path()
          ..moveTo(-3 - 6 * g, 0)
          ..quadraticBezierTo(-2, -h / 2, -2, -h)
          ..lineTo(2, -h)
          ..quadraticBezierTo(2, -h / 2, 3 + 6 * g, 0)
          ..close(),
        p..color = const Color(0xff8a5a34));
    c.drawOval(Rect.fromCenter(center: Offset(7, -h), width: 14, height: 8),
        p..color = jade);
    for (final (x, y, r) in [
      (-24.0, 2.0, 17.0),
      (24.0, 2.0, 17.0),
      (0.0, -16.0, 21.0),
      (-13.0, -8.0, 17.0),
      (14.0, -8.0, 17.0)
    ]) {
      c.drawCircle(Offset(x * g, -h + y * g), r * g,
          p..color = x == 0 ? const Color(0xff2f9e78) : jade);
    }
    // Les fruits n’apparaissent que sur un mot complet.
    if (g >= .97) {
      for (final (x, y) in [
        (-24.0, 4.0),
        (22.0, 0.0),
        (0.0, -20.0),
        (-6.0, 0.0),
        (11.0, -9.0)
      ]) {
        c.drawCircle(Offset(x, -h + y), 5, p..color = sun);
      }
    }
  }

  @override
  bool shouldRepaint(_TreePainter old) => old.growth != growth;
}

class _BalancePainter extends CustomPainter {
  const _BalancePainter(this.scale, this.angle, {this.small = false});
  final Scale scale;
  final double angle;
  final bool small;

  @override
  void paint(Canvas c, Size size) {
    final p = Paint()..isAntiAlias = true;
    final line = Paint()
      ..color = ink
      ..strokeWidth = small ? 4 : 5
      ..strokeCap = StrokeCap.round;
    final w = math.min(size.width, 460.0);
    final base = Offset(size.width / 2, size.height - (small ? 14 : 10));
    final pivot = Offset(base.dx, size.height * (small ? .3 : .36));
    c.drawLine(base, pivot, line);
    c.drawLine(base - Offset(w * .11, 0), base + Offset(w * .11, 0), line);
    // Angle positif : le plateau droit descend.
    final arm = Offset(math.cos(angle), math.sin(angle)) * (w * .27);
    c.drawLine(pivot - arm, pivot + arm, line);
    c.drawCircle(pivot, small ? 5 : 8, p..color = sun);
    for (final (end, boxes, units) in [
      (pivot - arm, scale.a, scale.b),
      (pivot + arm, scale.c, scale.d)
    ]) {
      final half = w * (small ? .18 : .215);
      final tray = end + Offset(0, small ? 26 : 66);
      final wire = Paint()
        ..color = const Color(0xff8c89a3)
        ..strokeWidth = small ? 2 : 1.6;
      c.drawLine(end, tray - Offset(half, 0), wire);
      c.drawLine(end, tray + Offset(half, 0), wire);
      c.drawLine(
          tray - Offset(half, 0), tray + Offset(half, 0), line..color = iris);
      _load(c, tray, half, boxes, units);
    }
  }

  void _load(Canvas c, Offset tray, double half, int boxes, int units) {
    final items = [
      for (int i = 0; i < boxes; i++) 0,
      for (int i = 0; i < units ~/ 5; i++) 5,
      for (int i = 0; i < units % 5; i++) 1
    ];
    if (items.isEmpty) return;
    var side = small ? 16.0 : 24.0;
    int fit() => math.max(1, (half * 2) ~/ (side + 2));
    // Un plateau chargé garde ses poids sous le fléau.
    while (!small && (items.length / fit()).ceil() * (side + 2) > 56) {
      side -= 1;
    }
    final perRow = fit();
    for (final (i, kind) in items.indexed) {
      final row = i ~/ perRow;
      final inRow = math.min(perRow, items.length - row * perRow);
      final x = (i % perRow - (inRow - 1) / 2) * (side + 2);
      final center = tray + Offset(x, -side / 2 - 3 - row * (side + 2));
      if (kind == 0) {
        _ArtPainter._box(
            c,
            Rect.fromCenter(center: center, width: side, height: side),
            iris,
            5);
      } else {
        c.drawCircle(center, side / 2,
            Paint()..color = kind == 5 ? const Color(0xffffb13b) : _teal);
      }
      _ArtPainter._write(c, kind == 0 ? 'x' : '$kind', center, side * .6,
          kind == 0 ? Colors.white : ink);
    }
  }

  @override
  bool shouldRepaint(_BalancePainter old) =>
      old.angle != angle || '${old.scale}' != '$scale';
}
