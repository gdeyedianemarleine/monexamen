import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'capsules_math.dart';
import 'capsules_pen.dart';

const _physics = 'Physique-Chimie';
const _life = 'Sciences de la Vie et de la Terre';

final sciencesCapsules = <CapsuleSpec>[
  CapsuleSpec(
      id: 'tir',
      title: 'Le vol d’une balle',
      short: 'Tir',
      level: 'BAC',
      subject: _physics,
      height: 170,
      seconds: 24,
      cover: 1,
      lessons: const ['Projectile et énergie mécanique'],
      scene:
          'Trajectoire en arc d’une balle, du sol au sol. Le sommet est à 5 m de haut et à 6 m du départ, la chute à 12 m.',
      captions: const [
        'La balle part à 6 m/s horizontalement et 10 m/s vers le haut. On néglige les frottements et on prend g = 10 m/s².',
        'Au sommet, après 1 s, la vitesse verticale est nulle. La balle avance encore à 6 m/s. Sa hauteur vaut 10 × 1 − 5 × 1² = 5 m.',
        'La pesanteur accélère la descente. La hauteur y = 10t − 5t² redevient nulle à t = 2 s.',
        'La portée horizontale vaut 6 × 2 = 12 m. Les deux moitiés de la trajectoire sont symétriques.',
      ],
      measure: (t) {
        final s = _flight(t);
        return 't = ${fr(s)} s   •   x = ${fr(6 * s)} m   •   y = ${fr(5 * s * (2 - s))} m';
      },
      paint: _shot),
  CapsuleSpec(
      id: 'ohm',
      title: 'La loi d’Ohm dans un circuit',
      short: 'Loi d’Ohm',
      level: 'BEPC',
      subject: _physics,
      cover: .5,
      lessons: const ['Loi d’Ohm et puissance'],
      scene:
          'Circuit en boucle. Une source à gauche, une résistance en haut, un ampèremètre à droite en série. Des repères suivent le sens conventionnel du courant, de la borne plus vers la borne moins.',
      captions: const [
        'La source applique 12 V à une résistance de 40 Ω. L’ampèremètre, en série, mesure I = U/R = 12/40 = 0,30 A.',
        'La résistance chauffe. La puissance qu’elle reçoit vaut P = U × I = 12 × 0,30 = 3,6 W.',
        'On abaisse la tension à 6 V. Le courant est divisé par deux, 0,15 A. La puissance est divisée par quatre, 0,9 W.',
        'On revient à 12 V, puis on double la résistance. Avec 80 Ω, le courant vaut 12/80 = 0,15 A et la puissance 1,8 W.',
      ],
      measure: (t) {
        final s = ohmSetting(t);
        return 'I = ${fr(ohmCurrent(s.volts, s.ohms))} A   •   P = ${fr(ohmPower(s.volts, s.ohms))} W';
      },
      paint: _ohm),
  CapsuleSpec(
      id: 'lentille',
      title: 'Construire une image avec une lentille',
      short: 'Lentille',
      level: 'BEPC',
      subject: _physics,
      cover: 3.99,
      lessons: const ['Lentilles et foyer'],
      scene:
          'Lentille convergente verticale sur un axe horizontal. Le foyer objet F est à 20 cm à gauche, le foyer image F′ à 20 cm à droite. Des rayons viennent de la gauche.',
      captions: const [
        'L’objet est très éloigné. Ses rayons arrivent parallèles à l’axe et convergent au foyer image F′, à 20 cm. La vergence vaut C = 1/0,20 = +5 dioptries.',
        'On place maintenant un objet AB à 40 cm, soit deux fois la distance focale. Le rayon parti de B parallèlement à l’axe ressort en passant par F′.',
        'Le rayon qui traverse le centre optique O n’est pas dévié. Il coupe le premier rayon en B′, l’image de B.',
        'L’image A′B′ se forme à 40 cm derrière la lentille. Elle est renversée et de même taille que l’objet. Un écran la montre nette.',
      ],
      measure: (t) {
        if (t < 1) return 'f′ = 20 cm   •   C = +${fr(vergence(20), 0)} δ';
        if (t < 2) return 'OA = 40 cm = 2 × f′';
        final image = lensImage(20, 40);
        return t < 3
            ? 'Intersection à ${fr(image.distance, 0)} cm de O'
            : 'OA′ = ${fr(image.distance, 0)} cm   •   grandissement ${fr(image.magnification, 0)}';
      },
      paint: _lens),
  CapsuleSpec(
      id: 'dosage',
      title: 'Doser un acide fort',
      short: 'Dosage',
      level: 'BAC',
      subject: _physics,
      cover: 3.99,
      lessons: const ['Concentration et dosage acido-basique'],
      scene:
          'À gauche, une burette verse une base dans un bécher contenant 20 mL d’acide. À droite, la courbe du pH en fonction du volume de base, avec un saut à 12 mL.',
      captions: const [
        'Le bécher contient 20 mL d’un monoacide fort. La burette contient une base forte à 0,10 mol/L. Le pH de départ est bas.',
        'Après 5 mL, la base a consommé 0,5 mmol d’ions H₃O⁺. Il en reste 0,7 mmol. L’acide est en excès, la base est limitante.',
        'À 12 mL, on atteint l’équivalence. Les quantités sont stœchiométriques, nₐ = nᵦ = 0,10 × 12 = 1,2 mmol. Le pH saute et vaut 7 à 25 °C.',
        'Au-delà, la base est en excès. Avec CₐVₐ = CᵦVₑ, on trouve Cₐ = 0,10 × 12 / 20 = 0,060 mol/L.',
      ],
      measure: (t) {
        final v = _poured(t);
        return 'V = ${fr(v, 1)} mL   •   pH = ${fr(titrationPh(.06, 20, .1, v), 1)}';
      },
      paint: _titration),
  CapsuleSpec(
      id: 'ressort',
      title: 'Une oscillation complète',
      short: 'Ressort',
      level: 'BAC',
      subject: _physics,
      cover: 2.99,
      lessons: const ['Période d’un oscillateur à ressort'],
      scene:
          'En haut, un mobile accroché à un ressort horizontal. En bas, la courbe de sa position en fonction du temps, une cosinusoïde.',
      captions: const [
        'Un mobile de 0,25 kg est écarté de 2 cm de son équilibre. Le ressort, de raideur 100 N/m, le rappelle avec F = −kx = −2 N. Le mouvement est ralenti.',
        'On lâche. La force est nulle au passage par l’équilibre, mais la vitesse y est maximale. Le mobile atteint −2 cm après une demi-période.',
        'La force ramène le mobile à son point de départ. La période vaut T = 2π√(m/k) = 2π√(0,25/100) ≈ 0,314 s.',
        'Avec une masse quatre fois plus grande, soit 1 kg, la période double, car √4 = 2. T vaut environ 0,628 s.',
      ],
      measure: (t) {
        final s = _swing(t);
        return 't = ${fr(s.time, 3)} s   •   x = ${fr(100 * s.x, 1)} cm   •   F = ${fr(-100 * s.x, 1)} N';
      },
      paint: _spring),
  CapsuleSpec(
      id: 'respiration',
      title: 'Les échanges dans une alvéole',
      short: 'Respiration',
      level: 'BEPC',
      subject: _life,
      cover: 3.5,
      lessons: const ['Les échanges respiratoires'],
      scene:
          'Une alvéole remplie d’air, au-dessus d’un capillaire où le sang circule vers la droite. Les ronds O₂ descendent vers le sang, les carrés CO₂ montent vers l’air. Schéma hors échelle.',
      captions: const [
        'L’air passe par le nez, la trachée, les bronches et les bronchioles jusqu’aux alvéoles. La ventilation renouvelle cet air.',
        'Le dioxygène, ou O₂, diffuse de l’air de l’alvéole vers le sang du capillaire. Dans l’exemple du cours, 100 mL de sang passent de 15 à 20 mL de O₂.',
        'Le dioxyde de carbone, ou CO₂, diffuse dans l’autre sens, du sang vers l’air de l’alvéole. Il est rejeté à l’expiration.',
        'Chaque gaz va d’où sa pression partielle est la plus forte vers où elle est la plus faible. Le sang gagne 20 − 15 = 5 mL de O₂ pour 100 mL.',
      ],
      measure: (t) {
        if (t < 1) return 'Sang arrivant   •   15 mL de O₂ pour 100 mL';
        if (t < 2) {
          return 'O₂ dans 100 mL de sang = ${fr(mix(15, 20, _crossing(t)), 1)} mL';
        }
        return t < 3
            ? 'CO₂   •   du sang vers l’air'
            : 'Gain = 20 − 15 = 5 mL de O₂ pour 100 mL';
      },
      paint: _breathing),
  CapsuleSpec(
      id: 'synapse',
      title: 'De l’axone à la synapse',
      short: 'Synapse',
      level: 'BAC',
      subject: _life,
      cover: 2.5,
      lessons: const [
        'Suivre un message nerveux',
        'Révision · Transmission à la synapse'
      ],
      scene:
          'À gauche, l’axone et la terminaison de la cellule A, avec des vésicules. À droite, la membrane de la cellule B, avec quatre récepteurs. La fente synaptique les sépare. Schéma hors échelle.',
      captions: const [
        'Un potentiel d’action se propage le long de l’axone de la cellule A. Ce message est électrique.',
        'Son arrivée dans la terminaison provoque la fusion de vésicules avec la membrane. Elles libèrent un neurotransmetteur dans la fente.',
        'Le neurotransmetteur diffuse dans la fente et se fixe sur les récepteurs de la cellule B. Ce passage chimique crée un petit délai.',
        'La fixation modifie l’activité de B, en l’excitant ou en l’inhibant. Les vésicules sont en A et les récepteurs en B, le message va donc de A vers B.',
      ],
      measure: (t) {
        if (t < 1) {
          return 'Trajet sur l’axone = ${fr(100 * _impulse(t), 0)} %';
        }
        if (t < 2) {
          return 'Vésicules ouvertes = ${_opened(t)} sur 2';
        }
        return t < 3
            ? 'Récepteurs occupés = ${_bound(t)} sur 4'
            : 'Sens du message   •   de A vers B';
      },
      paint: _synapse),
  CapsuleSpec(
      id: 'meiose',
      title: 'La méiose sépare les allèles',
      short: 'Méiose',
      level: 'BAC',
      subject: _life,
      cover: 2.99,
      lessons: const ['Méiose et ségrégation'],
      scene:
          'Une cellule Aa contient deux chromosomes homologues doubles. Elle se divise en deux, puis en quatre gamètes. Un tableau croise ensuite les gamètes de deux parents Aa.',
      captions: const [
        'La cellule est hétérozygote Aa. Après la réplication, chaque chromosome homologue porte deux chromatides sœurs identiques.',
        'La première division sépare les homologues. Une cellule reçoit le chromosome portant A, l’autre celui portant a.',
        'La seconde division sépare les chromatides sœurs. On obtient deux gamètes A et deux gamètes a, soit une chance sur deux pour chaque allèle.',
        'Croisons Aa × Aa. Les quatre cases sont équiprobables. On attend 1/4 de AA, 1/2 de Aa et 1/4 de aa.',
      ],
      measure: (t) => t < 1
          ? '1 cellule   •   2 chromosomes doubles'
          : t < 2
              ? 'Homologues séparés à ${fr(100 * _firstSplit(t), 0)} %'
              : t < 3
                  ? 'Chromatides séparées à ${fr(100 * _secondSplit(t), 0)} %'
                  : '1/4 AA   •   1/2 Aa   •   1/4 aa',
      paint: _meiosis),
];

