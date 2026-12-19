import 'dart:math' as math;

/// Distances physiques en mètres, sauf pour l'orbite (km). Temps en secondes.
class LabPoint {
  final double x, y, z;
  const LabPoint(this.x, this.y, this.z);
  LabPoint operator +(LabPoint b) => LabPoint(x + b.x, y + b.y, z + b.z);
  LabPoint operator -(LabPoint b) => LabPoint(x - b.x, y - b.y, z - b.z);
  LabPoint operator *(double k) => LabPoint(x * k, y * k, z * k);
  double dot(LabPoint b) => x * b.x + y * b.y + z * b.z;
  double get norm => math.sqrt(dot(this));
}

String fmt3(double x, [int digits = 1]) =>
    x.toStringAsFixed(digits).replaceAll('.', ',');

class LabDial {
  final String label, unit;
  final double min, max, start, step;
  const LabDial(this.label, this.unit, this.min, this.max, this.start,
      [this.step = 1]);
  double quantize(double v) =>
      (min + ((v - min) / step).round() * step).clamp(min, max).toDouble();
  String display(double value) =>
      '${fmt3(value, step < 1 ? 2 : 0)} $unit'.trim();
}

enum LabScene {
  projectile(
      'Tir',
      LabDial('Vitesse initiale', 'm/s', 5, 30, 20),
      LabDial('Angle de tir', '°', 10, 80, 42),
      'Atteins une portée de 30 m à 0,5 m près.',
      'À 18 m/s, essaie 33° ou son complément 57°.',
      'La portée vaut v₀² sin(2θ) / g. La hauteur maximale vaut (v₀ sin θ)² / (2g). Le départ et l’arrivée sont au même niveau. On néglige le vent et les frottements.'),
  pendulum(
      'Pendule',
      LabDial('Longueur', 'm', 0.2, 2.5, 1.4, 0.05),
      LabDial('Amplitude', '°', 5, 75, 48),
      'Obtiens une période de 2 s à 0,02 s près.',
      'Essaie une longueur de 1 m et une amplitude de 10°.',
      'La pesanteur rappelle la masse vers la verticale. Pour les petites oscillations, T ≈ 2π√(L/g). Ici, le calcul conserve le sinus de l’angle, même à grande amplitude. Fil inextensible, masse ponctuelle, sans frottement.'),
  orbit(
      'Orbite',
      LabDial('Altitude', 'km', 200, 36000, 6000, 100),
      LabDial('Inclinaison', '°', 0, 75, 28),
      'Trouve une orbite de 100 min à 1 min près.',
      'Essaie 800 km. L’inclinaison change le plan orbital sans changer la période.',
      'Pour une orbite circulaire, v = √(μ/r) et T = 2πr/v. Le rayon r est la somme de 6 371 km et de l’altitude. Terre sphérique, μ = 398 600 km³/s². Le satellite est agrandi pour rester visible.');

  final String title, challenge, hint, explanation;
  final LabDial first, second;
  const LabScene(this.title, this.first, this.second, this.challenge, this.hint,
      this.explanation);
  static LabScene from(String? id) =>
      values.where((v) => v.name == id).firstOrNull ?? projectile;
}

class LabPhysics {
  static const g = 9.81, earth = 6371.0, mu = 398600.0;
  final LabScene scene;
  final double a, b;
  LabPhysics(this.scene, [double? first, double? second])
      : a = scene.first.quantize(first ?? scene.first.start),
        b = scene.second.quantize(second ?? scene.second.start);
  double get angle => b * math.pi / 180;
  double get range => a * a * math.sin(2 * angle) / g;
  double get peak => math.pow(a * math.sin(angle), 2) / (2 * g);
  // Grid intervals in metres. Quantized framing keeps changes of range visible.
  double get grid {
    if (scene == LabScene.pendulum)
      return a <= 0.6
          ? 0.1
          : a <= 1.5
              ? 0.25
              : 0.4;
    final minimum = math.max(range / 12.8, peak / 8);
    return const [0.1, 0.2, 0.4, 0.75, 1.0, 1.5, 2.5, 3.5, 5.0, 7.5]
        .firstWhere((v) => v >= minimum);
  }

