part of 'welcome.dart';

/// Emblème dessiné à la résolution du support, sans police d'icônes.
class _Mark extends CustomPainter {
  const _Mark();
  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 100, size.height / 100);
    const bounds = Rect.fromLTWH(0, 0, 100, 100);
    c.drawRRect(
        RRect.fromRectAndRadius(bounds, const Radius.circular(29)),
        Paint()
          ..shader = const LinearGradient(
                  colors: [Color(0xff9678ff), _purple, Color(0xff4425c8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight)
              .createShader(bounds));
    c.drawCircle(const Offset(50, 28), 11, Paint()..color = _gold);
    c.drawPath(
        Path()
          ..moveTo(17, 39)
          ..quadraticBezierTo(37, 39, 47, 51)
          ..lineTo(47, 80)
          ..quadraticBezierTo(35, 69, 17, 69)
          ..close()
          ..moveTo(53, 51)
          ..quadraticBezierTo(63, 39, 83, 39)
          ..lineTo(83, 69)
          ..quadraticBezierTo(65, 69, 53, 80)
          ..close(),
        Paint()..color = Colors.white);
    c.drawPath(
        Path()
          ..moveTo(28, 27)
          ..lineTo(28, 36)
          ..lineTo(40, 39)
          ..close()
          ..moveTo(72, 27)
          ..lineTo(72, 36)
          ..lineTo(60, 39)
          ..close(),
        Paint()..color = const Color(0xffffb7c6));
  }

  @override
  bool shouldRepaint(_Mark oldDelegate) => false;
}

Widget _logo(double size) =>
    CustomPaint(size: Size.square(size), painter: const _Mark());

/// Illustrations originales du parcours. Les coordonnées sont exprimées
/// dans un repère de 360 × 300 ; le dessin conserve ses proportions.
class _Scene extends CustomPainter {
  final int index;
  final double beat;
  const _Scene(this.index, {this.beat = 0});

  @override
  void paint(Canvas canvas, Size size) {
    final unit = math.min(size.width / 360, size.height / 300);
    canvas.translate(
        (size.width - unit * 360) / 2, (size.height - unit * 300) / 2);
    canvas.scale(unit);
    _Brush(canvas).draw(index, beat);
  }

  @override
  bool shouldRepaint(_Scene oldDelegate) =>
      oldDelegate.index != index || oldDelegate.beat != beat;
}

