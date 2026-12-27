import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'books_model.dart';
import 'design.dart';

const _muted = Color(0xff5a5668);
const _rust = Color(0xffa8400c);
const _curveColors = [iris, jade, _rust, Color(0xffb1206a)];
const _curveNames = ['trait plein', 'tirets', 'pointillés', 'tirets et points'];
const _dashes = <List<double>>[
  [],
  [9, 6],
  [2, 5],
  [10, 5, 2, 5]
];

/// Écriture française : virgule décimale et espace des milliers. Un axe garde
/// les nombres de quatre chiffres groupés, car ce sont souvent des années.
String frenchNumber(num value, {int group = 5}) {
  var text = value == value.roundToDouble() && value.abs() < 1e15
      ? value.round().abs().toString()
      : value
          .abs()
          .toStringAsPrecision(6)
          .replaceFirst(RegExp(r'\.?0+$'), '')
          .replaceFirst('.', ',');
  final whole = text.split(',').first;
  if (whole.length >= group && RegExp(r'^\d+$').hasMatch(whole)) {
    text = whole.replaceAllMapped(
            RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}\u00a0') +
        text.substring(whole.length);
  }
  return value < 0 && text != '0' ? '−$text' : text;
}

List<Map<String, dynamic>> _items(BookFigure f, [String key = 'items']) =>
    ((f.data[key] ?? const []) as List).cast<Map<String, dynamic>>();

String _withUnit(num value, Object? unit) => [
      frenchNumber(value, group: 4),
      if (unit is String && unit.isNotEmpty) unit
    ].join('\u00a0');

/// Toutes les données de la figure en toutes lettres.
String describeFigure(BookFigure f) {
  final d = f.data;
  switch (f.kind) {
    case 'frise':
      return 'Frise chronologique. ${[
        for (final i in _items(f)) '${i['date']} : ${i['label']}'
      ].join(' ; ')}.';
    case 'barres':
      return 'Diagramme en barres. ${[
        for (final i in _items(f))
          '${i['label']} : ${_withUnit(i['value'], d['unit'])}'
      ].join(' ; ')}.';
    case 'etapes':
      return '${d['cycle'] == true ? 'Cycle' : 'Suite d’étapes'}. ${[
        for (final (i, s) in _items(f).indexed) '${i + 1}, ${s['label']}'
      ].join(' ; ')}${d['cycle'] == true ? ' ; puis retour à l’étape 1' : ''}.';
    case 'courbe':
      return 'Graphique. Axe horizontal : ${d['x']}. Axe vertical : ${d['y']}. ${[
        for (final (i, c) in _items(f, 'curves').indexed)
          '${c['label'] ?? 'Courbe ${i + 1}'} ${c['nuage'] == true ? 'a pour points non reliés' : 'passe par'} ${[
            for (final p in c['points']) //
              '(${frenchNumber(p[0])} ; ${frenchNumber(p[1])})'
          ].join(', ')}'
      ].join('. ')}.';
    case 'geometrie':
      final names = (d['noms'] ?? const {}) as Map;
      String name(Object? letters) =>
          '$letters'.split('').map((l) => names[l] ?? l).join();
      final points = (d['points'] as Map).keys.map(name).join(', ');
      final segments = ((d['segments'] ?? const []) as List)
          .map((s) => '[${name(s)}]')
          .join(', ');
      return [
        'Figure de géométrie. Points $points',
        if (segments.isNotEmpty) 'Segments $segments',
        for (final a in (d['droits'] ?? const []) as List)
          'Angle droit en ${name((a as String)[1])}, noté ${name(a)}',
        for (final a in (d['fleches'] ?? const []) as List)
          'Flèche de ${name((a as String)[0])} vers ${name(a[1])}',
        for (final m in _items(f, 'mesures'))
          '${name(m['segment'])} : ${m['text']}',
        for (final c in _items(f, 'cercles'))
          'Cercle de centre ${name(c['centre'])}, de rayon ${frenchNumber(c['rayon'])} sur le dessin',
      ].map((s) => '$s.').join(' ');
  }
  return '';
}

