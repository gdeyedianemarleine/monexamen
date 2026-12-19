part of 'campus_feed.dart';

// The story thumbnails and the large cover share the same 200-unit drawing.
enum _Object {
  calc,
  flask,
  leaf,
  globe,
  music,
  sport,
  paint,
  book,
  french,
  english,
  german,
  spanish,
  law
}

(_Object, Color, Color) _art(String subject) => switch (subject) {
      'Mathématiques' => (
          _Object.calc,
          const Color(0xff3920ab),
          const Color(0xff895afa)
        ),
      'Physique-Chimie' || 'Labo' => (
          _Object.flask,
          const Color(0xff153174),
          const Color(0xff197ccc)
        ),
      'Sciences de la Vie et de la Terre' || 'SVT' => (
          _Object.leaf,
          const Color(0xff075045),
          const Color(0xff12a48b)
        ),
      'Histoire-Géographie' => (
          _Object.globe,
          const Color(0xff173d89),
          const Color(0xff4f97e2)
        ),
      'Éducation musicale' => (
          _Object.music,
          const Color(0xff542288),
          const Color(0xffd348a1)
        ),
      'EPS' => (
          _Object.sport,
          const Color(0xff732142),
          const Color(0xffef5a59)
        ),
      'Arts plastiques' => (
          _Object.paint,
          const Color(0xff78224f),
          const Color(0xffe94292)
        ),
      'EDHC' => (_Object.law, const Color(0xff1d4271), const Color(0xff288ca9)),
      'Français' => (
          _Object.french,
          const Color(0xff8e1c50),
          const Color(0xffe74a79)
        ),
      'Anglais' => (
          _Object.english,
          const Color(0xff233c91),
          const Color(0xff5179ee)
        ),
      'Espagnol' => (
          _Object.spanish,
          const Color(0xff972c22),
          const Color(0xfff67948)
        ),
      'Allemand' => (
          _Object.german,
          const Color(0xff553395),
          const Color(0xff916aea)
        ),
      _ => (_Object.book, const Color(0xff422286), const Color(0xff964acd)),
    };

class _Mark extends CustomPainter {
  const _Mark();
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 36, s.height / 36);
    c.drawPath(
        Path()
          ..moveTo(4, 29)
          ..lineTo(10, 8)
          ..lineTo(16, 24)
          ..lineTo(28, 8)
          ..lineTo(27, 29),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..shader = const LinearGradient(colors: [_violet, Color(0xffa542f2)])
              .createShader(const Rect.fromLTWH(0, 0, 35, 35)));
    c.drawCircle(const Offset(31, 5), 5, Paint()..color = Colors.white);
    c.drawCircle(
        const Offset(31, 5), 4, Paint()..color = const Color(0xfffc5061));
  }

  @override
  bool shouldRepaint(_Mark old) => false;
}

void _star(Canvas c, double x, double y, double r, Color color) {
  c.drawPath(
      Path()
        ..moveTo(x - r, y)
        ..quadraticBezierTo(x, y, x, y - r * 1.25)
        ..quadraticBezierTo(x, y, x + r, y)
        ..quadraticBezierTo(x, y, x, y + r * 1.25)
        ..quadraticBezierTo(x, y, x - r, y),
      Paint()..color = color);
}

class _Orbit extends CustomPainter {
  const _Orbit();
  @override
  void paint(Canvas c, Size s) {
    final center = Offset(s.width * .78, s.height * .51);
    for (final radius in [.25, .36, .48, .57]) {
      c.drawCircle(
          center,
          s.width * radius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = const Color(0x26ffffff));
    }
    for (final point in const [
      (.59, .14, 7.0),
      (.96, .21, 4.0),
      (.56, .82, 4.0),
      (.9, .89, 8.0)
    ]) {
      _star(c, s.width * point.$1, s.height * point.$2, point.$3,
          const Color(0xffffe39c));
    }
  }

  @override
  bool shouldRepaint(_Orbit old) => false;
}

