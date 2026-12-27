import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'books_model.dart';

/// Rayons de la bibliothèque, dans l’ordre d’affichage.
const shelves = <String, List<String>>{
  'Sciences': [
    'Mathématiques',
    'Physique-Chimie',
    'Sciences de la Vie et de la Terre'
  ],
  'Lettres et sciences humaines': [
    'Français',
    'Philosophie',
    'Histoire-Géographie',
    'EDHC'
  ],
  'Langues vivantes': ['Anglais', 'Allemand', 'Espagnol'],
  'Arts et sport': ['Arts plastiques', 'Éducation musicale', 'EPS'],
};

Color subjectColor(String subject) => Color(switch (subject) {
      'Mathématiques' => 0xff3b2a9e,
      'Physique-Chimie' => 0xff0f4f7c,
      'Sciences de la Vie et de la Terre' => 0xff0b5f50,
      'Français' => 0xff8e1c50,
      'Philosophie' => 0xff3b3a50,
      'Histoire-Géographie' => 0xff7d4313,
      'EDHC' => 0xff0d5c6e,
      'Anglais' => 0xff24408f,
      'Allemand' => 0xff4b561b,
      'Espagnol' => 0xff98330f,
      'Arts plastiques' => 0xff70286f,
      'Éducation musicale' => 0xff553088,
      'EPS' => 0xffa02a3b,
      _ => 0xff40386b,
    });

String shortSubject(String subject) => switch (subject) {
      'Sciences de la Vie et de la Terre' => 'SVT',
      _ => subject,
    };

String levelName(String level, [String series = '']) => level == 'BEPC'
    ? 'Troisième · BEPC'
    : 'Terminale${series.isEmpty ? '' : ' $series'} · BAC';

/// Couverture dessinée. Décorative : le titre est toujours écrit à côté.
class BookCover extends StatelessWidget {
  const BookCover(this.book, {super.key, required this.width});
  final Book book;
  final double width;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
      child: SizedBox(
          width: width,
          height: width * 1.4,
          child: DecoratedBox(
              decoration: const BoxDecoration(boxShadow: [
                BoxShadow(
                    color: Color(0x2e181626),
                    blurRadius: 7,
                    offset: Offset(2, 3))
              ]),
              child: ClipRRect(
                  borderRadius: BorderRadius.horizontal(
                      left: Radius.circular(width * .025),
                      right: Radius.circular(width * .055)),
                  child: CustomPaint(
                      painter: _CoverPainter(book.subject),
                      child: Padding(
                          padding: EdgeInsets.fromLTRB(width * .17, width * .1,
                              width * .08, width * .09),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(book.level == 'BEPC' ? '3e' : 'Terminale',
                                    textScaler: TextScaler.noScaling,
                                    style: TextStyle(
                                        color: const Color(0xffffc95e),
                                        fontSize: width * .078,
                                        fontWeight: FontWeight.w700)),
                                const Spacer(),
                                SizedBox(
                                    width: double.infinity,
                                    child: Text(book.subject,
                                        maxLines: 4,
                                        textScaler: TextScaler.noScaling,
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: width *
                                                (book.subject.length > 24
                                                    ? .088
                                                    : .098),
                                            height: 1.12,
                                            letterSpacing: -.2,
                                            fontWeight: FontWeight.w800))),
                              ])))))));
}