  double get radius => earth + a;
  double get orbitalSpeed => math.sqrt(mu / radius);
  double get timeScale => scene == LabScene.orbit ? 600 : 1;
  late final double period = switch (scene) {
    LabScene.projectile => 2 * a * math.sin(angle) / g,
    LabScene.pendulum => _pendulumPeriod(),
    LabScene.orbit => 2 * math.pi * radius / orbitalSpeed,
  };

  // Exact period from the arithmetic-geometric mean expression for K(sin(θ₀/2)).
  double _pendulumPeriod() {
    double u = 1, v = math.cos(angle / 2);
    for (var i = 0; i < 7; i++) {
      final geometric = math.sqrt(u * v);
      u = (u + v) / 2;
      v = geometric;
    }
    return 2 * math.pi * math.sqrt(a / g) / u;
  }

  // RK4 integration of θ'' = −g sin θ / L, starting from rest.
  static const _steps = 360;
  late final List<double> _angles = _integrate();
  List<double> _integrate() {
    var theta = angle, omega = 0.0;
    final h = period / _steps;
    double accel(double x) => -g * math.sin(x) / a;
    final values = [theta];
    for (var i = 0; i < _steps; i++) {
      final k1 = accel(theta),
          v2 = omega + h * k1 / 2,
          k2 = accel(theta + h * omega / 2);
      final v3 = omega + h * k2 / 2, k3 = accel(theta + h * v2 / 2);
      final v4 = omega + h * k3, k4 = accel(theta + h * v3);
      theta += h * (omega + 2 * v2 + 2 * v3 + v4) / 6;
      omega += h * (k1 + 2 * k2 + 2 * k3 + k4) / 6;
      values.add(theta);
    }
    return values;
  }

  LabPoint at(double phase) {
    final f = phase.clamp(0.0, 1.0);
    switch (scene) {
      case LabScene.projectile:
        return LabPoint(range * f, 4 * peak * f * (1 - f), 0);
      case LabScene.pendulum:
        final i = f * _steps, j = math.min(i.floor(), _steps - 1);
        final theta = _angles[j] + (_angles[j + 1] - _angles[j]) * (i - j);
        return LabPoint(a * math.sin(theta), -a * math.cos(theta), 0);
      case LabScene.orbit:
        final t = f * 2 * math.pi;
        return LabPoint(
            radius * math.cos(t),
            radius * math.sin(t) * math.sin(angle),
            radius * math.sin(t) * math.cos(angle));
    }
  }

  bool get solved => switch (scene) {
        LabScene.projectile => (range - 30).abs() <= 0.5,
        LabScene.pendulum => (period - 2).abs() <= 0.02,
        LabScene.orbit => (period / 60 - 100).abs() <= 1,
      };
  List<(String, String)> get stats => switch (scene) {
        LabScene.projectile => [
            ('Portée', '${fmt3(range, 2)} m'),
            ('Sommet', '${fmt3(peak, 2)} m'),
            ('Vol', '${fmt3(period, 2)} s')
          ],
        LabScene.pendulum => [
            ('Période', '${fmt3(period, 3)} s'),
            ('Fréquence', '${fmt3(1 / period, 2)} Hz'),
            (
              'Vitesse max.',
              '${fmt3(math.sqrt(2 * g * a * (1 - math.cos(angle))), 2)} m/s'
            )
          ],
        LabScene.orbit => [
            ('Période', '${fmt3(period / 60)} min'),
            ('Vitesse', '${fmt3(orbitalSpeed, 2)} km/s'),
            ('Rayon', '${fmt3(radius, 0)} km')
          ],
      };
}
