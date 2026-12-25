import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'capsules_math.dart';
import 'capsules_pen.dart';

const _notebook = [Color(0xff6746f6), Color(0xff078877), Color(0xffa15827)];

final mathsCapsules = <CapsuleSpec>[
  CapsuleSpec(
      id: 'tangente',
      title: 'De la sécante à la tangente',
      short: 'Tangente',
      level: 'BAC',
      subject: 'Mathématiques',
      height: 170,
      seconds: 24,
      cover: 1.2,
      lessons: const ['Dérivée et tangente'],
      scene:
          'Courbe de f(x) = x²/2 dans un repère. Une droite passe par A(1 ; 0,5) et par B, qui glisse vers A le long de la courbe.',
      captions: const [
        'Sur f(x) = x²/2, la sécante relie A(1 ; 0,5) à B(2 ; 2). Sa pente vaut (2 − 0,5) / (2 − 1) = 1,5.',
        'B se rapproche de A. Pour un écart h non nul entre les abscisses, la pente vaut [f(1 + h) − f(1)] / h = 1 + h/2.',
        'Quand h tend vers 0, la pente tend vers 1. C’est la dérivée en 1. On ne divise jamais par zéro.',
        'La tangente passe par A et monte d’une unité quand x augmente de 1. Son équation est y = 0,5 + (x − 1) = x − 0,5.',
      ],
      measure: (t) => _gap(t) == 0
          ? 'Tangente   •   pente = 1'
          : 'Sécante   •   pente ≈ ${fr(1 + _gap(t) / 2)}',
      paint: _tangent),
  CapsuleSpec(
      id: 'proportion',
      title: 'Le prix est-il proportionnel ?',
      short: 'Prix',
      level: 'BEPC',
      subject: 'Mathématiques',
      height: 170,
      seconds: 24,
      scene:
          'Des cahiers alignés et numérotés, chacun avec son prix de 250 F CFA. Leur nombre passe de un à trois, cinq puis six.',
      captions: const [
        'Un cahier coûte 250 F CFA. Il n’y a ni frais fixes ni remise.',
        'Trois cahiers coûtent trois fois le prix d’un cahier. On multiplie la quantité par 250.',
        'Pour cinq cahiers, vérifie le prix par cahier. 1 250 ÷ 5 = 250, comme 750 ÷ 3 = 250.',
        'Pour six cahiers, on peut doubler le prix de trois cahiers. 750 × 2 = 1 500 F CFA. Vérifie avec 6 × 250.',
      ],
      measure: (t) => '${_count(t)} × 250 = ${_count(t) * 250} F CFA',
      paint: _proportion),
  CapsuleSpec(
      id: 'balance',
      title: 'Résoudre avec une balance',
      short: 'Balance',
      level: 'BEPC',
      subject: 'Mathématiques',
      cover: 1,
      lessons: const ['Équations et balance'],
      scene:
          'Balance à deux plateaux. À gauche, trois sachets marqués x et un poids de 150. À droite, un total de 900.',
      captions: const [
        'Trois cahiers à x francs et une règle à 150 F coûtent 900 F. Les deux plateaux s’équilibrent, donc 3x + 150 = 900.',
        'On retire 150 à gauche et la balance penche. On retire aussi 150 à droite et l’équilibre revient. Il reste 3x = 750.',
        'On partage chaque plateau en trois parts égales. Un sachet équilibre 750 ÷ 3 = 250.',
        'On vérifie dans l’énoncé. On remplace x par 250 et on remet la règle. 3 × 250 + 150 redonne bien 900.',
      ],
      measure: _balanceMeasure,
      paint: _balance),
  CapsuleSpec(
      id: 'pythagore',
      title: 'Pythagore par les aires',
      short: 'Pythagore',
      level: 'BEPC',
      subject: 'Mathématiques',
      height: 196,
      cover: 1,
      lessons: const ['Pythagore et diagonales'],
      scene:
          'Un carré de 17 m de côté contient quatre triangles rectangles identiques, de côtés 5 m et 12 m. La surface restante change de forme quand les triangles glissent.',
      captions: const [
        'La diagonale d de la cour coupe le rectangle de 12 m sur 5 m en deux triangles rectangles. On place quatre de ces triangles dans un carré de 17 m de côté.',
        'Au centre reste un carré de côté d. Son aire vaut 17² − 4 × 30 = 289 − 120 = 169 m².',
        'Deux triangles glissent sans changer de taille. La surface libre change de forme, mais son aire reste égale à 169 m².',
        'La surface libre forme maintenant un carré de 12 m et un carré de 5 m. Donc d² = 12² + 5² = 169 et d = 13 m.',
      ],
      measure: (t) => t < 1
          ? '4 triangles de ${fr(12 * 5 / 2, 0)} m²'
          : t < 2
              ? 'd² = 289 − 120 = ${fr(pythagorasFreeArea(12, 5), 0)} m²'
              : t < 3
                  ? 'Surface libre = ${fr(pythagorasFreeArea(12, 5), 0)} m²'
                  : 'd = √(144 + 25) = ${fr(hypotenuse(12, 5), 0)} m',
      paint: _pythagoras),
  CapsuleSpec(
      id: 'thales',
      title: 'Thalès, un même rapport',
      short: 'Thalès',
      level: 'BEPC',
      subject: 'Mathématiques',
      height: 190,
      cover: 3,
      lessons: const ['Révision · Calculer une longueur avec Thalès'],
      scene:
          'Triangle ABC avec AB = 6 cm, AC = 9 cm et BC = 12 cm. M est sur AB, N sur AC, et le segment MN est parallèle à BC.',
      captions: const [
        'Dans ABC, on a AB = 6 cm, AC = 9 cm et BC = 12 cm. M est sur [AB] avec AM = 4 cm. Le rapport AM/AB vaut 4/6 = 2/3.',
        'La parallèle à (BC) passant par M coupe [AC] en N. D’après le théorème de Thalès, AN/AC = 2/3, donc AN = 9 × 2/3 = 6 cm.',
        'BC est partagé en trois parts de 4 cm. Une copie de [MN] glisse vers [BC], elle recouvre deux parts sur trois.',
        'Le troisième rapport est le même, MN/BC = 2/3. On obtient MN = 12 × 2/3 = 8 cm.',
      ],
      measure: (t) => t < 1
          ? 'AM/AB = 4/6 = 2/3'
          : t < 2
              ? 'AN = 9 × 4/6 = ${fr(thales(9, 4, 6), 0)} cm'
              : t < 3
                  ? 'MN/BC = 2/3'
                  : 'MN = 12 × 4/6 = ${fr(thales(12, 4, 6), 0)} cm',
      paint: _thales),
  CapsuleSpec(
      id: 'integrale',
      title: 'L’intégrale, limite de rectangles',
      short: 'Intégrale',
      level: 'BAC',
      subject: 'Mathématiques',
      height: 196,
      cover: 1.8,
      lessons: const ['Mesurer une aire par intégration'],
      scene:
          'Droite y = 2x + 1 au-dessus de l’axe horizontal entre x = 0 et x = 3. Des rectangles de plus en plus fins remplissent l’aire sous la droite.',
      captions: const [
        'Le panneau est limité par la droite y = 2x + 1, l’axe horizontal, x = 0 et x = 3, en mètres. On cherche son aire.',
        'Avec trois rectangles de 1 m de large, on additionne 1 + 3 + 5 = 9 m². Chacun reste sous la droite, l’aire est sous-estimée.',
        'On double le nombre de rectangles. Les triangles oubliés rétrécissent et la somme augmente vers 12 sans le dépasser.',
        'La limite est l’intégrale. Avec F(x) = x² + x, on a F(3) − F(0) = 12 m². Le trapèze confirme, (1 + 7) × 3 / 2 = 12.',
      ],
      measure: (t) => t < 1
          ? 'De f(0) = ${fr(panelEdge(0), 0)} à f(3) = ${fr(panelEdge(3), 0)} m'
          : t < 3
              ? '${_rectangles(t)} rectangles   •   somme = ${fr(leftRectangles(panelEdge, 0, 3, _rectangles(t)))} m²'
              : 'Aire = F(3) − F(0) = 12 m²',
      paint: _integral),
  CapsuleSpec(
      id: 'suite',
      title: 'Une suite géométrique grandit',
      short: 'Suite',
      level: 'BAC',
      subject: 'Mathématiques',
      lessons: const ['Suites géométriques et croissance'],
      scene:
          'Diagramme en barres du nombre de livres. Chaque barre reprend la précédente et ajoute 20 % de sa hauteur.',
      captions: const [
        'Le fonds initial compte u₀ = 500 livres. Il augmente de 20 % par an, donc on multiplie chaque année par q = 1,2.',
        'La première année, on ajoute 20 % de 500, soit 100 livres. u₁ = 500 × 1,2 = 600.',
        'La deuxième année, on ajoute 20 % de 600, soit 120 livres. u₂ = 500 × 1,2² = 720. Le gain a augmenté.',
        'Après trois ans, u₃ = 500 × 1,2³ = 864. Les pointillés montrent un ajout fixe de 100 livres par an, qui donnerait 800.',
      ],
      measure: (t) {
        final n = math.min(3, t.floor());
        final value = fr(geometricTerm(500, 1.2, n), 0);
        return n == 0
            ? 'u₀ = 500 livres'
            : 'u${'₀₁₂₃'[n]} = ${fr(geometricTerm(500, 1.2, n - 1), 0)} × 1,2 = $value livres';
      },
      paint: _growth),
];