class _CoverPainter extends CustomPainter {
  const _CoverPainter(this.subject);
  final String subject;
  @override
  void paint(Canvas canvas, Size size) {
    final color = subjectColor(subject);
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    // Dos du livre et pli.
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width * .085, size.height),
        Paint()..color = Color.lerp(color, Colors.black, .3)!);
    canvas.drawRect(
        Rect.fromLTWH(size.width * .085, 0, size.width * .012, size.height),
        Paint()..color = const Color(0x40ffffff));
    canvas.save();
    canvas.translate(size.width * .2, size.height * .19);
    canvas.scale(size.width * .68 / 100);
    _motif(canvas);
    canvas.restore();
  }

  void _motif(Canvas c) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xe6ffffff);
    final gold = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xffffc95e);
    final fill = Paint()..color = const Color(0x33ffffff);
    final dot = Paint()..color = const Color(0xffffc95e);
    void line(List<double> p, [Paint? paint, bool close = false]) {
      final path = Path()..moveTo(p[0], p[1]);
      for (var i = 2; i < p.length; i += 2) {
        path.lineTo(p[i], p[i + 1]);
      }
      if (close) path.close();
      c.drawPath(path, paint ?? pen);
    }

    void greeting(String word) {
      final path = Path()
        ..addRRect(RRect.fromRectAndRadius(
            const Rect.fromLTWH(4, 12, 92, 52), const Radius.circular(14)));
      c.drawPath(path, fill);
      c.drawPath(path, pen);
      line([26, 64, 22, 80, 42, 64]);
      final text = TextPainter(
          text: TextSpan(
              text: word,
              style: const TextStyle(
                  fontFamily: 'Roboto',
                  color: Color(0xffffc95e),
                  fontSize: 27,
                  fontWeight: FontWeight.w800)),
          textDirection: TextDirection.ltr)
        ..layout();
      text.paint(c, Offset(50 - text.width / 2, 38 - text.height / 2));
    }

    switch (subject) {
      case 'Mathématiques':
        line([38, 6, 4, 84, 96, 84], pen, true);
        line([21, 45, 67, 45], gold);
        for (final p in const [Offset(21, 45), Offset(67, 45)]) {
          c.drawCircle(p, 4, dot);
        }
      case 'Physique-Chimie':
        c.drawPath(
            Path()
              ..moveTo(24, 56)
              ..lineTo(8, 84)
              ..quadraticBezierTo(6, 92, 15, 92)
              ..lineTo(85, 92)
              ..quadraticBezierTo(94, 92, 92, 84)
              ..lineTo(76, 56)
              ..close(),
            fill);
        c.drawPath(
            Path()
              ..moveTo(38, 6)
              ..lineTo(38, 32)
              ..lineTo(8, 84)
              ..quadraticBezierTo(6, 92, 15, 92)
              ..lineTo(85, 92)
              ..quadraticBezierTo(94, 92, 92, 84)
              ..lineTo(62, 32)
              ..lineTo(62, 6),
            pen);
        line([31, 6, 69, 6]);
        line([24, 56, 76, 56], gold);
        c.drawCircle(const Offset(43, 74), 5, gold);
        c.drawCircle(const Offset(61, 68), 3, dot);
      case 'Sciences de la Vie et de la Terre':
        final leaf = Path()
          ..moveTo(14, 90)
          ..cubicTo(-2, 40, 40, 6, 92, 8)
          ..cubicTo(98, 60, 62, 100, 14, 90);
        c.drawPath(leaf, fill);
        c.drawPath(leaf, pen);
        line([6, 98, 74, 28], gold);
        for (final v in const [28.0, 44.0, 60.0]) {
          line([v, 104 - v - 2, v + 1, 104 - v - 24], gold);
          line([v, 104 - v - 2, v + 22, 104 - v - 2], gold);
        }
      case 'Histoire-Géographie':
        c.drawCircle(const Offset(50, 50), 43, fill);
        c.drawCircle(const Offset(50, 50), 43, pen);
        c.drawOval(
            Rect.fromCenter(
                center: const Offset(50, 50), width: 40, height: 86),
            pen);
        line([50, 7, 50, 93]);
        line([7, 50, 93, 50], gold);
        line([14, 27, 86, 27]);
        line([14, 73, 86, 73]);
      case 'Français':
        for (final (x, paint) in [(2.0, pen), (20.0, gold)]) {
          line([x + 17, 26, x, 50, x + 17, 74], paint);
          line([83 - x, 26, 100 - x, 50, 83 - x, 74], paint);
        }
      case 'Philosophie':
        line([12, 14, 88, 14]);
        line([20, 24, 80, 24], gold);
        for (final x in const [30.0, 43.5, 57.0, 70.0]) {
          line([x, 30, x, 78]);
        }
        line([20, 84, 80, 84], gold);
        line([12, 94, 88, 94]);
      case 'EDHC':
        line([50, 8, 50, 88], gold);
        line([28, 92, 72, 92], gold);
        line([14, 24, 86, 24]);
        for (final x in const [14.0, 86.0]) {
          line([x - 13, 58, x, 24, x + 13, 58]);
          c.drawArc(
              Rect.fromCenter(center: Offset(x, 58), width: 28, height: 26),
              0,
              math.pi,
              true,
              fill);
          c.drawArc(
              Rect.fromCenter(center: Offset(x, 58), width: 28, height: 26),
              0,
              math.pi,
              true,
              pen);
        }
      case 'Anglais':
        greeting('Hello');
      case 'Allemand':
        greeting('Hallo');
      case 'Espagnol':
        greeting('Hola');
      case 'Arts plastiques':
        c.drawCircle(const Offset(36, 38), 28, fill);
        c.drawCircle(const Offset(36, 38), 28, pen);
        line([62, 24, 96, 88, 28, 88], gold, true);
        c.drawRect(const Rect.fromLTWH(6, 56, 34, 34), pen);
      case 'Éducation musicale':
        for (var i = 0; i < 5; i++) {
          line(
              [2, 22.0 + i * 14, 98, 22.0 + i * 14],
              Paint()
                ..color = const Color(0x88ffffff)
                ..strokeWidth = 2
                ..style = PaintingStyle.stroke);
        }
        line([38, 78, 38, 14, 78, 6, 78, 66], gold);
        for (final p in const [Offset(29, 78), Offset(69, 66)]) {
          c.save();
          c.translate(p.dx, p.dy);
          c.rotate(-.35);
          c.drawOval(
              Rect.fromCenter(center: Offset.zero, width: 21, height: 15), dot);
          c.restore();
        }
      case 'EPS':
        for (var i = 0; i < 4; i++) {
          final d = i * 9.0;
          c.drawRRect(
              RRect.fromRectAndRadius(
                  Rect.fromLTRB(2 + d, 14 + d, 98 - d, 86 - d),
                  Radius.circular(36 - d)),
              i == 1 ? gold : pen);
        }
        line([50, 14, 50, 41], gold);
      default:
        line([50, 24, 50, 88], gold);
        c.drawPath(
            Path()
              ..moveTo(50, 24)
              ..quadraticBezierTo(28, 8, 4, 18)
              ..lineTo(4, 80)
              ..quadraticBezierTo(28, 72, 50, 88)
              ..quadraticBezierTo(72, 72, 96, 80)
              ..lineTo(96, 18)
              ..quadraticBezierTo(72, 8, 50, 24),
            pen);
    }
  }

  @override
  bool shouldRepaint(_CoverPainter old) => old.subject != subject;
}