double _flight(double t) => t < 1
    ? t
    : t <= 2
        ? 1
        : math.min(2, t - 1);

void _shot(CapsulePen p, double t) {
  final time = _flight(t);
  for (int i = 0; i <= 12; i++) {
    p.line(34 + 23.0 * i, 14, 34 + 23.0 * i, 140, faint, 1);
  }
  for (int j = 0; j <= 5; j++) {
    p.line(34, 140 - 23.0 * j, 322, 140 - 23.0 * j, faint, 1);
  }
  p.line(34, 14, 34, 145, pale, 1);
  p.line(28, 140, 322, 140, pale, 1);
  Offset at(double s) => Offset(34 + 138 * s, 140 - 115 * s * (2 - s));
  final path = Path()..moveTo(34, 140);
  final done = Path()..moveTo(34, 140);
  for (int i = 1; i <= 96; i++) {
    final o = at(i / 48);
    path.lineTo(o.dx, o.dy);
    final e = at(time * i / 96);
    done.lineTo(e.dx, e.dy);
  }
  p.trace(path, const Color(0xff777caa), 2.5);
  p.trace(done, mint, 2.5);
  final ball = at(time);
  p.dashed(ball.dx, ball.dy, ball.dx, 140, gold);
  p.dot(ball.dx, ball.dy, 9, gold.withAlpha(60));
  p.dot(ball.dx, ball.dy, 5, gold);
  p.text('5 m', 31, 25, align: -1, size: 13);
  p.text('0', 34, 156);
  p.text('6 m', 172, 156);
  p.text('12 m', 310, 156);
}