double _gap(double t) =>
    (1 - 0.75 * (t - 1).clamp(0, 1)) * (1 - (t - 2).clamp(0, 1));
int _count(double t) => t < 1
    ? 1
    : t < 2
        ? 3
        : t < 3
            ? 5
            : 6;

void _tangent(CapsulePen p, double t) {
  final h = _gap(t);
  for (int i = 0; i <= 12; i++) {
    p.line(30 + 23.0 * i, 10, 30 + 23.0 * i, 140, faint, 1);
  }
  for (int j = 0; j <= 5; j++) {
    p.line(30, 140 - 23.0 * j, 320, 140 - 23.0 * j, faint, 1);
  }
  p.line(168, 10, 168, 145, pale, 1);
  p.line(24, 140, 320, 140, pale, 1);
  double px(double x) => 168 + 69 * x;
  double py(double y) => 140 - 54 * y;
  p.canvas.save();
  p.canvas.clipRect(const Rect.fromLTRB(24, 4, 330, 148));
  final curve = Path()..moveTo(px(-2.1), py(2.205));
  for (int i = 1; i <= 128; i++) {
    final x = -2.1 + i * 4.3 / 128;
    curve.lineTo(px(x), py(x * x / 2));
  }
  p.trace(curve, mint, 2.5);
  double line(double x) => py(.5 + (x - 1) * (1 + h / 2));
  p.line(px(-.1), line(-.1), px(2.25), line(2.25), gold, 2.5);
  p.canvas.restore();
  if (h > .05) {
    p.dot(px(1 + h), py((1 + h) * (1 + h) / 2), 5, gold);
    if (h > .2) {
      p.text('B', px(1 + h) + 13, py((1 + h) * (1 + h) / 2) + 6, color: gold);
    }
  }
  p.dot(px(1), py(.5), 5, Colors.white);
  p.text('A', px(1) - 5, py(.5) - 16);
  p.text('0', px(0) - 9, 154);
  p.text('1', px(1), 154);
  p.text('2', px(2), 154);
}