/// Dessine une figure d’un livre à partir de ses données.
class BookFigureView extends StatelessWidget {
  const BookFigureView(this.figure, {super.key});
  final BookFigure figure;
  @override
  Widget build(BuildContext context) => Semantics(
      image: true,
      container: true,
      label: describeFigure(figure),
      excludeSemantics: true,
      child: switch (figure.kind) {
        'frise' => _Timeline(figure),
        'barres' => _Bars(figure),
        'etapes' => _Steps(figure),
        'courbe' => _Curves(figure),
        _ => _Geometry(figure),
      });
}

class _Timeline extends StatelessWidget {
  const _Timeline(this.figure);
  final BookFigure figure;
  @override
  Widget build(BuildContext context) {
    final items = _items(figure);
    return Column(children: [
      for (final (i, item) in items.indexed)
        IntrinsicHeight(
            child:
                Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
              width: 24,
              child: CustomPaint(
                  painter: _RailPainter(
                      first: i == 0, last: i == items.length - 1))),
          const SizedBox(width: 10),
          Expanded(
              child: Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${item['date']}',
                            style: const TextStyle(
                                color: iris,
                                fontSize: 16,
                                fontWeight: FontWeight.w800)),
                        Text('${item['label']}',
                            style: const TextStyle(
                                color: ink, fontSize: 15.5, height: 1.4)),
                      ])))
        ]))
    ]);
  }
}

class _RailPainter extends CustomPainter {
  const _RailPainter({required this.first, required this.last});
  final bool first, last;
  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    canvas.drawLine(
        Offset(x, first ? 11 : 0),
        Offset(x, last ? 11 : size.height),
        Paint()
          ..color = const Color(0xffcdc4fb)
          ..strokeWidth = 3);
    canvas.drawCircle(Offset(x, 11), 7, Paint()..color = iris);
    canvas.drawCircle(Offset(x, 11), 3, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.first != first || old.last != last;
}

class _Bars extends StatelessWidget {
  const _Bars(this.figure);
  final BookFigure figure;
  @override
  Widget build(BuildContext context) {
    final items = _items(figure);
    final top = items.fold<num>(0, (m, i) => math.max(m, i['value'] as num));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final i in items)
        Padding(
            padding: const EdgeInsets.only(bottom: 13),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      spacing: 10,
                      children: [
                        Text('${i['label']}',
                            style: const TextStyle(
                                color: ink, fontSize: 15, height: 1.3)),
                        Text(_withUnit(i['value'], figure.data['unit']),
                            style: const TextStyle(
                                color: ink,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                fontFeatures: [FontFeature.tabularFigures()])),
                      ]),
                  const SizedBox(height: 5),
                  Container(
                      height: 14,
                      decoration: const BoxDecoration(
                          color: Color(0xffeeebfb),
                          borderRadius: BorderRadius.horizontal(
                              right: Radius.circular(4))),
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                          widthFactor: top == 0
                              ? 0
                              : ((i['value'] as num) / top).toDouble(),
                          heightFactor: 1,
                          child: const DecoratedBox(
                              decoration: BoxDecoration(
                                  color: iris,
                                  borderRadius: BorderRadius.horizontal(
                                      right: Radius.circular(4)))))),
                ]))
    ]);
  }
}

class _Steps extends StatelessWidget {
  const _Steps(this.figure);
  final BookFigure figure;
  @override
  Widget build(BuildContext context) {
    final items = _items(figure), cycle = figure.data['cycle'] == true;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, item) in items.indexed) ...[
        if (i > 0)
          const Padding(
              padding: EdgeInsets.symmetric(vertical: 2),
              child: Icon(Icons.arrow_downward_rounded, color: iris)),
        Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: const Color(0xffcdc4fb), width: 1.5),
                borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Text('${i + 1}',
                  style: const TextStyle(
                      color: iris, fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(width: 12),
              Expanded(
                  child: Text('${item['label']}',
                      style: const TextStyle(
                          color: ink, fontSize: 15.5, height: 1.4)))
            ]))
      ],
      if (cycle) ...[
        const SizedBox(height: 6),
        const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.replay_rounded, color: iris),
          SizedBox(width: 8),
          Flexible(
              child: Text('Le cycle reprend à l’étape 1',
                  style: TextStyle(color: ink, fontWeight: FontWeight.w700)))
        ])
      ]
    ]);
  }
}