/// Tension et résistance affichées au temps [t] de la capsule sur la loi d’Ohm.
({double volts, double ohms}) ohmSetting(double t) => (
      volts: t < 3
          ? mix(12, 6, ease(t, 2.1, 2.6))
          : mix(6, 12, ease(t, 3.05, 3.35)),
      ohms: mix(40, 80, ease(t, 3.45, 3.8))
    );

/// La vitesse des repères est proportionnelle au courant, sans saut.
double _charge(double t) {
  double sum = 0;
  final steps = math.max(1, (t * 40).ceil());
  for (int i = 0; i < steps; i++) {
    final s = ohmSetting(t * (i + .5) / steps);
    sum += ohmCurrent(s.volts, s.ohms) * t / steps;
  }
  return sum;
}

void _ohm(CapsulePen p, double t) {
  final s = ohmSetting(t);
  final current = ohmCurrent(s.volts, s.ohms);
  final power = ohmPower(s.volts, s.ohms);
  const l = 70.0, r = 280.0, top = 58.0, low = 168.0;
  p.frame(const Rect.fromLTRB(l, top, r, low), pale, 2, 2.5);
  // Source, borne longue positive.
  p.box(const Rect.fromLTRB(60, 106, 80, 118), capsuleNight, 0);
  p.line(54, 105, 86, 105, gold, 3.5);
  p.line(62, 119, 78, 119, gold, 5);
  p.text('+', 47, 95, color: gold, size: 16);
  p.text('−', 47, 128, color: gold, size: 16);
  p.text('${fr(s.volts, s.volts % 1 == 0 ? 0 : 1)} V', 48, 112,
      align: -1, size: 14.5);
  // Repères de courant.
  const width = r - l, height = low - top, loop = 2 * (width + height);
  final shift = (_charge(t) * 420) % (loop / 16);
  for (int i = 0; i < 16; i++) {
    var d = (i * loop / 16 + shift) % loop;
    double x, y;
    if (d < width) {
      (x, y) = (l + d, top);
    } else if ((d -= width) < height) {
      (x, y) = (r, top + d);
    } else if ((d -= height) < width) {
      (x, y) = (r - d, low);
    } else {
      (x, y) = (l, low - (d - width));
    }
    if (x == l && y > 98 && y < 126) continue;
    p.dot(x, y, 4, mint);
  }
  // Résistance, halo selon la puissance reçue.
  final glow = t < 1 ? 0.0 : power / 3.6;
  for (int i = 3; i > 0; i--) {
    p.box(const Rect.fromLTRB(135, 43, 215, 73).inflate(5.0 * i),
        gold.withValues(alpha: .13 * glow), 8 + 4.0 * i);
  }
  p.box(const Rect.fromLTRB(135, 43, 215, 73), gold, 3);
  p.text('${fr(s.ohms, 0)} Ω', 175, 58, color: capsuleNight, size: 15);
  // Ampèremètre.
  p.dot(r, 113, 27, capsuleNight);
  p.ring(r, 113, 27, violet, 2.5);
  p.text('A', r, 102, color: violet);
  p.text(fr(current), r, 119, size: 14.5);
  p.arrow(86, 38, 118, 38, mint);
  p.text('I', 102, 25, color: mint, size: 15);
  if (t >= 1) {
    p.text('P = ${fr(power, 1)} W', 175, 95, color: gold, size: 15);
  }
  p.text('U = R × I', 175, 134, color: pale);
}