class _Illustration extends CustomPainter {
  final _Object item;
  const _Illustration(this.item);
  static const dark = Color(0xff25175b);
  static const coral = Color(0xffff526c);
  static const gold = Color(0xffffbe42);
  static const lemon = Color(0xffffef9b);
  static const teal = Color(0xff20d0b9);
  static const mint = Color(0xff98ffdb);
  static const lilac = Color(0xffc9baff);
  static const snow = Color(0xfffbfaff);
  static const blue = Color(0xff405bd8);

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 200, size.height / 200);
    Paint fill(Color a) => Paint()..color = a;
    Paint gradient(Rect bounds, Color a, Color b) => Paint()
      ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [a, b]).createShader(bounds);
    void dot(double x, double y, double r, Color a, [Color? b]) {
      final pos = Offset(x, y);
      c.drawCircle(
          pos,
          r,
          b == null
              ? fill(a)
              : gradient(Rect.fromCircle(center: pos, radius: r), a, b));
    }

    void rect(double x, double y, double w, double h, double r, Color a,
        [Color? b]) {
      final area = Rect.fromLTWH(x, y, w, h);
      c.drawRRect(RRect.fromRectAndRadius(area, Radius.circular(r)),
          b == null ? fill(a) : gradient(area, a, b));
    }

    void line(
        double x, double y, double u, double v, double width, Color color) {
      c.drawLine(
          Offset(x, y),
          Offset(u, v),
          Paint()
            ..color = color
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round);
    }

    void shape(Path p, Color a, [Color? b]) =>
        c.drawPath(p, b == null ? fill(a) : gradient(p.getBounds(), a, b));
    void turn(double angle) {
      c.translate(100, 100);
      c.rotate(angle);
      c.translate(-100, -100);
    }

    c.drawOval(
        const Rect.fromLTWH(40, 170, 121, 14), fill(const Color(0x29231765)));
    c.save();
    switch (item) {
      case _Object.calc:
        turn(.21);
        rect(51, 25, 112, 149, 19, dark);
        rect(47, 20, 112, 147, 18, lilac, blue);
        rect(44, 16, 111, 144, 18, snow, lilac);
        rect(54, 28, 90, 39, 9, dark);
        rect(57, 32, 84, 32, 7, const Color(0xff203858), blue);
        for (double x in [68, 89, 110]) {
          line(x, 44, x + 11, 44, 4, mint);
          line(x + 11, 44, x + 3, 55, 4, mint);
        }
        for (int i = 0; i < 3; i++) {
          for (int j = 0; j < 3; j++) {
            final x = 55.0 + i * 31, y = 77.0 + j * 25;
            rect(x, y + 3, 24, 18, 6, i == 2 ? coral : blue);
            rect(x, y, 24, 18, 6, i == 2 ? lemon : snow,
                i == 2 ? gold : const Color(0xffc4cdff));
            line(x + 9, y + 9, x + 15, y + 9, 2.7, dark);
            if (i == 2 && j == 0)
              line(x + 12, y + 6, x + 12, y + 12, 2.7, dark);
          }
        }
        turn(-.55);
        dot(50, 133, 28, const Color(0xffd63c6e));
        dot(48, 129, 27, lemon, gold);
        line(36, 129, 60, 129, 6, dark);
        line(48, 117, 48, 141, 6, dark);
        dot(42, 110, 3, snow);
      case _Object.flask:
        turn(.22);
        final glass = Path()
          ..moveTo(77, 37)
          ..lineTo(77, 83)
          ..lineTo(30, 145)
          ..quadraticBezierTo(16, 174, 50, 174)
          ..lineTo(150, 174)
          ..quadraticBezierTo(185, 174, 170, 145)
          ..lineTo(123, 83)
          ..lineTo(123, 37)
          ..close();
        shape(glass, snow, lilac);
        shape(
            Path()
              ..moveTo(62, 114)
              ..cubicTo(90, 92, 109, 137, 141, 117)
              ..lineTo(160, 147)
              ..quadraticBezierTo(168, 163, 149, 163)
              ..lineTo(51, 163)
              ..quadraticBezierTo(31, 163, 40, 146)
              ..close(),
            mint,
            teal);
        rect(64, 28, 72, 19, 9, blue);
        rect(64, 24, 72, 17, 9, snow, lilac);
        line(62, 126, 49, 146, 6, snow);
        for (double y in [60, 74, 88]) line(106, y, 117, y, 3, blue);
        dot(94, 133, 7, snow);
        dot(121, 147, 4, snow);
        dot(102, 96, 7, teal);
        dot(46, 70, 16, lemon, gold);
        dot(37, 34, 8, mint, teal);
        dot(146, 70, 8, snow, lilac);
      case _Object.globe:
        rect(58, 163, 83, 13, 6, dark);
        rect(64, 158, 71, 10, 5, lemon, gold);
        line(100, 142, 100, 159, 11, gold);
        turn(.38);
        c.drawArc(
            const Rect.fromLTWH(27, 21, 146, 146),
            math.pi * 1.5,
            math.pi,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 8
              ..color = gold);
        dot(100, 94, 63, const Color(0xff8eedff), blue);
        shape(
            Path()
              ..moveTo(47, 68)
              ..quadraticBezierTo(68, 30, 92, 38)
              ..lineTo(107, 61)
              ..lineTo(85, 75)
              ..lineTo(79, 93)
              ..lineTo(56, 86)
              ..close(),
            mint,
            teal);
        shape(
            Path()
              ..moveTo(79, 95)
              ..lineTo(103, 90)
              ..lineTo(123, 106)
              ..lineTo(100, 139)
              ..lineTo(86, 146)
              ..lineTo(90, 122)
              ..lineTo(75, 106)
              ..close(),
            mint,
            teal);
        shape(
            Path()
              ..moveTo(127, 49)
              ..quadraticBezierTo(166, 72, 155, 119)
              ..lineTo(141, 103)
              ..lineTo(145, 84)
              ..lineTo(120, 77)
              ..close(),
            mint,
            teal);
        dot(78, 54, 8, const Color(0x88ffffff));
      case _Object.leaf:
        rect(94, 81, 12, 89, 6, dark);
        for (final right in [false, true]) {
          c.save();
          if (right) {
            c.translate(200, -37);
            c.scale(-1, 1);
          }
          shape(
              Path()
                ..moveTo(100, 141)
                ..quadraticBezierTo(27, 152, 26, 59)
                ..quadraticBezierTo(111, 58, 100, 141),
              right ? lemon : mint,
              right ? gold : teal);
          line(49, 84, 100, 141, 6, dark);
          line(76, 114, 56, 114, 5, dark);
          line(76, 114, 76, 96, 5, dark);
          c.restore();
        }
        rect(69, 153, 62, 21, 9, lemon, gold);
      case _Object.sport:
        turn(.45);
        dot(100, 100, 73, lemon, const Color(0xfff75731));
        final pen = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..color = dark;
        for (double x in [46, 154]) {
          c.drawPath(
              Path()
                ..moveTo(x, 52)
                ..quadraticBezierTo(200 - x, 100, x, 148),
              pen);
        }
        line(27, 100, 173, 100, 6, dark);
        line(100, 27, 100, 173, 6, dark);
        c.drawCircle(const Offset(100, 100), 73, pen);
      case _Object.paint:
        turn(-.18);
        final palette = Path()
          ..moveTo(38, 146)
          ..cubicTo(-10, 61, 84, -10, 151, 49)
          ..cubicTo(198, 100, 145, 119, 121, 114)
          ..cubicTo(82, 114, 136, 179, 78, 171)
          ..quadraticBezierTo(50, 168, 38, 146);
        shape(palette, lemon, gold);
        for (final spot in const [
          (57.0, 123.0, blue),
          (53.0, 81.0, coral),
          (90.0, 56.0, teal),
          (130.0, 75.0, _violet)
        ]) {
          dot(spot.$1, spot.$2, 16, spot.$3);
          dot(spot.$1 - 4, spot.$2 - 6, 4, snow);
        }
        line(129, 166, 165, 73, 13, dark);
        line(158, 94, 165, 73, 14, snow);
        dot(170, 62, 13, coral);
      case _Object.music:
        turn(-.18);
        rect(63, 43, 99, 27, 6, lemon, gold);
        for (double x in [65, 146]) {
          rect(x, 59, 15, 84, 6, gold);
          dot(x - 8, 143, 23, snow, lilac);
        }
      case _Object.book:
      case _Object.law:
        turn(-.16);
        for (int i = 2; i >= 0; i--) {
          final y = 42.0 + 32 * i;
          final color = [coral, gold, teal][i];
          rect(36, y, 128, 41, 12, dark);
          rect(34, y - 5, 131, 41, 12, color);
          rect(53, y + 3, 112, 25, 8, snow, lilac);
          line(69, y + 15, 161, y + 15, 3, lilac);
        }
        if (item == _Object.law) {
          dot(133, 123, 35, dark);
          line(118, 123, 129, 134, 8, mint);
          line(129, 134, 149, 111, 8, mint);
        }
      default:
        turn(.1);
        rect(50, 68, 124, 87, 32, lemon, gold);
        shape(
            Path()
              ..moveTo(125, 146)
              ..lineTo(155, 171)
              ..lineTo(155, 139),
            gold);
        turn(-.23);
        shape(
            Path()
              ..moveTo(35, 94)
              ..lineTo(38, 143)
              ..lineTo(85, 100),
            snow);
        rect(22, 27, 134, 93, 32, snow, const Color(0xffefeaff));
        final message = switch (item) {
          _Object.english => 'Hi',
          _Object.french => 'Ça',
          _Object.spanish => '¡Sí!',
          _ => 'Ja'
        };
        final painter = TextPainter(
            text: TextSpan(
                text: message,
                style: const TextStyle(
                    color: dark,
                    fontSize: 54,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'Roboto')),
            textDirection: TextDirection.ltr)
          ..layout();
        painter.paint(
            c, Offset(89 - painter.width / 2, 72 - painter.height / 2));
        painter.dispose();
    }
    c.restore();
    _star(c, 29, 49, 10, lemon);
    _star(c, 172, 139, 11, snow);
  }

  @override
  bool shouldRepaint(_Illustration old) => old.item != item;
}