// ---------------------------------------------------------------- Courbes

TextPainter _write(String text, TextScaler scaler,
        {Color color = _muted,
        double size = 12.5,
        FontWeight weight = FontWeight.w500,
        bool halo = false}) =>
    TextPainter(
        text: TextSpan(
            text: text,
            style: TextStyle(
                fontFamily: 'Roboto',
                fontFamilyFallback: const ['DejaVu'],
                color: halo ? null : color,
                foreground: halo
                    ? (Paint()
                      ..color = const Color(0xfffbfbfe)
                      ..style = PaintingStyle.stroke
                      ..strokeJoin = StrokeJoin.round
                      ..strokeWidth = 5)
                    : null,
                fontSize: size,
                fontWeight: weight)),
        textScaler: scaler,
        textDirection: TextDirection.ltr)
      ..layout();

/// Graduations rondes (1, 2 ou 5 × 10ⁿ) qui couvrent l’intervalle.
List<double> axisTicks(double low, double high, int wanted) {
  if (high <= low) {
    low -= 1;
    high += 1;
  }
  final rough = (high - low) / math.max(1, wanted);
  final base = math.pow(10, (math.log(rough) / math.ln10).floor()).toDouble();
  final step = [1, 2, 5, 10]
      .map((k) => k * base)
      .firstWhere((s) => s >= rough * .999, orElse: () => 10 * base);
  final first = (low / step + 1e-9).floor(), last = (high / step - 1e-9).ceil();
  return [
    for (var i = first; i <= last; i++)
      double.parse((i * step).toStringAsPrecision(12))
  ];
}

class _Curves extends StatelessWidget {
  const _Curves(this.figure);
  final BookFigure figure;
  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.6);
    final curves = _items(figure, 'curves');
    const name = TextStyle(
        color: ink, fontSize: 14, height: 1.3, fontWeight: FontWeight.w700);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('↑ ${figure.data['y']}', style: name),
      const SizedBox(height: 4),
      LayoutBuilder(
          builder: (context, box) => CustomPaint(
              size: Size(box.maxWidth, math.min(320, box.maxWidth * .72)),
              painter: _CurvePainter(curves, scaler))),
      Text('${figure.data['x']} →', style: name, textAlign: TextAlign.end),
      if (curves.length > 1 || curves.first['label'] != null) ...[
        const SizedBox(height: 8),
        for (final (i, c) in curves.indexed)
          Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(children: [
                CustomPaint(
                    size: const Size(38, 14),
                    painter: _SamplePainter(i, c['nuage'] == true)),
                const SizedBox(width: 9),
                Expanded(
                    child: Text(
                        curves.length == 1
                            ? '${c['label']}'
                            : '${c['label'] ?? 'Courbe ${i + 1}'} (${c['nuage'] == true ? 'points' : _curveNames[i % 4]})',
                        style: const TextStyle(
                            color: ink, fontSize: 14, height: 1.3)))
              ]))
      ]
    ]);
  }
}

void _dot(Canvas canvas, Offset at, int index) =>
    canvas.drawCircle(at, 4.6, Paint()..color = _curveColors[index % 4]);

void _stroke(Canvas canvas, Path path, int index) {
  final paint = Paint()
    ..color = _curveColors[index % 4]
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.8
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;
  final dash = _dashes[index % 4];
  if (dash.isEmpty) {
    canvas.drawPath(path, paint);
    return;
  }
  for (final metric in path.computeMetrics()) {
    var at = 0.0;
    for (var i = 0; at < metric.length; i++) {
      final size = dash[i % dash.length];
      if (i.isEven) {
        canvas.drawPath(
            metric.extractPath(at, math.min(at + size, metric.length)), paint);
      }
      at += size;
    }
  }
}

