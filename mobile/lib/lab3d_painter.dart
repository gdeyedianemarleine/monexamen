import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'lab3d_model.dart';

const _mint = Color(0xff6ff3d2),
    _purple = Color(0xff9377ff),
    _ice = Color(0xffe0f5ff);
typedef V = LabPoint;

class LabPerspective {
  final double yaw, pitch, zoom;
  final Size size;
  LabPerspective(this.size, this.yaw, this.pitch, this.zoom);
  late final V right = V(math.cos(yaw), 0, -math.sin(yaw));
  late final V up = V(-math.sin(yaw) * math.sin(pitch), math.cos(pitch),
      -math.cos(yaw) * math.sin(pitch));
  late final V eye = V(math.sin(yaw) * math.cos(pitch), math.sin(pitch),
      math.cos(yaw) * math.cos(pitch));
  double scale(V p) =>
      zoom *
      math.min(size.width / 8.6, size.height / 6.8) *
      14 /
      (14 - p.dot(eye));
  Offset project(V p) =>
      size.center(Offset.zero) + Offset(p.dot(right), -p.dot(up)) * scale(p);
}

class ExperimentPainter extends CustomPainter {
  final LabPhysics model;
  final Animation<double> phase;
  final double yaw, pitch, zoom;
  late LabPerspective camera;
  late Canvas c;
  ExperimentPainter(this.model, this.phase, this.yaw, this.pitch, this.zoom)
      : super(repaint: phase);
  @override
  bool shouldRepaint(ExperimentPainter old) =>
      old.model != model ||
      old.phase != phase ||
      old.yaw != yaw ||
      old.pitch != pitch ||
      old.zoom != zoom;

  void line(V a, V b, Color col, [double width = 1]) {
    c.drawLine(
        camera.project(a),
        camera.project(b),
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width
          ..color = col);
  }

  void face(List<V> pts, Color col) {
    c.drawPath(Path()..addPolygon(pts.map(camera.project).toList(), true),
        Paint()..color = col);
  }

  void sphere(V p, double radius, Color base, {bool shine = true}) {
    final r = radius * camera.scale(p), o = camera.project(p);
    final rect = Rect.fromCircle(center: o, radius: r);
    if (shine) {
      c.drawCircle(
          o,
          2.5 * r,
          Paint()
            ..shader = RadialGradient(colors: [
              base.withValues(alpha: 0.42),
              base.withValues(alpha: 0)
            ]).createShader(Rect.fromCircle(center: o, radius: r * 2.5)));
    }
    c.drawCircle(
        o,
        r,
        Paint()
          ..shader = RadialGradient(
              center: const Alignment(-0.38, -0.46),
              radius: 0.82,
              colors: [
                shine ? _ice : const Color(0xff50e5dd),
                base,
                Color.lerp(base, Colors.black, 0.65)!,
                const Color(0xff090f29)
              ],
              stops: const [
                0,
                0.32,
                0.72,
                1
              ]).createShader(rect));
    c.drawCircle(
        o,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = base.withValues(alpha: 0.64)
          ..strokeWidth = 1.2);
  }

  void shadow(V p, double ground) {
    final h = p.y - ground;
    final center = V(p.x + h * 0.33, ground, p.z + h * 0.14);
    for (var j = 1; j <= 4; j++) {
      final r = 0.13 + (0.045 + 0.012 * h) * j;
      face([
        for (int i = 0; i < 28; i++)
          center +
              V(r * math.cos(i * math.pi / 14), 0,
                  r * math.sin(i * math.pi / 14))
      ], const Color(0xff020218).withValues(alpha: 0.3 / (1 + h * 0.4)));
    }
  }

  void floor(double y) {
    V v(double x, double z) => V(x, y, z);
    face([v(-4, -3), v(4, -3), v(4, 3), v(-4, 3)], const Color(0x882d285d));
    for (int i = -8; i <= 8; i++) {
      final color = i == 0 ? const Color(0x927d75cd) : const Color(0x424f6298);
      line(v(i / 2, -3), v(i / 2, 3), color);
      if (i.abs() <= 6) line(v(-4, i / 2), v(4, i / 2), color);
    }
  }

  void path(V Function(double) at, {bool Function(V)? visible}) {
    for (int i = 0; i < 120; i++) {
      final from = at(i / 120), to = at((i + 1) / 120);
      if (visible != null && !visible(to)) continue;
      if (i / 120 <= phase.value) {
        line(from, to, _mint, 2.2);
      } else if (i.isEven) {
        line(from, to, const Color(0xffaba4ee), 1.5);
      }
    }
  }

  void throwBall() {
    final scale = 0.5 / model.grid;
    final ground = -model.peak * scale / 2 - 0.15;
    V at(double t) =>
        model.at(t) * scale + V(-model.range * scale / 2, ground, 0);
    floor(ground);
    final ball = at(phase.value);
    shadow(ball, ground);
    for (final f in [0.0, 1.0]) {
      final p = at(f);
      for (int j = 0; j < 36; j++) {
        V ring(int i) =>
            p +
            V(0.32 * math.cos(i * math.pi / 18), 0,
                0.32 * math.sin(i * math.pi / 18));
        line(ring(j), ring(j + 1), f == 0 ? _purple : _mint, 2.2);
      }
    }
    final projection = V(ball.x, ground, ball.z);
    line(at(0), projection, const Color(0xff8f7aff), 2);
    for (int i = 0; i < 12; i += 2) {
      line(projection + (ball - projection) * (i / 12),
          projection + (ball - projection) * ((i + 1) / 12), _ice);
    }
    path(at);
    sphere(ball, 0.21, const Color(0xffffb246));
  }