void _lens(CapsulePen p, double t) {
  const o = 170.0, axis = 98.0, k = 3.5, focal = 20 * k, tall = 40.0;
  final image = lensImage(20, 40);
  final ix = o + image.distance * k, iy = axis - tall * image.magnification;
  p.line(10, axis, 330, axis, pale, 1);
  p.shape(
      Path()
        ..moveTo(o, 24)
        ..quadraticBezierTo(o + 18, axis, o, 172)
        ..quadraticBezierTo(o - 18, axis, o, 24)
        ..close(),
      const Color(0x5573f4d6));
  p.line(o, 24, o, 172, mint, 2);
  for (final side in [-1.0, 1.0]) {
    p.line(o, 24, o + 7 * side, 32, mint, 2);
    p.line(o, 172, o + 7 * side, 164, mint, 2);
  }

  /// Trace une ligne brisée jusqu’à la fraction [u] de sa largeur.
  void ray(List<Offset> points, double u, Color color, [double width = 2.2]) {
    final end = mix(points.first.dx, points.last.dx, u);
    for (int i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i];
      if (end <= a.dx) return;
      final v = math.min(1.0, (end - a.dx) / (b.dx - a.dx));
      final e = Offset.lerp(a, b, v)!;
      p.line(a.dx, a.dy, e.dx, e.dy, color, width);
      if (v == 1 && b.dx - a.dx > 40 || i == points.length - 1 && v > .5) {
        final m = Offset.lerp(a, b, i > 1 ? .27 : .5)!;
        final n = Offset.lerp(a, b, i > 1 ? .3 : .53)!;
        p.arrow(m.dx, m.dy, n.dx, n.dy, color, width);
      }
    }
  }

  if (t < 1) {
    final u = .35 + .65 * ease(t, .05, .6);
    for (final h in [-44.0, -22.0, 0.0, 22.0, 44.0]) {
      ray([
        Offset(14, axis + h),
        Offset(o, axis + h),
        Offset(o + focal * 1.6, axis - h * .6)
      ], u, gold);
    }
  } else {
    const ox = o - 40 * k;
    p.arrow(ox, axis, ox, axis - tall, Colors.white, 3);
    p.text('A', ox, axis + 13);
    p.text('B', ox - 14, axis - tall);
    // Au-delà de B′, les rayons continuent sur une courte distance.
    final u1 = t < 2 ? ease(t, 1.15, 1.7) : 1.0;
    ray([
      const Offset(ox, axis - tall),
      const Offset(o, axis - tall),
      Offset(ix + 12, axis - tall + (ix + 12 - o) * tall / focal)
    ], u1, gold);
    final u2 = ease(t, 2.1, 2.6);
    if (t > 2.1) {
      ray([
        const Offset(ox, axis - tall),
        const Offset(o, axis),
        Offset(ix + 12, axis + 12 * tall / (40 * k) + tall)
      ], u2, violet);
    }
    if (u2 == 1) p.dot(ix, iy, 4, Colors.white);
    if (t > 2.6) {
      p.text('B′', ix - 16, iy + 9);
    }
    if (t >= 3) {
      final screen = mix(ix - 34, ix, ease(t, 3.1, 3.5));
      p.line(screen, 30, screen, 172, pale.withValues(alpha: .5), 5);
      p.arrow(ix, axis, ix, iy, Colors.white, 3);
      p.text('A′', ix - 12, axis - 12);
      p.text('Écran', screen - 4, 20, color: pale);
      p.dashed(ox, 184, o, 184, pale);
      p.dashed(o, 184, ix, 184, pale);
      p.text('40 cm', (ox + o) / 2, 193, size: 12.5);
      p.text('40 cm', (o + ix) / 2, 193, size: 12.5);
    }
  }
  for (final side in [-1.0, 1.0]) {
    p.dot(o + side * focal, axis, 4, rose);
  }
  p.text('F', o - focal, axis + 12, color: rose);
  p.text('F′', o + focal, axis + (t < 1 ? 26 : 15) * (t < 1 ? 1 : -1),
      color: rose);
  if (t < 1) {
    p.dashed(o, 184, o + focal, 184, pale);
    p.text('20 cm', o + focal / 2, 193, size: 12.5);
  }
  p.text('O', o - 11, axis + 13, color: mint);
}

