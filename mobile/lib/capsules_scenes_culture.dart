import 'package:flutter/material.dart';
import 'capsules_math.dart';
import 'capsules_pen.dart';

final cultureCapsules = <CapsuleSpec>[
  CapsuleSpec(
      id: 'frise',
      title: 'Vers l’indépendance ivoirienne',
      short: 'Frise',
      level: 'BEPC',
      subject: 'Histoire-Géographie',
      cover: 2.99,
      lessons: const [
        'Une chronologie de l’indépendance',
        'La marche vers l’indépendance'
      ],
      scene:
          'Frise de 1945 à 1961, une graduation par année. Trois repères sont placés sur 1946, 1958 et 1960.',
      captions: const [
        'En 1946, la loi Houphouët-Boigny abolit le travail forcé dans les territoires français d’outre-mer. La Côte d’Ivoire reste sous administration française.',
        'En décembre 1958, douze graduations plus loin, la Côte d’Ivoire devient une république autonome au sein de la Communauté française.',
        'Le 7 août 1960, la Côte d’Ivoire devient indépendante. Elle est désormais un État souverain.',
        'Les intervalles sont inégaux, douze ans puis deux ans. L’autonomie de 1958 précède l’indépendance de 1960, elle ne la remplace pas.',
      ],
      measure: (t) {
        final year = _year(t);
        return t < 3
            ? 'Année $year${year > 1946 ? '   •   ${year - 1946} ans après 1946' : ''}'
            : '1958 − 1946 = ${1958 - 1946} ans   •   1960 − 1958 = ${1960 - 1958} ans';
      },
      paint: _timeline),
  CapsuleSpec(
      id: 'mesure',
      title: 'Remplir une mesure à 4/4',
      short: 'Mesure 4/4',
      level: 'BEPC',
      subject: 'Éducation musicale',
      cover: 3.99,
      lessons: const ['Durées et mesure à 4/4'],
      scene:
          'Une mesure divisée en quatre temps. Sous les notes, une barre montre la durée de chacune. Une blanche, une noire, puis deux croches se placent de gauche à droite.',
      captions: const [
        'À 4/4, la mesure vaut quatre noires, donc quatre temps. Compte régulièrement 1, 2, 3, 4.',
        'La blanche commence au temps 1 et dure deux temps. Il en reste deux à remplir.',
        'La noire occupe le temps 3. Chaque croche dure un demi-temps, les deux croches remplissent le temps 4.',
        'On vérifie, 2 + 1 + 1/2 + 1/2 = 4. La mesure est complète. Frappe la pulsation en suivant le repère.',
      ],
      measure: (t) => t >= 3
          ? '2 + 1 + 1/2 + 1/2 = 4 temps'
          : t < 1
              ? '4 noires = 4 temps'
              : '${fr(_filled(t), _filled(t) % 1 == 0 ? 0 : 1)} temps sur 4',
      paint: _bar),
  CapsuleSpec(
      id: 'perspective',
      title: 'Un couloir en perspective',
      short: 'Perspective',
      level: 'BAC',
      subject: 'Arts plastiques',
      cover: 3.99,
      lessons: const ['Perspective à un point de fuite'],
      scene:
          'Un couloir vu de face. Quatre lignes partent des coins du format et convergent vers un point de fuite placé sur la ligne d’horizon.',
      captions: const [
        'Trace la ligne d’horizon à hauteur du regard de l’observateur. Marque dessus le point de fuite central, noté PF.',
        'Relie les quatre coins du format au point de fuite. Ces fuyantes représentent des lignes parallèles du couloir réel.',
        'Un rectangle frontal inscrit entre les fuyantes forme le mur du fond. Ses verticales restent verticales.',
        'Ajoute une porte et des lignes au sol. Des repères régulièrement espacés dans le couloir se resserrent sur le dessin en s’éloignant.',
      ],
      measure: (t) => t < 1
          ? '1 point de fuite sur l’horizon'
          : t < 2
              ? 'Fuyantes tracées = ${_drawnLines(t)} sur 4'
              : t < 3
                  ? 'Mur du fond = ${fr(100 * _backWall, 0)} % du format'
                  : 'Taille à 2 m = ${fr(100 * perspectiveScale(3, 2), 0)} %   •   à 4 m = ${fr(100 * perspectiveScale(3, 4), 0)} %',
      paint: _corridor),
];