  void pendulum() {
    final scale = 0.5 / model.grid;
    final pivot = V(0, model.a * scale / 2, 0),
        base = -model.a * scale / 2 - 0.48;
    V at(double t) => model.at(t) * scale + pivot;
    floor(base);
    final bob = at(phase.value);
    shadow(bob, base);
    final support = pivot + const V(0, 0, -0.82);
    line(V(0, base, -0.82), support, _purple, 7);
    line(support, pivot, _purple, 6);
    line(pivot, V(0, base, 0), const Color(0x77b8ccff));
    path(at);
    line(pivot, bob, _ice, 2.5);
    sphere(pivot, 0.10, _purple);
    sphere(bob, 0.23, const Color(0xffffa84b));
  }

  void orbit() {
    final r = 2.82 * LabPhysics.earth / model.radius;
    V at(double t) => model.at(t) * (2.82 / model.radius);
    final origin = const V(0, 0, 0), p = at(phase.value);
    // Reject points whose ray from the camera crosses the globe.
    bool visible(V point) {
      final eye = camera.eye * 14, ray = point - eye;
      final hit = (-ray.dot(eye) / ray.dot(ray)).clamp(0.0, 1.0);
      return (eye + ray * hit).norm >= r - 1e-6;
    }

    final o = camera.project(origin);
    final halo = r * camera.scale(origin) * 1.35;
    c.drawCircle(
        o,
        halo,
        Paint()
          ..shader = const RadialGradient(colors: [
            Color(0xff255eae),
            Color(0x773395dc),
            Color(0x00217af1)
          ], stops: [
            0,
            0.65,
            1
          ]).createShader(Rect.fromCircle(center: o, radius: halo)));
    void satellite() {
      final radial = p * (1 / 2.82);
      final tangent = (at(phase.value + 0.001) - at(phase.value - 0.001)) *
          (1 / (2 * 2.82 * math.sin(math.pi * 0.002)));
      final transverse = V(0, math.cos(model.angle), -math.sin(model.angle));
      for (final sign in [-1, 1]) {
        V panel(double s, double t) =>
            p + tangent * (s * sign) + (transverse * 0.7 + radial * 0.7) * t;
        line(p, panel(0.5, 0), _ice, 3);
        final corners = [
          panel(0.2, -0.17),
          panel(0.68, -0.17),
          panel(0.68, 0.17),
          panel(0.2, 0.17)
        ];
        face(corners, const Color(0xff7153ec));
        for (int i = 0; i < 4; i++) {
          line(corners[i], corners[(i + 1) % 4], _ice);
        }
        for (int i = 1; i < 3; i++) {
          line(panel(0.2 + i * 0.16, -0.17), panel(0.2 + i * 0.16, 0.17), _ice);
        }
      }
      sphere(p, 0.17, const Color(0xffffbd54));
    }

    if (p.dot(camera.eye) < 0) satellite();
    sphere(origin, r, const Color(0xff266ad2), shine: false);
    V globe(double lat, double lon) => V(r * math.cos(lat) * math.sin(lon),
        r * math.sin(lat), r * math.cos(lat) * math.cos(lon));
    for (int i = -5; i <= 5; i++) {
      for (int j = 0; j < 72; j++) {
        final a = i * math.pi / 12, b = j * math.pi / 36;
        final start = globe(a, b);
        if (start.dot(camera.eye) > r * r / 14)
          line(start, globe(a, b + math.pi / 36),
              i == 0 ? const Color(0x9979ffe3) : const Color(0x4065e6ff));
        final m = globe(b, 2 * a);
        if (m.dot(camera.eye) > r * r / 14)
          line(m, globe(b + math.pi / 36, 2 * a), const Color(0x2865e6ff));
      }
    }
    path(at, visible: visible);
    if (p.dot(camera.eye) >= 0) satellite();
  }

  @override
  void paint(Canvas canvas, Size size) {
    c = canvas;
    camera = LabPerspective(size, yaw, pitch, zoom);
    final bounds = Offset.zero & size;
    c.save();
    c.clipRect(bounds);
    c.drawRect(
        bounds,
        Paint()
          ..shader = const RadialGradient(
              center: Alignment(0, -0.3),
              radius: 0.82,
              colors: [
                Color(0xff342769),
                Color(0xff161838),
                Color(0xff0b1025)
              ]).createShader(bounds));
    final stars = math.Random(48);
    for (int i = 0; i < 130; i++) {
      c.drawCircle(
          Offset(size.width * stars.nextDouble(),
              size.height * stars.nextDouble()),
          0.25 + stars.nextDouble() * 0.75,
          Paint()..color = const Color(0x80c9d2fc));
    }
    switch (model.scene) {
      case LabScene.projectile:
        throwBall();
      case LabScene.pendulum:
        pendulum();
      case LabScene.orbit:
        orbit();
    }
    c.restore();
  }
}