double _poured(double t) => t < 1
    ? 0
    : t < 2
        ? 5 * ease(t, 1.1, 1.8)
        : t < 3
            ? mix(5, 12, ease(t, 2.1, 2.8))
            : mix(12, 18, ease(t, 3.05, 3.4));

void _titration(CapsulePen p, double t) {
  final v = _poured(t);
  double ph(double volume) => titrationPh(.06, 20, .1, volume);
  // Burette graduée, le niveau baisse avec le volume versé.
  const bx = 66.0;
  p.box(const Rect.fromLTRB(bx - 9, 8, bx + 9, 92), const Color(0xff27305a), 2);
  p.box(Rect.fromLTRB(bx - 9, 12 + 3.6 * v, bx + 9, 92),
      violet.withValues(alpha: .8), 0);
  p.frame(const Rect.fromLTRB(bx - 9, 8, bx + 9, 92), pale, 2, 1.5);
  for (int i = 0; i <= 4; i++) {
    p.line(bx + 3, 12 + 18.0 * i, bx + 9, 12 + 18.0 * i, Colors.white, 1.2);
  }
  p.line(bx, 92, bx, 106, pale, 4);
  p.line(bx - 9, 98, bx + 9, 98, gold, 4);
  final flowing =
      (t > 1.1 && t < 1.8) || (t > 2.1 && t < 2.8) || (t > 3.05 && t < 3.4);
  if (flowing) {
    p.dot(bx, 110 + 24 * ((t * 12) % 1), 2.6, violet);
  }
  // Bécher, 20 mL au départ puis volume total croissant.
  final level = 176 - (20 + v) * .95;
  final value = ph(v);
  final water = value < 6
      ? const Color(0xffe6b93f)
      : value < 7.6
          ? const Color(0xff6fbf6a)
          : const Color(0xff6fa8ff);
  p.box(Rect.fromLTRB(31, level, 101, 176), water, 3);
  p.trace(
      Path()
        ..moveTo(30, 124)
        ..lineTo(30, 177)
        ..lineTo(102, 177)
        ..lineTo(102, 124),
      Colors.white,
      2.4);
  p.text('pH ${fr(value, 1)}', bx, 167, color: capsuleNight, size: 14);
  p.text('Base', 52, 24, align: -1, color: violet);
  p.text(
      v < 11.95
          ? 'Acide en excès'
          : v < 12.05
              ? 'Équivalence'
              : 'Base en excès',
      bx,
      189,
      color: pale,
      size: 12.5);
  // Courbe du pH.
  double px(double volume) => 156 + 9.2 * volume;
  double py(double value) => 168 - 10.2 * value;
  for (final n in [2, 7, 12]) {
    p.line(px(0), py(n.toDouble()), px(18), py(n.toDouble()), faint, 1);
    p.text('$n', 150, py(n.toDouble()), align: -1, color: pale, size: 12.5);
  }
  p.arrow(px(0), py(0), 334, py(0), pale, 1.4);
  p.arrow(px(0), py(0), px(0), 12, pale, 1.4);
  p.text('pH', 138, 14, color: pale);
  p.text('V (mL)', 312, 190, color: pale, size: 12.5);
  for (final n in [0, 5, 12]) {
    p.text('$n', px(n.toDouble()), 180, color: pale, size: 12.5);
  }
  Path curve(double end) {
    final path = Path()..moveTo(px(0), py(ph(0)));
    for (int i = 1; i <= 360; i++) {
      final x = i / 20;
      if (x > end) break;
      path.lineTo(px(x), py(ph(x)));
    }
    return path..lineTo(px(end), py(ph(end)));
  }

  p.trace(curve(18), const Color(0xff4a5280), 1.6);
  p.trace(curve(v), mint, 3);
  if (v >= 11.95) {
    p.dashed(px(12), py(0), px(12), py(7), gold);
    p.text('E', px(12) - 13, py(7) - 9, color: gold, size: 15);
  }
  p.dot(px(v), py(value), 5, gold);
}

/// Position du mobile pendant l’étape, au ralenti.
({double time, double x, double mass}) _swing(double t) {
  final heavy = t >= 3;
  final mass = heavy ? 1.0 : .25;
  final period = springPeriod(mass, 100);
  final time = t < 1
      ? 0.0
      : t < 2
          ? period / 2 * ((t - 1.1) / .8).clamp(0, 1)
          : t < 3
              ? period / 2 * (1 + ((t - 2.1) / .7).clamp(0, 1))
              : period * ((t - 3.1) / .8).clamp(0, 1);
  return (time: time, x: springPosition(.02, mass, 100, time), mass: mass);
}