void _proportion(CapsulePen p, double t) {
  final count = _count(t);
  for (int i = 0; i < count; i++) {
    final x = 175.0 - 27 * count + 54 * i;
    final dy = 10 * (1 - ((t % 1) * 4).clamp(0, 1));
    final y = 32.0 + ((i == count - 1 && t < 4) ? dy : 0.0);
    p.box(Rect.fromLTWH(x, y + 4, 44, 73), Colors.white, 6);
    p.box(Rect.fromLTWH(x, y, 44, 73), _notebook[i % 3], 6);
    for (int j = 0; j < 6; j++) {
      p.line(x - 2, y + 9 + 11 * j, x + 5, y + 9 + 11 * j, Colors.white, 1.5);
    }
    p.text('${i + 1}', x + 25, y + 30);
    p.text('250', x + 22, y + 92);
  }
}

String _balanceMeasure(double t) {
  final x = linearSolution(3, 150, 900);
  if (t < 1) return '3x + 150 = 900';
  if (t < 2) {
    if (ease(t, 1.1, 1.4) == 0) return '3x + 150 = 900';
    return ease(t, 1.5, 1.85) < 1 ? '3x < 900' : '3x = 900 − 150 = 750';
  }
  if (t < 3) {
    return ease(t, 2.1, 2.6) < 1
        ? '3x = 750'
        : 'x = 750 ÷ 3 = ${fr(x, 0)} F CFA';
  }
  return ease(t, 3.4, 3.8) < 1
      ? 'x = ${fr(x, 0)} F CFA'
      : '3 × ${fr(x, 0)} + 150 = ${fr(3 * x + 150, 0)} F CFA';
}