class _SamplePainter extends CustomPainter {
  const _SamplePainter(this.index, this.cloud);
  final int index;
  final bool cloud;
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    if (cloud) {
      for (final x in [7.0, 19.0, 31.0]) {
        _dot(canvas, Offset(x, y), index);
      }
      return;
    }
    _stroke(
        canvas,
        Path()
          ..moveTo(2, y)
          ..lineTo(size.width - 2, y),
        index);
  }

  @override
  bool shouldRepaint(_SamplePainter old) =>
      old.index != index || old.cloud != cloud;
}

class _CurvePainter extends CustomPainter {
  const _CurvePainter(this.curves, this.scaler);
  final List<Map<String, dynamic>> curves;
  final TextScaler scaler;
  @override
  void paint(Canvas canvas, Size size) {
    final data = [
      for (final c in curves)
        [
          for (final p in c['points'] as List)
            Offset((p[0] as num).toDouble(), (p[1] as num).toDouble())
        ]
    ];
    final all = [for (final d in data) ...d];
    double pick(
            double Function(Offset) of, double Function(double, double) f) =>
        all.map(of).reduce(f);
    final x0 = pick((p) => p.dx, math.min), x1 = pick((p) => p.dx, math.max);
    var y0 = pick((p) => p.dy, math.min), y1 = pick((p) => p.dy, math.max);
    // L’axe part de zéro quand les valeurs s’en approchent.
    if (y0 > 0 && y0 <= y1 * .5) y0 = 0;
    if (y1 < 0 && y1 >= y0 * .5) y1 = 0;
    final line = _write('0', scaler).height;
    final ys =
        axisTicks(y0, y1, math.max(2, (size.height / line / 2.6).floor()));
    final yText = [for (final v in ys) _write(frenchNumber(v), scaler)];
    final left = yText.fold<double>(0, (m, t) => math.max(m, t.width)) + 8;
    final bottom = size.height - line - 6, top = line / 2 + 2;
    var wanted = 6;
    var xs = axisTicks(x0, x1, wanted);
    double wide() => xs.fold(
        0, (m, v) => math.max(m, _write(frenchNumber(v), scaler).width));
    while (wanted > 1 && xs.length * (wide() + 12) > size.width - left) {
      xs = axisTicks(x0, x1, --wanted);
    }
    final right = size.width - math.max(10, wide() / 2);
    Offset at(double x, double y) => Offset(
        left + (x - xs.first) / (xs.last - xs.first) * (right - left),
        bottom - (y - ys.first) / (ys.last - ys.first) * (bottom - top));
    final grid = Paint()
      ..color = const Color(0xffe4e1f0)
      ..strokeWidth = 1;
    final axis = Paint()
      ..color = _muted
      ..strokeWidth = 1.6;
    for (final (i, y) in ys.indexed) {
      canvas.drawLine(at(xs.first, y), at(xs.last, y), grid);
      final t = yText[i];
      t.paint(canvas,
          Offset(left - 8 - t.width, at(xs.first, y).dy - t.height / 2));
    }
    for (final x in xs) {
      canvas.drawLine(at(x, ys.first), at(x, ys.last), grid);
      final t = _write(frenchNumber(x), scaler);
      t.paint(canvas, Offset(at(x, ys.first).dx - t.width / 2, bottom + 5));
    }
    final zeroY = ys.first <= 0 && ys.last >= 0 ? 0.0 : ys.first;
    final zeroX = xs.first <= 0 && xs.last >= 0 ? 0.0 : xs.first;
    canvas.drawLine(at(xs.first, zeroY), at(xs.last, zeroY), axis);
    canvas.drawLine(at(zeroX, ys.first), at(zeroX, ys.last), axis);
    for (final (i, points) in data.indexed) {
      if (curves[i]['nuage'] == true) {
        for (final p in points) {
          _dot(canvas, at(p.dx, p.dy), i);
        }
        continue;
      }
      final path = Path();
      for (final (n, p) in points.indexed) {
        final o = at(p.dx, p.dy);
        n == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
      }
      _stroke(canvas, path, i);
      if (points.length > 12) continue;
      for (final p in points) {
        canvas.drawCircle(
            at(p.dx, p.dy), 3.6, Paint()..color = _curveColors[i % 4]);
      }
    }
  }