int _year(double t) => t < 1
    ? 1946
    : t < 2
        ? mix(1946, 1958, ease(t, 1.05, 1.7)).round()
        : t < 3
            ? mix(1958, 1960, ease(t, 2.1, 2.4)).round()
            : 1960;

void _timeline(CapsulePen p, double t) {
  const axis = 100.0;
  double px(num year) => 24 + 18.5 * (year - 1945);
  p.arrow(14, axis, 332, axis, pale, 3);
  for (int y = 1945; y <= 1960; y++) {
    final strong = y == 1946 || y == 1958 || y == 1960;
    p.line(px(y), axis - (strong ? 9 : 5), px(y), axis + (strong ? 9 : 5),
        strong ? Colors.white : pale, strong ? 2.5 : 1.4);
  }
  void event(int year, double x, double top, String date, String name,
      String detail, Color color, double u) {
    if (u == 0) return;
    final up = top < axis;
    p.line(px(year), axis, px(year), up ? top + 50 : top, color, 2);
    p.dot(px(year), axis, 6, color);
    final card = Rect.fromLTWH(x, top, 138, 50);
    p.box(card, const Color(0xff262e5e), 8);
    p.frame(card, color, 8, 1.8);
    if (u < .5) return;
    p.text(date, card.center.dx, top + 10, color: color, size: 13);
    p.text(name, card.center.dx, top + 25, size: 13);
    p.text(detail, card.center.dx, top + 39, color: pale, size: 12);
  }

  event(1946, 8, 18, '1946', 'Loi Houphouët-Boigny', 'Travail forcé aboli',
      gold, 1);
  event(1958, 194, 18, 'Décembre 1958', 'République autonome',
      'dans la Communauté', violet, ease(t, 1.7, 1.85));
  final free = ease(t, 2.4, 2.6);
  event(1960, 194, 136, '7 août 1960', 'Indépendance', 'État souverain', mint,
      free);
  if (free == 1) {
    for (final (i, color)
        in const [Color(0xffff8200), Colors.white, Color(0xff009a44)].indexed) {
      p.box(Rect.fromLTWH(154 + i * 11.0, 150, 11.2, 22), color, 0);
    }
  }
  if (t < 3) {
    if (free > 0) return;
    final x = px(_year(t));
    p.text('${_year(t)}', x, axis + 34);
    p.shape(
        Path()
          ..moveTo(x, axis + 12)
          ..lineTo(x - 7, axis + 24)
          ..lineTo(x + 7, axis + 24)
          ..close(),
        Colors.white);
  } else {
    p.line(px(1946), 119, px(1958) - 2, 119, gold, 4);
    p.text('12 ans', (px(1946) + px(1958)) / 2, 131, color: gold);
    p.line(px(1958) + 2, 119, px(1960), 119, mint, 4);
    p.text('2 ans', px(1960) + 21, 119, color: mint, size: 12.5);
  }
}

double _filled(double t) => t < 1
    ? 0
    : t < 2
        ? 2
        : t < 3
            ? 2 +
                (t >= 2.25 ? 1 : 0) +
                (t >= 2.45 ? .5 : 0) +
                (t >= 2.6 ? .5 : 0)
            : 4;