void _balance(CapsulePen p, double t) {
  final back = ease(t, 3.4, 3.8);
  final left = ease(t, 1.1, 1.4) * (1 - back);
  final right = ease(t, 1.5, 1.85) * (1 - back);
  final share = ease(t, 2.1, 2.6);
  final known = ease(t, 3.05, 3.3);
  final tilt = .1 * (left - right);
  const pivot = Offset(170, 32);
  p.shape(
      Path()
        ..moveTo(163, 184)
        ..lineTo(177, 184)
        ..lineTo(172, 32)
        ..lineTo(168, 32)
        ..close(),
      faint);
  p.box(const Rect.fromLTWH(130, 182, 80, 8), faint, 4);
  final arm = Offset(math.cos(tilt) * 86, math.sin(tilt) * 86);
  final a = pivot - arm, b = pivot + arm;
  p.line(a.dx, a.dy, b.dx, b.dy, pale, 5);
  p.dot(pivot.dx, pivot.dy, 7, gold);
  for (final end in [a, b]) {
    final plate = end.dy + 112;
    p.line(end.dx, end.dy, end.dx - 68, plate, pale, 1.2);
    p.line(end.dx, end.dy, end.dx + 68, plate, pale, 1.2);
    p.box(Rect.fromLTWH(end.dx - 74, plate, 148, 7), violet, 4);
  }
  // Plateau de gauche, trois sachets et la règle.
  final base = a.dy + 112;
  for (int i = 0; i < 3; i++) {
    final x = a.dx - 66 + i * 34 + share * i * 3;
    p.box(Rect.fromLTWH(x, base - 36, 30, 36), const Color(0xff6746f6), 7);
    p.line(x + 8, base - 36, x + 22, base - 36, Colors.white, 3);
    p.text(known > .5 ? '250' : 'x', x + 15, base - 17,
        size: known > .5 ? 12.5 : 17);
  }
  void ruler(double x, double plate, double lift, String text) {
    if (lift > .98) return;
    final y = plate - 36 - 26 * lift;
    p.box(Rect.fromLTWH(x, y, 24, 36), gold.withValues(alpha: 1 - lift), 3);
    if (lift < .5) {
      p.text(text, x + 12, y + 18, color: capsuleNight, size: 12);
    }
  }

  ruler(a.dx + 44, base, left, '150');
  // Plateau de droite, 900 découpé en 750 + 150 puis 3 × 250.
  final low = b.dy + 112;
  final split = ease(t, 1.02, 1.1);
  if (split < 1) {
    p.box(Rect.fromLTWH(b.dx - 66, low - 36, 130, 36), jadeDeep, 5);
    p.text('900', b.dx - 1, low - 18, size: 15);
  } else {
    for (int i = 0; i < 3; i++) {
      p.box(Rect.fromLTWH(b.dx - 66 + i * (33 + 4 * share), low - 36, 33.6, 36),
          jadeDeep, 5 * share);
      if (share > .6) {
        p.text('250', b.dx - 49 + i * (33 + 4 * share), low - 18, size: 12.5);
      }
    }
    if (share <= .6) p.text('750', b.dx - 16, low - 18, size: 15);
    ruler(b.dx + 44, low, right, '150');
  }
  if (left == right) p.text('=', 170, 100, color: gold, size: 24);
}

const jadeDeep = Color(0xff078877);