  @override
  bool shouldRepaint(_CurvePainter old) =>
      old.curves != curves || old.scaler != scaler;
}

// ---------------------------------------------------------------- Géométrie

class _Geometry extends StatelessWidget {
  const _Geometry(this.figure);
  final BookFigure figure;
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final plan = _Plan(figure.data);
      // Une figure chargée n’a pas la place de très grandes étiquettes : elles
      // se recouvriraient. La légende garde, elle, la taille choisie.
      final crowded = plan.points.length + plan.measures.length > 6 ||
          plan.names.values.any((n) => n.length > 2);
      final scaler = MediaQuery.textScalerOf(context)
          .clamp(maxScaleFactor: crowded ? 1.15 : 1.6);
      final width = math.min(box.maxWidth, 440.0);
      final margin = 2 * _Plan.margin(scaler);
      final height = (plan.bounds.height /
                  math.max(plan.bounds.width, 1e-9) *
                  (width - margin) +
              margin)
          .clamp(120.0, 340.0);
      return Center(
          child: CustomPaint(
              size: Size(width, height),
              painter: _GeometryPainter(plan, scaler)));
    });
  }
}

class _Plan {
  _Plan(Map<String, dynamic> d)
      : points = {
          for (final e in (d['points'] as Map).entries)
            e.key as String: Offset(
                (e.value[0] as num).toDouble(), (e.value[1] as num).toDouble())
        },
        segments = ((d['segments'] ?? const []) as List).cast<String>(),
        arrows = ((d['fleches'] ?? const []) as List).cast<String>(),
        names = ((d['noms'] ?? const {}) as Map).cast<String, String>(),
        rights = ((d['droits'] ?? const []) as List).cast<String>(),
        measures = [
          for (final m in (d['mesures'] ?? const []) as List)
            (m['segment'] as String, m['text'] as String)
        ],
        circles = [
          for (final c in (d['cercles'] ?? const []) as List)
            (c['centre'] as String, (c['rayon'] as num).toDouble())
        ];
  final Map<String, Offset> points;
  final List<String> segments, arrows, rights;
  final Map<String, String> names;

  /// Tous les traits droits, fléchés ou non.
  List<String> get lines => [...segments, ...arrows];
  final List<(String, String)> measures;
  final List<(String, double)> circles;

  static double margin(TextScaler scaler) => scaler.scale(26);

  late final Rect bounds = () {
    var r = Rect.fromPoints(points.values.first, points.values.first);
    for (final p in points.values) {
      r = r.expandToInclude(Rect.fromPoints(p, p));
    }
    for (final (o, radius) in circles) {
      r = r
          .expandToInclude(Rect.fromCircle(center: points[o]!, radius: radius));
    }
    return r;
  }();
}