void _spring(CapsulePen p, double t) {
  final s = _swing(t);
  const rest = 200.0, floor = 66.0;
  final heavy = s.mass == 1;
  final side = heavy ? 40.0 : 28.0;
  final x = rest + 2600 * s.x;
  p.line(20, 20, 20, floor, pale, 4);
  p.line(20, floor, 320, floor, pale, 2);
  final path = Path()..moveTo(20, 46);
  final start = 32.0, end = x - side / 2 - 8;
  path.lineTo(start, 46);
  for (int i = 0; i < 16; i++) {
    path.lineTo(start + (end - start) * (i + .5) / 16, i.isEven ? 37 : 55);
  }
  path
    ..lineTo(end, 46)
    ..lineTo(x - side / 2, 46);
  p.trace(path, mint, 2);
  p.box(Rect.fromLTRB(x - side / 2, floor - side, x + side / 2, floor),
      const Color(0xff6746f6), 4);
  p.dashed(rest, 14, rest, floor + 8, Colors.white, 1.2);
  p.text('x = 0', rest, floor + 15, size: 12.5, color: pale);
  final force = -100 * s.x;
  if (force.abs() > .15) {
    p.arrow(x, floor - side / 2, x + force * 24, floor - side / 2, gold, 3);
  }
  p.text(heavy ? 'm = 1 kg' : 'm = 0,25 kg', 336, 46, align: -1, size: 12.5);
  if (force.abs() > .5) {
    p.text('F', x, floor - side - 9, color: gold, size: 15);
  }
  // Courbe de la position.
  double px(double time) => 44 + 420 * time;
  double py(double value) => 134 - 1400 * value;
  p.arrow(px(0), 134, 332, 134, pale, 1.4);
  p.arrow(px(0), 176, px(0), 94, pale, 1.4);
  p.text('+2', 38, py(.02), align: -1, size: 12.5, color: pale);
  p.text('−2', 38, py(-.02), align: -1, size: 12.5, color: pale);
  p.text('x (cm)', 76, 94, size: 12.5, color: pale);
  p.text('t (s)', 322, 122, size: 12.5, color: pale);
  Path wave(double mass, double until) {
    final path = Path()..moveTo(px(0), py(.02));
    for (int i = 1; i <= 120; i++) {
      final time = until * i / 120;
      path.lineTo(px(time), py(springPosition(.02, mass, 100, time)));
    }
    return path;
  }

  if (heavy) p.trace(wave(.25, .628), const Color(0xff6f78ad), 1.8);
  if (!heavy) p.trace(wave(.25, .628), const Color(0xff3f4877), 1.6);
  if (s.time > 0) p.trace(wave(s.mass, s.time), mint, 3);
  p.dot(px(s.time), py(s.x), 5, gold);
  final short = springPeriod(.25, 100), long = springPeriod(1, 100);
  if (t >= 2) {
    p.dashed(px(short), 134, px(short), 178, Colors.white);
    p.text('T = 0,314 s', px(short), 187, size: 12.5);
  }
  if (t >= 3) {
    p.dashed(px(long), 134, px(long), 178, gold);
    p.text('T = 0,628 s', px(long) - 8, 187, size: 12.5, color: gold);
  }
}

/// Avancée d’un globule sous l’alvéole pendant la deuxième étape.
double _crossing(double t) => ((t - 1.1) / .8).clamp(0.0, 1.0);