void _bar(CapsulePen p, double t) {
  const left = 52.0, beat = 66.0;
  double px(double time) => left + beat * time;
  // Portée, chiffrage et barres de mesure.
  for (int i = 0; i < 5; i++) {
    p.line(12, 38 + 10.0 * i, 328, 38 + 10.0 * i, pale, 1);
  }
  p.text('4', 26, 48, size: 20);
  p.text('4', 26, 69, size: 20);
  p.line(px(4) + 8, 38, px(4) + 8, 78, Colors.white, 3);
  final full = _filled(t);
  // Repère de pulsation, un aller complet par étape de comptage.
  final beatTime = t < 1
      ? t * 4
      : t >= 3 && t < 4
          ? (t - 3) * 4
          : -1.0;
  for (int i = 0; i < 4; i++) {
    final now = beatTime >= i && beatTime < i + 1;
    p.box(Rect.fromLTRB(px(i.toDouble()) + 1, 112, px(i + 1.0) - 1, 146),
        now ? const Color(0xff4b32c4) : const Color(0xff262e5e), 4);
    p.dot(px(i + .5), 170, 12, now ? gold : faint);
    p.text('${i + 1}', px(i + .5), 170,
        color: now ? capsuleNight : Colors.white, size: 15);
  }
  void head(double x, double y, bool open) {
    p.canvas.save();
    p.canvas.translate(x, y);
    p.canvas.rotate(-.35);
    final r = Rect.fromCenter(center: Offset.zero, width: 15, height: 10.5);
    open ? p.ovalLine(r, Colors.white, 2.6) : p.oval(r, Colors.white);
    p.canvas.restore();
  }

  void note(double start, double length, String kind, String value, Color color,
      double y) {
    final x = px(start) + 17;
    final grown =
        kind == 'blanche' && t < 2 ? .3 + .7 * ease(t, 1.1, 1.5) : 1.0;
    head(x, y, kind == 'blanche');
    p.line(x + 6.6, y - 2, x + 6.6, y - 34, Colors.white, 2.2);
    p.box(
        Rect.fromLTRB(px(start) + 3, 116, px(start + length * grown) - 3, 142),
        color,
        4);
    if (grown == 1) {
      p.text(value, px(start + length / 2), 129, color: capsuleNight, size: 14);
    }
  }

  if (full >= 2) {
    note(0, 2, 'blanche', '2 temps', gold, 68);
    p.text('Blanche', px(0) + 26, 95, color: gold);
  }
  if (full >= 3) {
    note(2, 1, 'noire', '1 temps', mint, 68);
    p.text('Noire', px(2) + 20, 95, color: mint);
  }
  if (full >= 3.5) note(3, .5, 'croche', '1/2', violet, 68);
  if (full >= 4) {
    note(3.5, .5, 'croche', '1/2', violet, 68);
    p.line(px(3) + 23.6, 34, px(3.5) + 23.6, 34, Colors.white, 5);
    p.text('2 croches', px(3) + 34, 95, color: violet);
  } else if (full >= 3.5) {
    p.trace(
        Path()
          ..moveTo(px(3) + 23.6, 34)
          ..quadraticBezierTo(px(3) + 34, 42, px(3) + 30, 54),
        Colors.white,
        2.4);
  }
  if (full == 0) {
    for (int i = 0; i < 4; i++) {
      final x = px(i.toDouble()) + 17;
      head(x, 68, false);
      p.line(x + 6.6, 66, x + 6.6, 34, Colors.white, 2.2);
      p.text('Noire', x + 3, 95, color: pale);
    }
  }
  p.text('Temps', 24, 170, color: pale, size: 12.5);
}

/// Le mur du fond est à 7 m, l’œil est à 3 m du premier plan.
final double _backWall = perspectiveScale(3, 7);
int _drawnLines(double t) =>
    [1.15, 1.3, 1.45, 1.6].where((limit) => t >= limit).length;