class _GeometryPainter extends CustomPainter {
  const _GeometryPainter(this.plan, this.scaler);
  final _Plan plan;
  final TextScaler scaler;
  @override
  void paint(Canvas canvas, Size size) {
    final b = plan.bounds, margin = _Plan.margin(scaler);
    final k = math.min((size.width - 2 * margin) / math.max(b.width, 1e-9),
        (size.height - 2 * margin) / math.max(b.height, 1e-9));
    // Dans les données, l’axe vertical monte.
    Offset at(Offset p) => Offset(size.width / 2 + (p.dx - b.center.dx) * k,
        size.height / 2 - (p.dy - b.center.dy) * k);
    final points = {for (final e in plan.points.entries) e.key: at(e.value)};
    final line = Paint()
      ..color = ink
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final (o, r) in plan.circles) {
      canvas.drawCircle(points[o]!, r * k, line..color = iris);
    }
    line.color = ink;
    for (final s in plan.segments) {
      canvas.drawLine(points[s[0]]!, points[s[1]]!, line);
    }
    Offset unit(Offset v) => v.distance < 1e-6 ? Offset.zero : v / v.distance;
    for (final a in plan.arrows) {
      final from = points[a[0]]!, tip = points[a[1]]!;
      final u = unit(tip - from), n = Offset(-u.dy, u.dx);
      final head = math.min(15.0, (tip - from).distance * .45);
      canvas.drawLine(
          from,
          tip - u * head * .8,
          Paint()
            ..color = jade
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round);
      final base = tip - u * head, side = n * head * .42;
      canvas.drawPath(Path()..addPolygon([tip, base + side, base - side], true),
          Paint()..color = jade);
    }
    for (final a in plan.rights) {
      final o = points[a[1]]!;
      final u = points[a[0]]! - o, v = points[a[2]]! - o;
      final side = math.min(15.0, math.min(u.distance, v.distance) * .3);
      final p = unit(u) * side, q = unit(v) * side;
      canvas.drawPath(
          Path()
            ..moveTo((o + p).dx, (o + p).dy)
            ..lineTo((o + p + q).dx, (o + p + q).dy)
            ..lineTo((o + q).dx, (o + q).dy),
          Paint()
            ..color = _rust
            ..strokeWidth = 2.2
            ..style = PaintingStyle.stroke);
    }
    final centre =
        points.values.reduce((a, c) => a + c) / points.length.toDouble();
    final taken = <Rect>[];
    Rect boxAt(Offset middle, TextPainter t) =>
        Rect.fromCenter(center: middle, width: t.width, height: t.height);
    double clash(Rect r) {
      var sum = 0.0;
      for (final other in taken) {
        if (r.overlaps(other)) {
          final i = r.intersect(other);
          sum += i.width * i.height;
        }
      }
      // Un texte ne doit pas non plus être barré par un trait.
      for (final s in plan.lines) {
        final p = points[s[0]]!, q = points[s[1]]!;
        final steps = math.max(1, ((q - p).distance / 4).ceil());
        for (var n = 0; n <= steps; n++) {
          if (r.contains(Offset.lerp(p, q, n / steps)!)) sum += 30;
        }
      }
      // Ni cacher un point ou la pointe d’une flèche.
      for (final o in points.values) {
        if (r.inflate(2).contains(o)) sum += 60;
      }
      for (final a in plan.arrows) {
        final tip = points[a[1]]!, u = unit(tip - points[a[0]]!);
        final head = Offset(-u.dy, u.dx) * 6;
        for (final o in [tip - u * 14 + head, tip - u * 14 - head]) {
          if (r.contains(o)) sum += 25;
        }
      }
      for (final (o, radius) in plan.circles) {
        for (var n = 0; n < 72; n++) {
          if (r.contains(points[o]! +
              Offset.fromDirection(n * math.pi / 36, radius * k))) {
            sum += 25;
          }
        }
      }
      if (!(Offset.zero & size).inflate(1).contains(r.topLeft) ||
          !(Offset.zero & size).inflate(1).contains(r.bottomRight)) {
        sum += 400;
      }
      return sum;
    }

    // Une étiquette séparée de son point par un trait nommerait la zone voisine.
    bool apart(String key, Offset label) => plan.lines.any((s) {
          if (s.contains(key)) return false;
          final o = points[key]!, p = points[s[0]]!, q = points[s[1]]!;
          double turn(Offset a, Offset b, Offset c) =>
              (b.dx - a.dx) * (c.dy - a.dy) - (b.dy - a.dy) * (c.dx - a.dx);
          return turn(o, label, p) * turn(o, label, q) < 0 &&
              turn(p, q, o) * turn(p, q, label) < 0;
        });
    (Rect, double) find(TextPainter text, List<Offset> choices, [String? of]) {
      var best = boxAt(choices.first, text), cost = double.infinity;
      for (final c in choices) {
        final r = boxAt(c, text);
        final here = clash(r) + (of != null && apart(of, c) ? 300 : 0);
        if (here < cost - 1e-6) {
          best = r;
          cost = here;
        }
      }
      return (best, cost);
    }