void _breathing(CapsulePen p, double t) {
  final breath = math.sin(t * 2 * math.pi);
  final r = 50 + 3 * breath;
  const cx = 170.0, wall = 116.0;
  // Bronchiole et alvéole, dont le bas touche le capillaire.
  const air = Color(0xff2f4f86);
  p.box(Rect.fromLTRB(cx - 12, -10, cx + 12, 30), air, 0);
  p.box(Rect.fromLTRB(cx - 86, 74 - r, cx + 86, wall - 3), air, 42);
  // Capillaire et sa paroi.
  p.box(const Rect.fromLTRB(-10, wall, 350, wall + 40), const Color(0xff4a2342),
      0);
  p.line(0, wall, 340, wall, rose, 2.5);
  p.line(0, wall + 40, 340, wall + 40, rose, 2.5);
  // Globules, le O₂ fixé est donné par un nombre de points et par la teinte.
  for (int i = -1; i < 7; i++) {
    final x = i * 56.0 + (t * 110) % 56;
    final rich = ((x - 90) / 160).clamp(0.0, 1.0);
    final color =
        Color.lerp(const Color(0xff9a4d7c), const Color(0xfff0465a), rich)!;
    p.oval(Rect.fromCenter(center: Offset(x, wall + 20), width: 30, height: 17),
        color);
    final loaded = 1 + (rich * 2).round();
    for (int j = 0; j < loaded; j++) {
      p.dot(x - 7 + 7.0 * j, wall + 20, 2.4, Colors.white);
    }
  }
  if (t < 1) {
    final down = math.cos(t * 2 * math.pi) >= 0;
    p.arrow(cx, down ? 3 : 22, cx, down ? 22 : 3, Colors.white);
    p.text('Air', cx + 30, 11);
    for (int i = 0; i < 10; i++) {
      final a = i * 2.4 + t * 2;
      final spread = math.sqrt((i + .6) / 10);
      p.dot(cx + 66 * spread * math.cos(a), 72 + 28 * spread * math.sin(a), 3,
          Colors.white);
    }
  }
  final oxygen = (t >= 1 && t < 2) || t >= 3;
  final carbon = t >= 2;
  for (int i = 0; i < 4; i++) {
    final u = (t * 1.6 + i / 4) % 1;
    if (oxygen) {
      p.dot(cx - 64 + i * 15, mix(78, wall + 9, u), 4, Colors.white);
    }
    if (carbon) {
      p.box(
          Rect.fromCenter(
              center: Offset(cx + 24 + i * 13, mix(wall + 9, 78, u)),
              width: 8,
              height: 8),
          gold,
          0);
    }
  }
  if (oxygen) {
    p.arrow(cx - 10, 80, cx - 10, wall + 12, Colors.white, 2.5);
    p.text('O₂', cx - 46, 62, size: 15);
  }
  if (carbon) {
    p.arrow(cx + 10, wall + 12, cx + 10, 80, gold, 2.5);
    p.text('CO₂', cx + 48, 62, color: gold, size: 15);
  }
  p.text('Alvéole', 40, 34, color: pale);
  p.line(68, 38, 98, 56, pale, 1);
  p.text('Capillaire', 40, 100, color: rose);
  p.text('15 mL de O₂', 44, 170, size: 12.5);
  p.text('20 mL de O₂', 296, 170, size: 12.5);
  p.arrow(100, 170, 240, 170, rose, 2);
  p.text('Sens du sang', 170, 185, color: rose, size: 12.5);
}

double _impulse(double t) => ((t - .05) / .85).clamp(0.0, 1.0);
int _opened(double t) => t > 1.6
    ? 2
    : t > 1.3
        ? 1
        : 0;
int _bound(double t) =>
    [2.35, 2.5, 2.65, 2.8].where((limit) => t >= limit).length;

void _synapse(CapsulePen p, double t) {
  const skin = Color(0xff3a46a0), edge = Color(0xff8fa0ff);
  // Axone puis renflement de la terminaison.
  final cell = Path()
    ..moveTo(-10, 82)
    ..lineTo(96, 82)
    ..quadraticBezierTo(112, 42, 150, 38)
    ..quadraticBezierTo(172, 38, 172, 60)
    ..lineTo(172, 142)
    ..quadraticBezierTo(172, 164, 150, 162)
    ..quadraticBezierTo(112, 158, 96, 118)
    ..lineTo(-10, 118)
    ..close();
  p.shape(cell, skin);
  p.trace(cell, edge, 2.5);
  // Cellule B.
  final active = ease(t, 3.05, 3.4);
  final target = Path()
    ..moveTo(350, 34)
    ..lineTo(240, 34)
    ..quadraticBezierTo(222, 34, 222, 52)
    ..lineTo(222, 148)
    ..quadraticBezierTo(222, 166, 240, 166)
    ..lineTo(350, 166)
    ..close();
  p.shape(
      target,
      Color.lerp(
          const Color(0xff1f5a58), const Color(0xff078877), active * .8)!);
  p.trace(target, mint, 2.5);
  if (t < 1) {
    final x = -6 + 126 * _impulse(t);
    final wave = Rect.fromLTRB(math.max(0, x - 26), 79, math.max(4, x), 121);
    p.canvas.save();
    p.canvas.clipPath(cell);
    p.box(wave, gold, 0);
    p.canvas.restore();
    p.arrow(24, 68, 66, 68, gold);
  }
  // Vésicules, deux d’entre elles s’ouvrent sur la fente.
  const seats = [
    Offset(156, 72),
    Offset(156, 128),
    Offset(126, 82),
    Offset(124, 116),
    Offset(140, 100)
  ];
  for (final (i, seat) in seats.indexed) {
    final fuse = i < 2 ? ease(t, i == 0 ? 1.1 : 1.4, i == 0 ? 1.3 : 1.6) : 0.0;
    final c = seat + Offset(12 * fuse, 0);
    if (fuse == 1) {
      p.line(172, c.dy - 8, 172, c.dy + 8, skin, 2.6);
      continue;
    }
    p.dot(c.dx, c.dy, 11, const Color(0xff1c2350));
    p.ring(c.dx, c.dy, 11, Colors.white, 1.4);
    for (final d in const [Offset(-4, -3), Offset(4, -3), Offset(0, 5)]) {
      p.dot(c.dx + d.dx, c.dy + d.dy, 2.6, gold);
    }
  }
  // Récepteurs en creux, un messager par récepteur, puis deux libres.
  const doors = [58.0, 86.0, 114.0, 142.0];
  for (final (i, y) in doors.indexed) {
    p.trace(
        Path()
          ..moveTo(212, y - 7)
          ..lineTo(219, y - 7)
          ..lineTo(219, y + 7)
          ..lineTo(212, y + 7),
        mint,
        3);
    if (t < 1.3) continue;
    final from = i < 2 ? seats[0] : seats[1];
    final born = i < 2 ? 1.3 : 1.6;
    if (t < born) continue;
    final out = ease(t, born, born + .35);
    final reach = ease(t, 2.05, 2.35 + .15 * i);
    final gap =
        Offset(mix(176, 188 + (i % 2) * 6, out), from.dy + (i.isEven ? -6 : 6));
    final spot = Offset.lerp(gap, Offset(214, y), reach)!;
    p.dot(spot.dx, spot.dy, 3.6, gold);
  }
  if (t >= 3) {
    p.arrow(244, 100, mix(262, 316, active), 100, gold, 3);
    p.text('Réponse', 284, 82, size: 13);
  }
  p.text('A', 14, 100, size: 17);
  p.text('B', 328, 52, size: 17);
  p.text('Axone', 46, 134, color: edge);
  p.text('Vésicules', 118, 22, color: Colors.white);
  p.line(120, 30, 126, 68, Colors.white, 1);
  p.text('Récepteurs', 276, 22, color: mint);
  p.line(238, 28, 218, 50, mint, 1);
  p.text('Fente synaptique', 196, 184, color: gold);
  p.line(196, 174, 196, 158, gold, 1.4);
}

