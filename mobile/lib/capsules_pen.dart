import 'dart:math' as math;
import 'package:flutter/material.dart';

const capsuleNight = Color(0xff141933);
const mint = Color(0xff73f4d6),
    gold = Color(0xffffc47a),
    violet = Color(0xffb3a4ff),
    rose = Color(0xffff9db0),
    pale = Color(0xffc9cfee),
    faint = Color(0xff333b60);

/// Crayon commun aux capsules. La scène est dessinée sur 340 unités de large.
class CapsulePen {
  CapsulePen(this.canvas, {this.labels = true, this.boxes});
  final Canvas canvas;
  final bool labels;

  /// Rectangles des textes posés, relevés par les tests de lisibilité.
  final List<(String, Rect)>? boxes;
  final Paint _paint = Paint()
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Paint _fill(Color color) => _paint
    ..style = PaintingStyle.fill
    ..color = color;
  Paint _stroke(Color color, double width) => _paint
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..color = color;

  void line(double x, double y, double u, double v,
          [Color color = Colors.white, double width = 2]) =>
      canvas.drawLine(Offset(x, y), Offset(u, v), _stroke(color, width));

  void dashed(double x, double y, double u, double v,
      [Color color = pale, double width = 1.4]) {
    final length = math.sqrt((u - x) * (u - x) + (v - y) * (v - y));
    if (length == 0) return;
    final dx = (u - x) / length, dy = (v - y) / length;
    for (double s = 0; s < length; s += 7) {
      final e = math.min(length, s + 4);
      line(x + dx * s, y + dy * s, x + dx * e, y + dy * e, color, width);
    }
  }

  void arrow(double x, double y, double u, double v,
      [Color color = gold, double width = 2]) {
    line(x, y, u, v, color, width);
    final angle = math.atan2(v - y, u - x);
    for (final side in [-.5, .5]) {
      line(u, v, u - 7 * math.cos(angle + side), v - 7 * math.sin(angle + side),
          color, width);
    }
  }

  void dot(double x, double y, double radius, Color color) =>
      canvas.drawCircle(Offset(x, y), radius, _fill(color));
  void ring(double x, double y, double radius, Color color,
          [double width = 2]) =>
      canvas.drawCircle(Offset(x, y), radius, _stroke(color, width));
  void oval(Rect rect, Color color) => canvas.drawOval(rect, _fill(color));
  void ovalLine(Rect rect, Color color, [double width = 2]) =>
      canvas.drawOval(rect, _stroke(color, width));
  void box(Rect rect, Color color, [double radius = 5]) => canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)), _fill(color));
  void frame(Rect rect, Color color, [double radius = 5, double width = 2]) =>
      canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)),
          _stroke(color, width));
  void shape(Path path, Color color) => canvas.drawPath(path, _fill(color));
  void trace(Path path, Color color, [double width = 2]) =>
      canvas.drawPath(path, _stroke(color, width));

  /// Pose [value] centré en hauteur sur [y]. [align] vaut −1 à gauche de [x],
  /// 0 centré, 1 à droite.
  void text(String value, double x, double y,
      {Color color = Colors.white, double size = 13.5, int align = 0}) {
    if (!labels) return;
    final painter = TextPainter(
        text: TextSpan(
            text: value,
            style: TextStyle(
                fontFamily: 'Roboto',
                fontFamilyFallback: const ['DejaVu'],
                fontSize: size,
                height: 1.1,
                fontWeight: FontWeight.w700,
                color: color)),
        textDirection: TextDirection.ltr)
      ..layout();
    final left = align > 0
        ? x
        : align < 0
            ? x - painter.width
            : x - painter.width / 2;
    final origin = Offset(left, y - painter.height / 2);
    boxes?.add((value, origin & painter.size));
    painter.paint(canvas, origin);
    painter.dispose();
  }
}

/// Description d’une capsule. [measure] et [paint] reçoivent un temps de 0 à 4,
/// une unité par étape.
class CapsuleSpec {
  const CapsuleSpec(
      {required this.id,
      required this.title,
      required this.short,
      required this.level,
      required this.subject,
      required this.scene,
      required this.captions,
      required this.measure,
      required this.paint,
      this.height = 200,
      this.seconds = 32,
      this.cover = 3.99,
      this.lessons = const []});
  final String id, title, short, level, subject, scene;
  final List<String> captions;
  final String Function(double t) measure;
  final void Function(CapsulePen pen, double t) paint;
  final double height, cover;
  final int seconds;

  /// Titres exacts des leçons de assets/lessons.json traitées par la capsule.
  final List<String> lessons;
}