class _Brush {
  final Canvas c;
  _Brush(this.c);
  static const white = Colors.white;
  static const lavender = Color(0xffe7e2ff);
  static const plum = Color(0xff432997);
  static const melon = Color(0xffff805e);
  static const mint = Color(0xff46ceaf);
  Paint color(Color value) => Paint()..color = value;
  Paint grad(Rect rect, List<Color> colors) => Paint()
    ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors)
        .createShader(rect);
  void dot(double x, double y, double r, Color v) =>
      c.drawCircle(Offset(x, y), r, color(v));
  void box(double x, double y, double w, double h, double r, Color v) =>
      c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
          color(v));
  void line(double x, double y, double u, double v, Color shade,
          [double width = 3]) =>
      stroke(
          Path()
            ..moveTo(x, y)
            ..lineTo(u, v),
          shade,
          width);
  void path(Path p, Color v) => c.drawPath(p, color(v));
  void stroke(Path p, Color v, [double width = 3]) => c.drawPath(
      p,
      color(v)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round);
  void at(double x, double y, double angle, VoidCallback paint) {
    c.save();
    c.translate(x, y);
    c.rotate(angle);
    paint();
    c.restore();
  }

  void star(double x, double y, double scale, Color v) {
    at(x, y, 0, () {
      c.scale(scale);
      final s = Path()
        ..moveTo(0, -13)
        ..quadraticBezierTo(1, -2, 11, 0)
        ..quadraticBezierTo(1, 2, 0, 13)
        ..quadraticBezierTo(-1, 2, -11, 0)
        ..quadraticBezierTo(-1, -2, 0, -13);
      path(s, v);
    });
  }

  void card(double x, double y, double angle, Color shade,
      {bool tick = false}) {
    at(x, y, angle, () {
      box(-34, -26, 72, 62, 15, lavender);
      box(-36, -30, 72, 62, 15, white);
      if (tick) {
        dot(0, 0, 19, shade);
        stroke(
            Path()
              ..moveTo(-9, 0)
              ..lineTo(-3, 6)
              ..lineTo(9, -7),
            white,
            4);
      } else {
        line(-15, -10, 3, -10, shade, 5);
        line(-15, 1, 15, 1, _ink, 4);
        line(-15, 12, 9, 12, _ink, 4);
      }
    });
  }

  void draw(int index, double beat) {
    final backdrop = Rect.fromCenter(
        center: const Offset(180, 151), width: 260, height: 260);
    c.drawOval(backdrop, grad(backdrop, const [Color(0xfff6f3ff), lavender]));
    if (index < 0) {
      orbit(beat);
      return;
    }
    for (final p in [
      (24.0, 176.0, mint),
      (282.0, 58.0, _gold),
      (314.0, 184.0, _purple),
      (80.0, 47.0, melon)
    ]) {
      star(p.$1, p.$2, 1, p.$3);
    }
    dot(42, 136, 4, _purple);
    dot(273, 250, 5, _gold);
    dot(314, 83, 4, melon);
    switch (index) {
      case 0:
        reader();
      case 1:
        science();
      default:
        trophy();
    }
  }

  void orbit(double beat) {
    for (final radius in [96.0, 124.0, 146.0]) {
      c.drawCircle(
          const Offset(180, 150),
          radius,
          color(const Color(0xffd9d0ff))
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1);
    }
    for (int i = 0; i < 12; i++) {
      final a = i * math.pi / 6 + beat * .09;
      final r = [96, 124, 146][i % 3];
      final x = 180 + r * math.cos(a), y = 150 + r * math.sin(a);
      final v = [melon, _gold, _purple, mint][i % 4];
      if (i.isEven) {
        star(x, y, .83 + math.sin(beat + i) * .35, v);
      } else {
        dot(x, y, 4, v);
      }
    }
    at(180, 150 + math.sin(beat) * 4, math.sin(beat) * .025, () {
      c.translate(-67, -67);
      const _Mark().paint(c, const Size.square(134));
    });
  }

  void reader() {
    const skin = Color(0xff934626);
    const dark = Color(0xff562735);
    const light = Color(0xffba6239);
    card(66, 108, -.22, melon);
    card(289, 133, .19, mint, tick: true);
    // Chevelure et chignon
    for (final point in [
      (156, 76, 46),
      (193, 79, 46),
      (156, 55, 33),
      (208, 45, 32),
      (234, 54, 19),
      (227, 31, 21),
      (187, 41, 18)
    ]) {
      dot(point.$1.toDouble(), point.$2.toDouble(), point.$3.toDouble(), _ink);
    }
    stroke(
        Path()
          ..moveTo(190, 42)
          ..quadraticBezierTo(216, 44, 228, 71),
        _gold,
        7);
    final hoodie = Path()
      ..moveTo(80, 261)
      ..quadraticBezierTo(83, 196, 123, 173)
      ..quadraticBezierTo(179, 142, 237, 173)
      ..quadraticBezierTo(270, 187, 280, 261)
      ..close();
    c.drawPath(hoodie,
        grad(hoodie.getBounds(), const [Color(0xff9b80ff), _purple, plum]));
    box(114, 150, 132, 54, 26, _purple);
    path(
        Path()
          ..moveTo(117, 163)
          ..quadraticBezierTo(165, 168, 180, 217)
          ..quadraticBezierTo(200, 168, 241, 163)
          ..quadraticBezierTo(187, 144, 117, 163),
        plum);
    box(161, 122, 38, 60, 17, skin);
    dot(133, 109, 11, light);
    dot(222, 109, 11, light);
    dot(130, 121, 5, _gold);
    dot(224, 121, 5, _gold);
    path(
        Path()
          ..moveTo(136, 90)
          ..quadraticBezierTo(136, 148, 177, 153)
          ..quadraticBezierTo(216, 150, 219, 87)
          ..quadraticBezierTo(188, 85, 168, 60)
          ..quadraticBezierTo(157, 82, 136, 90),
        light);
    for (final x in [159.0, 197.0]) {
      dot(x, 104, 4, _ink);
      dot(x + 1, 103, 1.2, white);
      stroke(
          Path()
            ..moveTo(x - 6, 92)
            ..quadraticBezierTo(x, 88, x + 6, 92),
          dark);
      c.drawCircle(
          Offset(x, 103),
          16,
          color(_ink)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3);
    }
    line(175, 103, 181, 103, _ink, 3);
    path(
        Path()
          ..moveTo(166, 127)
          ..quadraticBezierTo(179, 132, 190, 125)
          ..quadraticBezierTo(179, 147, 166, 127),
        white);
    line(177, 113, 174, 119, skin, 3);
    line(174, 119, 179, 120, skin, 3);
    for (final side in [-1.0, 1.0]) {
      at(180, 201, 0, () {
        c.scale(side, 1);
        path(
            Path()
              ..moveTo(0, 14)
              ..lineTo(95, -17)
              ..lineTo(88, 67)
              ..lineTo(0, 85)
              ..close(),
            _ink);
        path(
            Path()
              ..moveTo(2, 12)
              ..quadraticBezierTo(34, -10, 86, -25)
              ..lineTo(80, 60)
              ..quadraticBezierTo(41, 62, 2, 78)
              ..close(),
            white);
        for (final y in [24.0, 34.0, 44.0, 54.0]) {
          line(16, y, 65, y - 16, lavender, 4);
        }
        at(88, 32, .17, () {
          box(-12, -5, 26, 33, 10, skin);
          for (final y in [-7.0, 2.0, 11.0]) {
            box(-21, y, 30, 8, 4, light);
          }
        });
      });
    }
    star(276, 71, .7, melon);
  }

  void science() {
    // Oscillation des électrons et verrerie
    at(241, 102, -.4, () {
      for (var i = 0; i < 3; i++) {
        c.rotate(math.pi / 3);
        c.drawOval(
            const Rect.fromLTWH(-59, -20, 118, 40),
            color(_purple)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3);
        dot(59, 0, 5, _purple);
      }
      dot(0, 0, 13, melon);
    });
    box(66, 258, 223, 12, 6, plum);
    box(115, 270, 122, 6, 3, lavender);
    final flask = Path()
      ..moveTo(111, 78)
      ..lineTo(111, 142)
      ..lineTo(58, 225)
      ..quadraticBezierTo(40, 258, 77, 258)
      ..lineTo(201, 258)
      ..quadraticBezierTo(233, 258, 215, 225)
      ..lineTo(161, 142)
      ..lineTo(161, 78)
      ..close();
    path(flask, white);
    c.save();
    c.clipPath(flask);
    final liquid = Path()
      ..moveTo(60, 175)
      ..cubicTo(115, 223, 143, 161, 214, 192)
      ..lineTo(236, 270)
      ..lineTo(40, 270)
      ..close();
    c.drawPath(liquid,
        grad(liquid.getBounds(), const [Color(0xffac87ff), _purple, plum]));
    c.restore();
    stroke(flask, _ink, 5);
    box(96, 69, 81, 17, 8, _ink);
    box(101, 73, 71, 9, 5, white);
    for (final y in [103.0, 118.0, 133.0]) {
      line(145, y, 159, y, _ink);
    }
    line(79, 232, 92, 211, white, 6);
    dot(131, 221, 9, lavender);
    dot(156, 199, 5, lavender);
    dot(130, 159, 9, melon);
    dot(144, 40, 7, mint);
    dot(120, 29, 4, _purple);
    at(275, 176, .29, () {
      box(-23, -20, 46, 102, 22, _ink);
      box(-18, -13, 36, 90, 17, white);
      box(-13, 16, 26, 56, 13, melon);
      box(-29, -22, 58, 9, 4, _ink);
      dot(3, 39, 5, _gold);
      dot(-4, 58, 3, white);
    });
  }

  void trophy() {
    card(65, 166, -.23, mint, tick: true);
    card(299, 165, .2, _purple);
    for (final x in [-1.0, 1.0]) {
      at(180, 66, 0, () {
        c.scale(x, 1);
        stroke(
            Path()
              ..moveTo(60, 14)
              ..lineTo(102, 14)
              ..quadraticBezierTo(104, 75, 56, 80),
            melon,
            12);
      });
    }
    box(167, 159, 26, 76, 11, melon);
    box(137, 220, 86, 16, 7, _gold);
    box(108, 233, 144, 34, 9, plum);
    box(149, 243, 62, 13, 4, lavender);
    final cup = Path()
      ..moveTo(103, 64)
      ..lineTo(257, 64)
      ..quadraticBezierTo(250, 183, 180, 190)
      ..quadraticBezierTo(110, 183, 103, 64);
    c.drawPath(
        cup, grad(cup.getBounds(), const [Color(0xffffec95), _gold, melon]));
    box(94, 52, 172, 21, 10, _gold);
    line(113, 58, 166, 58, white, 4);
    dot(180, 118, 32, white);
    star(180, 118, 1.8, _purple);
    for (int i = 0; i < 10; i++) {
      at(i.isEven ? 55 + i * 6 : 309 - i * 6, 45 + (i % 5) * 40, .67 * i, () {
        box(-2, -6, 5, 13, 2, [_purple, melon, mint, _gold][i % 4]);
      });
    }
  }
}