void _pythagoras(CapsulePen p, double t) {
  const k = 9.4, x0 = 34.0, y0 = 172.0;
  Offset at(double x, double y) => Offset(x0 + k * x, y0 - k * y);
  void triangle(List<(double, double)> points, Offset move, Color color) {
    final path = Path();
    for (final (i, q) in points.indexed) {
      final o = at(q.$1 + move.dx, q.$2 + move.dy);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    path.close();
    p.shape(path, color);
    p.trace(path, capsuleNight, 1.5);
  }

  final third = ease(t, 2.05, 2.4);
  final across = ease(t, 2.45, 2.7), down = ease(t, 2.72, 2.92);
  p.box(Rect.fromPoints(at(0, 0), at(17, 17)), gold, 0);

  const purple = Color(0xff6746f6), dark = Color(0xff4b32c4);
  triangle([(0, 0), (12, 0), (0, 5)], Offset.zero, purple);
  triangle([(17, 0), (17, 12), (12, 0)], Offset.zero, dark);
  triangle(
      [(17, 17), (5, 17), (17, 12)], Offset(-5 * third, -12 * third), purple);
  triangle([(0, 17), (0, 5), (5, 17)], Offset(12 * across, -5 * down), dark);
  p.frame(Rect.fromPoints(at(0, 0), at(17, 17)), Colors.white, 0);
  void name(String s, double x, double y,
      [double size = 15, Color color = capsuleNight]) {
    final o = at(x, y);
    p.text(s, o.dx, o.dy, color: color, size: size);
  }

  if (third == 0) name(t < 1 ? 'd × d' : 'd² = 169', 8.5, 8.5);
  if (down == 1) {
    name('12² = 144', 6, 11);
    name('5² = 25', 14.5, 14.5, 12.5);
    p.frame(Rect.fromPoints(at(0, 5), at(12, 17)), capsuleNight, 0, 2);
    p.frame(Rect.fromPoints(at(12, 12), at(17, 17)), capsuleNight, 0, 2);
  }
  p.text('12 m', at(6, 0).dx, 184);
  p.text('5 m', at(14.5, 0).dx, 184);
  p.text('5 m', 4, at(0, 2.5).dy, align: 1, size: 12.5);
  p.text('12 m', 2, at(0, 11).dy, align: 1, size: 12.5);
  // Bilan des aires à droite du carré.
  final rows = [
    ('Grand carré', '17² = 289', 0.0),
    ('Triangles', '4 × 30 = 120', .5),
    ('Reste', '169', 1.0)
  ];
  for (final (i, row) in rows.indexed) {
    if (t < row.$3) continue;
    final y = 26.0 + i * 46;
    p.text(row.$1, 214, y, align: 1, color: pale);
    p.text(row.$2, 214, y + 18,
        align: 1, size: 15, color: i == 2 ? gold : Colors.white);
  }
  if (t >= 3) {
    p.text('13² = 169', 214, 164, align: 1, size: 15, color: mint);
  }
}

void _thales(CapsulePen p, double t) {
  const a = Offset(125, 28), b = Offset(26, 132.6), c = Offset(314, 132.6);
  final m = Offset.lerp(a, b, 2 / 3)!, n = Offset.lerp(a, c, 2 / 3)!;
  final draw = ease(t, 1.05, 1.5);
  final slide = ease(t, 2.15, 2.7);
  if (draw == 1) {
    p.shape(
        Path()
          ..moveTo(a.dx, a.dy)
          ..lineTo(m.dx, m.dy)
          ..lineTo(n.dx, n.dy)
          ..close(),
        const Color(0x556746f6));
  }
  p.trace(
      Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(c.dx, c.dy)
        ..close(),
      Colors.white,
      2);
  // Un point parcourt AM depuis A.
  p.line(a.dx, a.dy, m.dx, m.dy, gold, 4);
  if (t > 0 && t < .8) {
    final q = Offset.lerp(a, m, ease(t, .1, .7))!;
    p.dot(q.dx, q.dy, 5, Colors.white);
  }
  if (draw > 0) {
    final e = Offset.lerp(m, n, draw)!;
    p.line(m.dx, m.dy, e.dx, e.dy, mint, 3.5);
  }
  if (draw == 1) {
    p.line(a.dx, a.dy, n.dx, n.dy, gold, 4);
    p.text('6 cm', 206, 53, align: 1, color: gold);
    p.dot(n.dx, n.dy, 4.5, mint);
    p.text('N', n.dx + 13, n.dy - 7, color: mint);
  }
  p.dot(m.dx, m.dy, 4.5, mint);
  p.text('M', m.dx - 14, m.dy - 7, color: mint);
  p.text('4 cm', 78, 54, align: -1, color: gold);
  p.text('A', a.dx, 13);
  p.text('B', 13, 134);
  p.text('C', 327, 134);
  if (t >= 2) {
    // Trois parts de 4 cm sur BC, et la copie de MN qui les recouvre.
    for (int i = 0; i <= 3; i++) {
      p.line(26 + 96.0 * i, 126, 26 + 96.0 * i, 140, Colors.white, 2);
    }
    final s = Offset.lerp(m, b, slide)!;
    p.line(s.dx, s.dy, s.dx + 192, s.dy, mint, 5);
    for (int i = 0; i < 3; i++) {
      p.text('4 cm', 74 + 96.0 * i, 151, color: i < 2 ? mint : pale);
    }
  }
  if (t >= 3) {
    p.text('8 cm', (m.dx + n.dx) / 2, m.dy - 11, color: mint);
  }
  p.text(t < 2 ? 'BC = 12 cm' : 'BC = 12 cm, soit 3 parts', 170,
      t < 2 ? 151 : 173);
  if (t < 2) p.text('AB = 6 cm     AC = 9 cm', 170, 173, color: pale);
}

int _rectangles(double t) => t < 2
    ? 3
    : t < 2.25
        ? 6
        : t < 2.5
            ? 12
            : t < 2.75
                ? 24
                : 48;

void _integral(CapsulePen p, double t) {
  double px(double x) => 60 + 66 * x;
  double py(double y) => 166 - 20 * y;
  for (int j = 1; j <= 7; j++) {
    p.line(px(0), py(j.toDouble()), px(3.4), py(j.toDouble()), faint, 1);
  }
  Path under(double end) => Path()
    ..moveTo(px(0), py(0))
    ..lineTo(px(0), py(1))
    ..lineTo(px(end), py(panelEdge(end)))
    ..lineTo(px(end), py(0))
    ..close();
  if (t < 1 || t >= 3) {
    p.shape(under(t < 1 ? 3 * ease(t, .05, .6) : 3),
        t < 1 ? const Color(0x556746f6) : const Color(0xcc078877));
  } else {
    p.shape(under(3), const Color(0x336746f6));
    final n = _rectangles(t), h = 3 / n;
    for (int i = 0; i < n; i++) {
      if (t < 2 && ease(t, 1.05 + i * .2, 1.25 + i * .2) == 0 && t > 1) {
        continue;
      }
      final r = Rect.fromLTRB(
          px(i * h), py(panelEdge(i * h)), px((i + 1) * h), py(0));
      p.box(r, jadeDeep, 0);
      if (n <= 24) p.frame(r, mint, 0, n <= 12 ? 1.5 : .7);
      if (n == 3) {
        p.text(fr(panelEdge(i * h), 0), r.center.dx, r.center.dy, size: 15);
      }
    }
  }
  p.arrow(px(0), py(0), px(3.75), py(0), pale, 1.4);
  p.arrow(px(0), py(0), px(0), 8, pale, 1.4);
  p.line(px(0), py(1), px(3.3), py(7.6), gold, 2.6);
  p.dashed(px(3), py(0), px(3), py(7), Colors.white);
  for (int i = 0; i <= 3; i++) {
    p.text('$i', px(i.toDouble()), 180);
  }
  p.text('1', 48, py(1));
  p.text('7', 48, py(7));
  p.dashed(px(0), py(7), px(3), py(7), pale, 1);
  p.text('x', px(3.75), 180, color: pale);
  p.text('y', 48, 9, color: pale);
  p.text('2x + 1', 308, 20, color: gold);
  if (t >= 3) p.text('12 m²', px(1.9), py(1.7), size: 18);
}

void _growth(CapsulePen p, double t) {
  const base = 168.0, k = .15;
  p.line(24, base, 326, base, pale, 1.4);
  final last = math.min(3, t.floor());
  for (int i = 0; i <= last; i++) {
    final x = 34.0 + i * 74;
    final value = geometricTerm(500, 1.2, i);
    final before = i == 0 ? value : geometricTerm(500, 1.2, i - 1);
    final grow = i == last && i > 0 && t < 4 ? ease(t, i + .1, i + .6) : 1.0;
    final shown = mix(before, value, grow);
    p.box(Rect.fromLTRB(x, base - before * k, x + 42, base),
        const Color(0xff6746f6), 0);
    if (i > 0) {
      p.box(Rect.fromLTRB(x, base - shown * k, x + 42, base - before * k), gold,
          0);
      if (grow > .8) {
        p.text('+${fr(value - before, 0)}', x + 21,
            base - before * k - (value - before) * k / 2,
            color: capsuleNight, size: 12.5);
      }
      p.text('× 1,2', x - 17, 181, color: mint, size: 12.5);
    }
    if (grow > .99) {
      p.text(fr(value, 0), x + 21, base - value * k - 10, size: 14.5);
    }
    p.text('u${'₀₁₂₃'[i]}', x + 21, 181);
  }
  if (t >= 3) {
    for (int i = 1; i <= 3; i++) {
      final x = 34.0 + i * 74, y = base - (500 + 100 * i) * k;
      p.dashed(x + 46, base, x + 46, y, Colors.white);
      p.dashed(x + 46, y, x + 60, y, Colors.white);
      p.dashed(x + 60, y, x + 60, base, Colors.white);
    }
    p.text('800', 311, base - 800 * k - 9, size: 12.5, color: pale);
  }
}