    // En très grand texte, la place manque parfois : un liseré garde
    // l’étiquette lisible sur le trait.
    void write(TextPainter Function({bool halo}) text, Rect box, bool halo) {
      taken.add(box.inflate(1));
      if (halo) text(halo: true).paint(canvas, box.topLeft);
      text().paint(canvas, box.topLeft);
    }

    // Faute de place à côté, le nom d’une zone s’écrit au point exact, plus
    // petit s’il le faut.
    void writeZone(String name, Offset at) {
      for (final size in [17.0, 14.5, 12.0]) {
        TextPainter text({bool halo = false}) => _write(name, scaler,
            color: iris, size: size, weight: FontWeight.w800, halo: halo);
        final box = boxAt(at, text());
        final ink = Rect.fromCenter(
            center: at, width: box.width, height: box.height * .6);
        if (size > 12 && clash(ink) > 60) continue;
        write(text, box, true);
        return;
      }
    }

    for (final e in points.entries) {
      var pull = Offset.zero;
      for (final s in plan.lines) {
        if (s.contains(e.key)) {
          final other = points[s[0] == e.key ? s[1] : s[0]]!;
          pull += unit(other - e.value);
        }
      }
      var away = unit(-pull);
      if (pull.distance < .2) away = unit(e.value - centre);
      if (away == Offset.zero) away = const Offset(0, -1);
      final name = plan.names[e.key] ?? e.key;
      TextPainter label({bool halo = false}) => _write(name, scaler,
          color: iris, size: 17, weight: FontWeight.w800, halo: halo);
      final text = label();
      final far = math.max(scaler.scale(15), text.width / 2 + 7);
      final (box, cost) = find(
          text,
          [
            for (final turn in [
              0,
              .5,
              -.5,
              1,
              -1,
              1.6,
              -1.6,
              2.4,
              -2.4,
              math.pi
            ])
              e.value + Offset.fromDirection(away.direction + turn, far),
            // Un nom long se rapproche au-dessus ou au-dessous du point.
            for (final gap in [5.0, 9.0, 15.0])
              for (var n = 0; n < 16; n++)
                if (Offset.fromDirection(away.direction + n * math.pi / 8)
                    case final way)
                  e.value +
                      Offset(way.dx * (text.width / 2 + gap),
                          way.dy * (text.height / 2 + gap))
          ],
          e.key);
      if (cost > 0 &&
          name.length > 2 &&
          !plan.lines.any((s) => s.contains(e.key)) &&
          !plan.circles.any((c) => c.$1 == e.key)) {
        writeZone(name, e.value);
        continue;
      }
      // Un point ne cache pas la pointe d’une flèche.
      if (!plan.arrows.any((a) => a[1] == e.key)) {
        canvas.drawCircle(e.value, 3.4, Paint()..color = ink);
      }
      write(label, box, cost > 0);
    }
    for (final (segment, value) in plan.measures) {
      final p = points[segment[0]]!, q = points[segment[1]]!;
      final u = unit(q - p);
      var normal = Offset(-u.dy, u.dx);
      final middle = (p + q) / 2;
      if ((middle + normal - centre).distance <
          (middle - normal - centre).distance) {
        normal = -normal;
      }
      TextPainter label({bool halo = false}) => _write(value, scaler,
          color: _rust, size: 14.5, weight: FontWeight.w700, halo: halo);
      final text = label();
      // Le texte reste horizontal : on l’écarte selon son encombrement.
      final gap = normal.dx.abs() * text.width / 2 +
          normal.dy.abs() * text.height / 2 +
          5;
      final (box, cost) = find(text, [
        for (final side in [1, -1])
          for (final t in [.5, .4, .6, .3, .7])
            Offset.lerp(p, q, t.toDouble())! + normal * gap * side.toDouble(),
        for (final wide in [1.4, 1.8])
          for (final side in [1, -1])
            for (final t in [.5, .35, .65, .2, .8])
              Offset.lerp(p, q, t)! + normal * gap * wide * side.toDouble()
      ]);
      write(label, box, cost > 0);
    }
  }

  @override
  bool shouldRepaint(_GeometryPainter old) =>
      old.plan != plan || old.scaler != scaler;
}