void _corridor(CapsulePen p, double t) {
  const frame = Rect.fromLTRB(14, 10, 326, 190);
  const vanish = Offset(170, 92);
  Offset at(Offset corner, double scale) => Offset.lerp(vanish, corner, scale)!;
  final corners = [
    frame.topLeft,
    frame.topRight,
    frame.bottomRight,
    frame.bottomLeft
  ];
  Rect section(double scale) =>
      Rect.fromPoints(at(frame.topLeft, scale), at(frame.bottomRight, scale));
  p.box(frame, const Color(0xff1d2447), 0);
  if (t >= 2) {
    final wall = section(_backWall);
    void face(List<Offset> points, Color color) {
      p.shape(Path()..addPolygon(points, true), color);
    }

    face([
      frame.bottomLeft,
      frame.bottomRight,
      wall.bottomRight,
      wall.bottomLeft
    ], const Color(0xff5a4636));
    face([frame.topLeft, frame.topRight, wall.topRight, wall.topLeft],
        const Color(0xff2c3566));
    face([frame.topLeft, wall.topLeft, wall.bottomLeft, frame.bottomLeft],
        const Color(0xff3c4684));
    face([frame.topRight, wall.topRight, wall.bottomRight, frame.bottomRight],
        const Color(0xff333c74));
  }
  final reach = t < 1 ? .4 + .6 * ease(t, .05, .5) : 1.0;
  p.dashed(170 - 156 * reach, vanish.dy, 170 + 156 * reach, vanish.dy, mint, 2);
  if (t >= 3) {
    // Lignes au sol tous les 2 m, de plus en plus serrées.
    for (int i = 1; i <= 3; i++) {
      if (ease(t, 3 + .1 * i, 3.1 + .1 * i) == 0) continue;
      final s = perspectiveScale(3, 2.0 * i);
      final a = at(frame.bottomLeft, s), b = at(frame.bottomRight, s);
      p.line(a.dx, a.dy, b.dx, b.dy, gold, 2);
      if (i < 3) p.text('${2 * i} m', b.dx + 19, b.dy - 8, size: 12.5);
    }
    // Porte à gauche, entre 1 m et 3 m, haute comme 80 % du mur.
    if (t >= 3.5) {
      final near = perspectiveScale(3, 1), far = perspectiveScale(3, 3);
      const lintel = Offset(14, 46);
      p.shape(
          Path()
            ..addPolygon([
              at(frame.bottomLeft, near),
              at(lintel, near),
              at(lintel, far),
              at(frame.bottomLeft, far)
            ], true),
          const Color(0xffa15827));
      p.trace(
          Path()
            ..addPolygon([
              at(frame.bottomLeft, near),
              at(lintel, near),
              at(lintel, far),
              at(frame.bottomLeft, far)
            ], true),
          Colors.white,
          2);
    }
  }
  if (t >= 1) {
    for (final (i, corner) in corners.indexed) {
      final u = t < 2 ? ease(t, 1.0 + .15 * i, 1.15 + .15 * i) : 1.0;
      if (u == 0) continue;
      // Une fois le mur posé, la partie cachée passe en pointillés.
      final end = t < 2 ? 1 - u : _backWall;
      final e = at(corner, end);
      p.line(corner.dx, corner.dy, e.dx, e.dy, gold, 2.4);
    }
  }
  if (t >= 2) {
    final u = ease(t, 2.05, 2.5);
    final r = section(_backWall);
    if (u == 1) p.box(r, const Color(0xff7d6cf0), 0);
    p.frame(r, Colors.white, 0, 1 + 1.6 * u);
    if (t < 3) p.text('Mur du fond', 170, r.top - 9, size: 12.5);
  }
  p.frame(frame, Colors.white, 0, 2);
  p.dot(vanish.dx, vanish.dy, 4.5, rose);
  p.text('PF', 170, vanish.dy + 13,
      color: t < 2 ? rose : Colors.white, size: 14);
  p.text('Horizon', 292, vanish.dy - 10, color: mint, size: 12.5);
}