double _firstSplit(double t) => t < 1 ? 0 : ease(t, 1.1, 1.7);
double _secondSplit(double t) => t < 2 ? 0 : ease(t, 2.1, 2.7);

void _meiosis(CapsulePen p, double t) {
  const big = Color(0xffa795ff), small = Color(0xffffb45e);
  void cell(double x, double y, double rx, double ry) {
    final r =
        Rect.fromCenter(center: Offset(x, y), width: 2 * rx, height: 2 * ry);
    p.oval(r, const Color(0xff262e5e));
    p.ovalLine(r, pale, 2);
  }

  /// Une chromatide avec son allèle.
  void strand(double x, double y, bool a) {
    final color = a ? big : small;
    p.line(x, y - 24, x, y + 24, color, 8);
  }

  void mark(double x, double y, bool a, [double size = 14]) =>
      p.text(a ? 'A' : 'a', x, y, size: size);
  if (t < 3) {
    final one = _firstSplit(t), two = _secondSplit(t);
    // Centres des deux lots d’homologues, puis des quatre chromatides.
    for (final a in [true, false]) {
      final sign = a ? -1.0 : 1.0;
      final center = 170 + sign * mix(36, 84, one);
      if (one > .5 && two < .5) {
        cell(center, 96, mix(50, 62, one), 64);
      }
    }
    if (one <= .5) cell(170, 96, mix(84, 104, one * 2), mix(74, 66, one * 2));
    if (two >= .5) {
      for (int i = 0; i < 4; i++) {
        cell(44 + 84.0 * i, 96, 36, 48);
      }
    }
    for (final a in [true, false]) {
      final sign = a ? -1.0 : 1.0;
      final center = 170 + sign * mix(36, 84, one);
      for (final s in [-1.0, 1.0]) {
        final x = center + s * mix(7, 42, two);
        strand(x, 96, a);
        mark(x + s * 13, 84, a);
      }
      if (two < .1) p.dot(center, 96, 5, Colors.white);
    }
    if (t < 1) {
      p.text('Homologues', 170, 184, color: pale);
      p.line(135, 126, 158, 174, pale, 1);
      p.line(205, 126, 182, 174, pale, 1);
      p.text('Chromatides sœurs', 70, 14, color: pale, size: 13);
      p.line(100, 22, 126, 68, pale, 1);
    } else {
      p.text(
          one < 1
              ? 'Première division'
              : two < 1
                  ? (t < 2 ? 'Deux cellules' : 'Seconde division')
                  : 'Quatre gamètes',
          170,
          184,
          color: pale);
    }
    return;
  }
  // Tableau de croisement.
  const left = 128.0, top = 48.0, w = 58.0, h = 54.0;
  p.text('Gamètes du parent 1', left + w, 12, color: pale);
  p.text('Parent 2', 60, top + h, color: pale);
  for (int i = 0; i < 2; i++) {
    final a = i == 0;
    p.text(a ? 'A' : 'a', left + w * (i + .5), 34,
        color: a ? big : small, size: 18);
    p.text(a ? 'A' : 'a', left - 16, top + h * (i + .5),
        color: a ? big : small, size: 18);
  }
  for (int i = 0; i < 4; i++) {
    final column = i % 2, row = i ~/ 2;
    final r = Rect.fromLTWH(left + w * column, top + h * row, w, h).deflate(2);
    final sum = column + row;
    p.box(
        r,
        [
          const Color(0xff4b32c4),
          const Color(0xff2c6b6a),
          const Color(0xff9a5a17)
        ][sum],
        6);
    p.text('${column == 0 ? 'A' : 'a'}${row == 0 ? 'A' : 'a'}', r.center.dx,
        r.center.dy,
        size: 18);
  }
  for (final (i, label) in ['AA 1/4', 'Aa 1/2', 'aa 1/4'].indexed) {
    p.text(label, 258, 62 + 30.0 * i, align: 1, size: 15);
  }
}
