import 'dart:math' as math;
import 'dart:ui' as ui;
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
  final String light;
  Color get glow => switch (light) {
        'aube' => const Color(0xff843d4c),
        'aurore' => const Color(0xff0a6565),
        _ => const Color(0xff342769)
      };
  late LabPerspective camera;
  late Canvas c;
  ExperimentPainter(this.model, this.phase, this.yaw, this.pitch, this.zoom,
      {this.light = "azur"})
      : super(repaint: phase);
  @override
  bool shouldRepaint(ExperimentPainter old) =>
      old.model != model ||
      old.phase != phase ||
      old.light != light ||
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

  // Textured mesh on a sphere. Land and cloud bands are illustrative.
  static final List<(V, Color)> _surface = _makeSurface();
  static const _lon = 96, _lat = 48;
  static List<(V, Color)> _makeSurface() {
    final samples = <(V, Color)>[];
    final sun = const V(0.56, 0.73, -0.39);
    for (int i = 0; i <= _lat; i++) {
      final a = (i / _lat - 0.5) * math.pi;
      for (int j = 0; j <= _lon; j++) {
        final b = j / _lon * 2 * math.pi;
        final v = V(
            math.cos(a) * math.sin(b), math.sin(a), math.cos(a) * math.cos(b));
        final x = v.x, y = v.y, z = v.z;
        final land = math.cos(5 * x - 3 * y) +
            math.sin(5 * z + 3 * y) +
            0.55 * math.sin(11 * x + 5 * z) +
            0.4 * math.cos(17 * y - 8 * x) +
            0.22 * math.sin(27 * z + 19 * x);
        final cloud = math.cos(23 * y + 3 * math.sin(4 * x + 4 * z)) +
            math.sin(11 * x + 8 * y) +
            0.6 * math.cos(23 * x + 19 * z);
        var col = land > 0.6
            ? Color.lerp(
                const Color(0xff38a698), const Color(0xffd3b478), land / 3)!
            : Color.lerp(const Color(0xff134394), const Color(0xff23b4d2),
                (land + 2.6) / 4)!;
        col = Color.lerp(
            col,
            _ice,
            math
                .max((cloud - 1.05) * 0.62, (y.abs() - 0.94) * 16)
                .clamp(0, 1))!;
        final day = (v.dot(sun) * 1.45 + 0.22).clamp(0.0, 1.0);
        samples.add((v, Color.lerp(const Color(0xff091633), col, day)!));
      }
    }
    return samples;
  }

  // Orbit animation changes only the spacecraft. Keep the projected globe
  // while this painter's immutable camera pose and the canvas size are fixed.
  ui.Picture? _planet;
  Size? _planetSize;

  void globeTexture(double r) {
    if (_planetSize != camera.size) {
      _planet?.dispose();
      final recorder = ui.PictureRecorder();
      _buildGlobe(Canvas(recorder), r);
      _planet = recorder.endRecording();
      _planetSize = camera.size;
    }
    c.drawPicture(_planet!);
  }

  void _buildGlobe(Canvas target, double r) {
    final points = <Offset>[], colors = <Color>[], indices = <int>[];
    final eye = camera.eye;
    for (final (v, col) in _surface) {
      points.add(camera.project(v * r));
      final t = (1 - v.dot(eye) + r / 14).clamp(0.0, 1.0);
      colors.add(
          Color.lerp(col, const Color(0xff8ae5ff), math.pow(t, 6) * 0.65)!);
    }
    for (int j = 0; j < _lat; j++) {
      for (int i = 0; i < _lon; i++) {
        final n = j * (_lon + 1) + i, m = n + _lon + 1;
        if (_surface[n].$1.dot(eye) > r / 14 - 0.12) {
          indices.addAll([n, n + 1, m, m, n + 1, m + 1]);
        }
      }
    }
    final mesh = ui.Vertices(ui.VertexMode.triangles, points,
        colors: colors, indices: indices);
    target.drawVertices(mesh, BlendMode.src, Paint());
    mesh.dispose();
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
    for (int i = 0; i < 4; i++) {
      final a = const [(-4.0, -3.0), (4.0, -3.0), (4.0, 3.0), (-4.0, 3.0)];
      final b = v(a[i].$1, a[i].$2),
          e = v(a[(i + 1) % 4].$1, a[(i + 1) % 4].$2);
      const h = V(0, 0.15, 0);
      face([b, e, e - h, b - h], const Color(0xff100e2f));
      line(b - h, e - h, const Color(0x668974ed), 1.4);
    }
    final pad = Path()
      ..addPolygon(
          [v(-4, -3), v(4, -3), v(4, 3), v(-4, 3)].map(camera.project).toList(),
          true);
    c.drawPath(
        pad,
        Paint()
          ..shader = RadialGradient(colors: [
            Color.lerp(glow, _ice, 0.16)!,
            const Color(0xff1b1e42)
          ], radius: 0.59)
              .createShader(pad.getBounds()));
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
    sphere(ball, 0.21, const Color(0xffff9d31));
    // Seams turn with the ball. Rotation is purely visual.
    for (int k = 0; k < 3; k++) {
      final phi = phase.value * math.pi * 3 + k * math.pi / 3;
      V seam(double t) => V(math.sin(t) * math.cos(phi), math.cos(t),
          math.sin(t) * math.sin(phi));
      for (int j = 0; j < 28; j++) {
        final u = seam(j * math.pi / 28), v = seam((j + 1) * math.pi / 28);
        if (u.dot(camera.eye) > 0)
          line(
              ball + u * 0.203, ball + v * 0.203, const Color(0x99451a09), 1.1);
      }
    }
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
    final foot = V(0, base, -0.82);
    for (final x in [-0.62, 0.62]) {
      line(foot + V(x, 0, 0), foot + const V(0, 0.55, 0),
          const Color(0xff8277ac), 4);
      line(foot + V(x, 0, 0), foot, _ice, 6);
    }
    line(foot, support, _purple, 8);
    line(
        foot + camera.right * 0.035, support + camera.right * 0.035, _ice, 1.5);
    line(support, pivot, _purple, 6);
    line(pivot, V(0, base, 0), const Color(0x77b8ccff));
    path(at);
    line(pivot, bob, _ice, 2.5);
    sphere(pivot, 0.10, _purple);
    sphere(bob, 0.23, const Color(0xffffa84b));
    final n = (pivot - bob) * (1 / (pivot - bob).norm);
    final tangent = V(n.y, -n.x, 0);
    for (int j = 0; j < 40; j++) {
      V band(int j) =>
          tangent * math.cos(j * math.pi / 20) +
          V(0, 0, math.sin(j * math.pi / 20));
      if (band(j).dot(camera.eye) > 0)
        line(bob + band(j) * 0.224, bob + band(j + 1) * 0.224, _ice, 1.4);
    }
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
    globeTexture(r);
    V globe(double lat, double lon) => V(r * math.cos(lat) * math.sin(lon),
        r * math.sin(lat), r * math.cos(lat) * math.cos(lon));
    for (int i = -5; i <= 5; i++) {
      for (int j = 0; j < 72; j++) {
        final a = i * math.pi / 12, b = j * math.pi / 36;
        final start = globe(a, b);
        if (start.dot(camera.eye) > r * r / 14)
          line(start, globe(a, b + math.pi / 36),
              i == 0 ? const Color(0x9979ffe3) : const Color(0x2965e6ff));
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
          ..shader = RadialGradient(
                  center: const Alignment(0, -0.3),
                  radius: 0.82,
                  colors: [glow, Color(0xff161838), Color(0xff0b1025)])
              .createShader(bounds));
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
