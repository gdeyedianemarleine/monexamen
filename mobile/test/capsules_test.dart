import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/capsules.dart';
import 'package:mission_reader/capsules_math.dart';
import 'package:mission_reader/capsules_pen.dart';
import 'package:mission_reader/capsules_scenes_sciences.dart' show ohmSetting;
import 'package:mission_reader/design.dart';
import 'package:mission_reader/lab3d.dart';
import 'package:mission_reader/learning_live_media_local.dart';

/// Mesure attendue à t = 0, 1, 2, 3 et 4.
const _measures = {
  'tir': [
    't = 0,00 s   •   x = 0,00 m   •   y = 0,00 m',
    't = 1,00 s   •   x = 6,00 m   •   y = 5,00 m',
    't = 1,00 s   •   x = 6,00 m   •   y = 5,00 m',
    't = 2,00 s   •   x = 12,00 m   •   y = 0,00 m',
    't = 2,00 s   •   x = 12,00 m   •   y = 0,00 m',
  ],
  'tangente': [
    'Sécante   •   pente ≈ 1,50',
    'Sécante   •   pente ≈ 1,50',
    'Sécante   •   pente ≈ 1,13',
    'Tangente   •   pente = 1',
    'Tangente   •   pente = 1',
  ],
  'proportion': [
    '1 × 250 = 250 F CFA',
    '3 × 250 = 750 F CFA',
    '5 × 250 = 1250 F CFA',
    '6 × 250 = 1500 F CFA',
    '6 × 250 = 1500 F CFA',
  ],
  'balance': [
    '3x + 150 = 900',
    '3x + 150 = 900',
    '3x = 750',
    'x = 250 F CFA',
    '3 × 250 + 150 = 900 F CFA',
  ],
  'pythagore': [
    '4 triangles de 30 m²',
    'd² = 289 − 120 = 169 m²',
    'Surface libre = 169 m²',
    'd = √(144 + 25) = 13 m',
    'd = √(144 + 25) = 13 m',
  ],
  'thales': [
    'AM/AB = 4/6 = 2/3',
    'AN = 9 × 4/6 = 6 cm',
    'MN/BC = 2/3',
    'MN = 12 × 4/6 = 8 cm',
    'MN = 12 × 4/6 = 8 cm',
  ],
  'integrale': [
    'De f(0) = 1 à f(3) = 7 m',
    '3 rectangles   •   somme = 9,00 m²',
    '6 rectangles   •   somme = 10,50 m²',
    'Aire = F(3) − F(0) = 12 m²',
    'Aire = F(3) − F(0) = 12 m²',
  ],
  'suite': [
    'u₀ = 500 livres',
    'u₁ = 500 × 1,2 = 600 livres',
    'u₂ = 600 × 1,2 = 720 livres',
    'u₃ = 720 × 1,2 = 864 livres',
    'u₃ = 720 × 1,2 = 864 livres',
  ],
  'ohm': [
    'I = 0,30 A   •   P = 3,60 W',
    'I = 0,30 A   •   P = 3,60 W',
    'I = 0,30 A   •   P = 3,60 W',
    'I = 0,15 A   •   P = 0,90 W',
    'I = 0,15 A   •   P = 1,80 W',
  ],
  'lentille': [
    'f′ = 20 cm   •   C = +5 δ',
    'OA = 40 cm = 2 × f′',
    'Intersection à 40 cm de O',
    'OA′ = 40 cm   •   grandissement −1',
    'OA′ = 40 cm   •   grandissement −1',
  ],
  'dosage': [
    'V = 0,0 mL   •   pH = 1,2',
    'V = 0,0 mL   •   pH = 1,2',
    'V = 5,0 mL   •   pH = 1,6',
    'V = 12,0 mL   •   pH = 7,0',
    'V = 18,0 mL   •   pH = 12,2',
  ],
  'ressort': [
    't = 0,000 s   •   x = 2,0 cm   •   F = −2,0 N',
    't = 0,000 s   •   x = 2,0 cm   •   F = −2,0 N',
    't = 0,157 s   •   x = −2,0 cm   •   F = 2,0 N',
    't = 0,000 s   •   x = 2,0 cm   •   F = −2,0 N',
    't = 0,628 s   •   x = 2,0 cm   •   F = −2,0 N',
  ],
  'respiration': [
    'Sang arrivant   •   15 mL de O₂ pour 100 mL',
    'O₂ dans 100 mL de sang = 15,0 mL',
    'CO₂   •   du sang vers l’air',
    'Gain = 20 − 15 = 5 mL de O₂ pour 100 mL',
    'Gain = 20 − 15 = 5 mL de O₂ pour 100 mL',
  ],
  'synapse': [
    'Trajet sur l’axone = 0 %',
    'Vésicules ouvertes = 0 sur 2',
    'Récepteurs occupés = 0 sur 4',
    'Sens du message   •   de A vers B',
    'Sens du message   •   de A vers B',
  ],
  'meiose': [
    '1 cellule   •   2 chromosomes doubles',
    'Homologues séparés à 0 %',
    'Chromatides séparées à 0 %',
    '1/4 AA   •   1/2 Aa   •   1/4 aa',
    '1/4 AA   •   1/2 Aa   •   1/4 aa',
  ],
  'frise': [
    'Année 1946',
    'Année 1946',
    'Année 1958   •   12 ans après 1946',
    '1958 − 1946 = 12 ans   •   1960 − 1958 = 2 ans',
    '1958 − 1946 = 12 ans   •   1960 − 1958 = 2 ans',
  ],
  'mesure': [
    '4 noires = 4 temps',
    '2 temps sur 4',
    '2 temps sur 4',
    '2 + 1 + 1/2 + 1/2 = 4 temps',
    '2 + 1 + 1/2 + 1/2 = 4 temps',
  ],
  'perspective': [
    '1 point de fuite sur l’horizon',
    'Fuyantes tracées = 0 sur 4',
    'Mur du fond = 30 % du format',
    'Taille à 2 m = 60 %   •   à 4 m = 43 %',
    'Taille à 2 m = 60 %   •   à 4 m = 43 %',
  ],
};

/// Fragment de la légende de chaque étape, et mesure à la fin de cette étape.
const _ends = {
  'tir': [
    ('10 m/s vers le haut', 'y = 5,00 m'),
    ('= 5 m', 'y = 5,00 m'),
    ('t = 2 s', 't = 2,00 s'),
    ('= 12 m', 'x = 12,00 m')
  ],
  'tangente': [
    ('= 1,5', '1,50'),
    ('1 + h/2', '1,13'),
    ('tend vers 1', '1,00'),
    ('monte d’une unité', '= 1')
  ],
  'proportion': [
    ('250 F', '= 250'),
    ('Trois', '3 ×'),
    ('1 250', '= 1250'),
    ('1 500', '= 1500')
  ],
  'balance': [
    ('3x + 150 = 900', '3x + 150 = 900'),
    ('3x = 750', '= 750'),
    ('= 250', '= 250'),
    ('3 × 250 + 150', '3 × 250 + 150 = 900')
  ],
  'pythagore': [
    ('quatre', '4 triangles'),
    ('= 169', '= 169'),
    ('169 m²', '169 m²'),
    ('d = 13 m', '= 13 m')
  ],
  'thales': [
    ('= 2/3', '= 2/3'),
    ('= 6 cm', '= 6 cm'),
    ('deux parts sur trois', '2/3'),
    ('= 8 cm', '= 8 cm')
  ],
  'integrale': [
    ('y = 2x + 1', 'f(3) = 7'),
    ('= 9 m²', '9,00'),
    ('vers 12 sans le dépasser', '48 rectangles   •   somme = 11,81'),
    ('= 12 m²', '= 12 m²')
  ],
  'suite': [
    ('500', '500'),
    ('= 600', '= 600'),
    ('= 720', '= 720'),
    ('= 864', '= 864')
  ],
  'ohm': [
    ('0,30 A', '0,30 A'),
    ('3,6 W', '3,60 W'),
    ('0,15 A', '0,15 A   •   P = 0,90'),
    ('1,8 W', '0,15 A   •   P = 1,80')
  ],
  'lentille': [
    ('+5 dioptries', '+5 δ'),
    ('40 cm', '40 cm'),
    ('B′', '40 cm'),
    ('renversée et de même taille', '−1')
  ],
  'dosage': [
    ('pH de départ est bas', 'pH = 1,2'),
    ('5 mL', 'V = 5,0 mL'),
    ('12 mL', 'V = 12,0 mL   •   pH = 7,0'),
    ('0,060 mol/L', 'V = 18,0 mL')
  ],
  'ressort': [
    ('2 cm', 'x = 2,0 cm'),
    ('−2 cm', 'x = −2,0 cm'),
    ('0,314 s', 't = 0,314 s   •   x = 2,0'),
    ('0,628 s', 't = 0,628 s   •   x = 2,0')
  ],
  'respiration': [
    ('ventilation', '15 mL'),
    ('15 à 20 mL', '20,0 mL'),
    ('du sang vers l’air', 'du sang vers l’air'),
    ('= 5 mL', '= 5 mL')
  ],
  'synapse': [
    ('axone', '100 %'),
    ('vésicules', '2 sur 2'),
    ('récepteurs', '4 sur 4'),
    ('de A vers B', 'de A vers B')
  ],
  'meiose': [
    ('chaque chromosome homologue', '2 chromosomes doubles'),
    ('sépare les homologues', '100 %'),
    ('sépare les chromatides', '100 %'),
    ('1/2 de Aa', '1/2 Aa')
  ],
  'frise': [
    ('1946', '1946'),
    ('décembre 1958, douze', '1958   •   12 ans'),
    ('7 août 1960', '1960   •   14 ans'),
    ('douze ans puis deux ans', '12 ans')
  ],
  'mesure': [
    ('quatre noires', '4 noires'),
    ('dure deux temps', '2 temps'),
    ('remplissent le temps 4', '4 temps sur 4'),
    ('= 4', '= 4 temps')
  ],
  'perspective': [
    ('point de fuite', '1 point de fuite'),
    ('quatre coins', '4 sur 4'),
    ('mur du fond', '30 %'),
    ('se resserrent', '43 %')
  ],
};

/// Mots et valeurs communs au cours et à la capsule, par leçon.
const _notions = {
  'Projectile et énergie mécanique': ['6 m/s', 'g = 10 m/s²', 'sommet', '5 m'],
  'Dérivée et tangente': ['pente', 'tend vers 0', 'tangente'],
  'Équations et balance': ['3x + 150 = 900', '3x = 750', '250', 'règle'],
  'Pythagore et diagonales': ['12² + 5² = 169', 'd = 13 m', 'cour'],
  'Révision · Calculer une longueur avec Thalès': [
    'AM = 4 cm',
    'AB = 6 cm',
    'AC = 9 cm',
    'BC = 12 cm',
    '12 × 2/3 = 8 cm'
  ],
  'Mesurer une aire par intégration': [
    'y = 2x + 1',
    'F(x) = x² + x',
    'F(3) − F(0)',
    '12 m²'
  ],
  'Suites géométriques et croissance': ['20 %', '500', '1,2', '720'],
  'Loi d’Ohm et puissance': ['12/40', '0,30 A', '3,6 W', '0,9 W'],
  'Lentilles et foyer': ['foyer image F′', 'C = 1/', '+5 dioptries'],
  'Concentration et dosage acido-basique': [
    '20 mL',
    '12 mL',
    '0,10',
    '0,060 mol/L',
    'équivalence'
  ],
  'Période d’un oscillateur à ressort': [
    '0,25 kg',
    '100 N/m',
    '0,314 s',
    '√4',
    'T = 2π√(m/k)'
  ],
  'Les échanges respiratoires': [
    '100 mL de sang',
    '20 − 15 = 5 mL',
    'pression partielle',
    'capillaire'
  ],
  'Suivre un message nerveux': ['potentiel d’action', 'axone', 'récepteurs'],
  'Révision · Transmission à la synapse': [
    'vésicules',
    'neurotransmetteur',
    'de A vers B'
  ],
  'Méiose et ségrégation': ['homologues', 'chromatides sœurs', 'Aa × Aa'],
  'Une chronologie de l’indépendance': [
    'Houphouët-Boigny',
    '1946',
    'décembre 1958',
    '7 août 1960'
  ],
  'La marche vers l’indépendance': [
    'Houphouët-Boigny',
    '1946',
    '1958',
    '7 août 1960'
  ],
  'Durées et mesure à 4/4': ['4/4', 'blanche', 'croche', 'demi', '1/2 + 1/2'],
  'Perspective à un point de fuite': [
    'horizon',
    'point de fuite',
    'fuyantes',
    'mur du fond',
    'porte'
  ],
};

List<(String, Rect)> _labels(CapsuleSpec c, double t) {
  final boxes = <(String, Rect)>[];
  final recorder = ui.PictureRecorder();
  c.paint(CapsulePen(Canvas(recorder), boxes: boxes), t);
  recorder.endRecording().dispose();
  return boxes;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final lessons =
      (jsonDecode(File('assets/lessons.json').readAsStringSync()) as List)
          .cast<Map<String, dynamic>>();
  setUpAll(() async {
    await (FontLoader('Roboto')
          ..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))
          ..addFont(rootBundle.load('assets/fonts/Roboto-Bold.ttf')))
        .load();
    await (FontLoader('DejaVu')
          ..addFont(rootBundle.load('assets/fonts/DejaVuSans.ttf')))
        .load();
  });
  void screen(WidgetTester t, double width, double height) {
    t.view.physicalSize = Size(width, height);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  Widget page(Widget child, {bool still = false, double scale = 1}) =>
      MaterialApp(
          theme: missionTheme(),
          builder: (context, app) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                  disableAnimations: still,
                  textScaler: TextScaler.linear(scale)),
              child: app!),
          home: child);
  Widget alone(CapsuleSpec c) =>
      Scaffold(body: SingleChildScrollView(child: CapsuleView(c)));

  group('Formules', () {
    test('Équation, Pythagore et Thalès', () {
      expect(linearSolution(3, 150, 900), 250);
      expect(3 * linearSolution(3, 150, 900) + 150, 900);
      expect(hypotenuse(12, 5), 13);
      for (final (a, b) in [(12.0, 5.0), (3.0, 4.0), (8.0, 15.0), (2.5, 7.1)]) {
        expect(pythagorasFreeArea(a, b), closeTo(a * a + b * b, 1e-9));
      }
      expect(thales(12, 4, 6), 8);
      expect(thales(9, 4, 6), 6);
    });
    test('Intégrale approchée par défaut puis exacte', () {
      expect(leftRectangles(panelEdge, 0, 3, 3), 9);
      double last = 0;
      for (final n in [3, 6, 12, 24, 48, 3000]) {
        final sum = leftRectangles(panelEdge, 0, 3, n);
        expect(sum, closeTo(12 - 9 / n, 1e-9));
        expect(sum, inExclusiveRange(last, 12));
        last = sum;
      }
    });
    test('Loi d’Ohm et réglages de la capsule', () {
      expect(ohmCurrent(12, 40), closeTo(.3, 1e-12));
      expect(ohmPower(12, 40), closeTo(3.6, 1e-12));
      expect(ohmPower(6, 40), closeTo(.9, 1e-12));
      expect(ohmPower(12, 80), closeTo(1.8, 1e-12));
      for (double t = 0; t <= 4; t += .05) {
        final s = ohmSetting(t);
        expect(ohmPower(s.volts, s.ohms),
            closeTo(s.volts * ohmCurrent(s.volts, s.ohms), 1e-9));
        expect(s.volts, inInclusiveRange(6, 12));
        expect(s.ohms, inInclusiveRange(40, 80));
      }
    });
    test('Images d’une lentille mince', () {
      expect(vergence(20), 5);
      expect(vergence(10), 10);
      final same = lensImage(20, 40);
      expect(same.distance, 40);
      expect(same.magnification, -1);
      final far = lensImage(20, 1e9);
      expect(far.distance, closeTo(20, 1e-5));
      final small = lensImage(20, 60);
      expect(small.distance, closeTo(30, 1e-9));
      expect(small.magnification, closeTo(-.5, 1e-9));
      final virtual = lensImage(20, 10);
      expect(virtual.distance, -20);
      expect(virtual.magnification, 2);
      for (final d in [25.0, 40.0, 90.0]) {
        expect(1 / lensImage(20, d).distance + 1 / d, closeTo(1 / 20, 1e-12));
      }
    });
    test('Dosage d’un acide fort par une base forte', () {
      expect(acidConcentration(.1, 12, 20), closeTo(.06, 1e-12));
      double ph(double v) => titrationPh(.06, 20, .1, v);
      expect(ph(0), closeTo(-math.log(.06) / math.ln10, 1e-6));
      expect(ph(5), closeTo(-math.log(.7 / 25) / math.ln10, 1e-6));
      expect(ph(12), closeTo(7, 1e-6));
      expect(ph(18), closeTo(14 + math.log(.6 / 38) / math.ln10, 1e-6));
      for (double v = 0; v < 18; v += .25) {
        expect(ph(v + .25), greaterThan(ph(v)));
      }
    });
    test('Oscillateur, suite et perspective', () {
      final period = springPeriod(.25, 100);
      expect(period, closeTo(.31416, 1e-5));
      expect(springPeriod(1, 100), closeTo(2 * period, 1e-12));
      expect(springPosition(.02, .25, 100, period / 4), closeTo(0, 1e-12));
      expect(springPosition(.02, .25, 100, period / 2), closeTo(-.02, 1e-12));
      expect(springPosition(.02, .25, 100, period), closeTo(.02, 1e-12));
      expect([for (int n = 0; n < 4; n++) geometricTerm(500, 1.2, n).round()],
          [500, 600, 720, 864]);
      expect(perspectiveScale(3, 0), 1);
      expect(perspectiveScale(3, 2), closeTo(.6, 1e-12));
      expect(perspectiveScale(3, 7), closeTo(.3, 1e-12));
      expect(fr(-.001), '0,00');
      expect(fr(-1.5, 1), '−1,5');
    });
  });

  test('Contrat des capsules, quatre étapes et répartition', () {
    expect(capsules.length, greaterThanOrEqualTo(12));
    expect(capsules.map((c) => c.id).toSet(), hasLength(capsules.length));
    expect(capsules.where((c) => c.level == 'BEPC').length,
        greaterThanOrEqualTo(5));
    expect(capsules.where((c) => c.level == 'BAC').length,
        greaterThanOrEqualTo(5));
    expect(
        capsules.map((c) => c.subject).toSet().length, greaterThanOrEqualTo(5));
    expect(_measures.keys.toSet(), capsules.map((c) => c.id).toSet());
    for (final c in capsules) {
      expect(c.captions, hasLength(4), reason: c.id);
      expect(c.scene, isNotEmpty);
      for (final caption in c.captions) {
        expect(caption.length, lessThan(230), reason: '${c.id} $caption');
      }
    }
    expect(capsuleById('absent'), isNull);
  });
  for (final c in capsules) {
    test('Mesures, légendes et textes du dessin • ${c.id}', () {
      expect([for (int i = 0; i <= 4; i++) c.measure(i.toDouble())],
          _measures[c.id]);
      for (int i = 0; i < 4; i++) {
        final (caption, measure) = _ends[c.id]![i];
        expect(c.captions[i], contains(caption));
        expect(c.measure(i == 3 ? 4 : i + 1 - 1e-6), contains(measure));
      }
      // Aucun texte ne sort du cadre ni n’en recouvre un autre.
      for (int step = 0; step <= 160; step++) {
        final labels = _labels(c, step / 40);
        for (int i = 0; i < labels.length; i++) {
          final (name, box) = labels[i];
          expect(
              box.left >= -.5 &&
                  box.right <= 340.5 &&
                  box.top >= -.5 &&
                  box.bottom <= c.height + .5,
              isTrue,
              reason: '${c.id} t=${step / 40} « $name » $box');
          for (int j = 0; j < i; j++) {
            final (other, rect) = labels[j];
            expect(box.deflate(1).overlaps(rect.deflate(1)), isFalse,
                reason: '${c.id} t=${step / 40} « $name » sur « $other »');
          }
        }
      }
    });
  }

  test('Chaque association vise une leçon existante et sa notion', () {
    final linked = [
      for (final c in capsules)
        for (final title in c.lessons) title
    ];
    expect(linked.toSet(), hasLength(linked.length));
    expect(linked.toSet(), _notions.keys.toSet());
    for (final c in capsules) {
      final capsule = '${c.title} ${c.captions.join(' ')} '
              '${[for (double t = 0; t <= 4; t += .25) c.measure(t)].join(' ')}'
          .toLowerCase();
      for (final title in c.lessons) {
        final doc = lessons.singleWhere((d) =>
            d['title'] == title &&
            d['subject'] == c.subject &&
            d['level'] == c.level);
        final course =
            (doc['blocks'] as List).map((b) => jsonEncode(b)).join(' ');
        for (final notion in _notions[title]!) {
          expect(course.toLowerCase(), contains(notion.toLowerCase()),
              reason: 'cours $title');
          expect(capsule, contains(notion.toLowerCase()),
              reason: 'capsule ${c.id}');
        }
        final widget = capsuleForLesson(doc);
        expect((widget as CapsuleView).capsule.id, c.id);
        expect(capsuleForLesson({...doc, 'subject': 'Français'}), isNull);
        expect(capsuleForLesson({...doc, 'title': '$title.'}), isNull);
        final other = doc['level'] == 'BAC' ? 'BEPC' : 'BAC';
        expect(capsuleForLesson({...doc, 'level': other}), isNull);
      }
    }
    expect(lessons.where((d) => capsuleForLesson(d) != null),
        hasLength(linked.length));
    expect(capsuleForLesson(const {}), isNull);
  });

  for (final c in capsules) {
    testWidgets('Capsule ${c.id} lisible à 320 px avec un texte agrandi',
        (t) async {
      final semantics = t.ensureSemantics();
      screen(t, 320, 568);
      await t.pumpWidget(page(alone(c), still: true, scale: 1.6));
      expect(find.text(c.captions[0]), findsOneWidget);
      expect(find.bySemanticsLabel(c.scene), findsOneWidget);
      for (int i = 0; i < 4; i++) {
        expect(find.text(c.captions[i]), findsOneWidget);
        expect(find.text(c.measure(i == 3 ? 4 : i + 1 - 1e-6)), findsOneWidget);
        await t.ensureVisible(find.byType(FilledButton));
        await t.tap(find.byType(FilledButton));
        await t.pumpAndSettle();
        final still = t.widget<Slider>(find.byType(Slider)).value;
        await t.pump(const Duration(seconds: 3));
        expect(t.widget<Slider>(find.byType(Slider)).value, still);
        expect(t.takeException(), isNull);
      }
      // Après la quatrième étape, on revient à la première.
      expect(find.text(c.captions[0]), findsOneWidget);
      semantics.dispose();
    });
  }

  testWidgets('Lecture, pause, curseur et étapes', (t) async {
    screen(t, 375, 812);
    final c = capsuleById('ohm')!;
    await t.pumpWidget(page(alone(c)));
    await t.tap(find.text('Lire'));
    await t.pump();
    await t.pump(Duration(milliseconds: c.seconds * 1000 * 3 ~/ 8));
    expect(find.textContaining('Étape 2 sur 4'), findsOneWidget);
    await t.tap(find.text('Pause'));
    await t.pumpAndSettle();
    final held = t.widget<Slider>(find.byType(Slider)).value;
    expect(held, closeTo(3 / 8, .01));
    await t.tap(find.byTooltip('Étape suivante'));
    await t.pumpAndSettle();
    expect(t.widget<Slider>(find.byType(Slider)).value, .5);
    await t.tap(find.byTooltip('Étape précédente'));
    await t.pumpAndSettle();
    expect(find.text(c.captions[1]), findsOneWidget);
    t.widget<Slider>(find.byType(Slider)).onChanged!(1);
    await t.pumpAndSettle();
    expect(find.text('Rejouer'), findsOneWidget);
    expect(find.text(c.measure(4)), findsOneWidget);
    for (final tip in ['Étape précédente', 'Étape suivante']) {
      final size = t.getSize(find.byTooltip(tip));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('Un onglet masqué ou une mise en veille arrête la lecture',
      (t) async {
    screen(t, 375, 812);
    final c = capsuleById('ressort')!;
    Widget tabs(int index, {bool still = false}) => page(
        Scaffold(
            body: IndexedStack(index: index, children: [
          SingleChildScrollView(child: CapsuleView(c)),
          const Text('Autre onglet')
        ])),
        still: still);
    double value() =>
        t.widget<Slider>(find.byType(Slider, skipOffstage: false)).value;
    Future<void> start() async {
      await t.tap(find.text('Lire'));
      await t.pump();
      await t.pump(const Duration(seconds: 2));
      expect(t.hasRunningAnimations, isTrue);
    }

    await t.pumpWidget(tabs(0));
    await start();
    await t.pumpWidget(tabs(1));
    await t.pump();
    final hidden = value();
    await t.pump(const Duration(seconds: 5));
    expect(t.hasRunningAnimations, isFalse);
    expect(value(), hidden);
    await t.pumpWidget(tabs(0));
    await t.pump(const Duration(seconds: 1));
    expect(value(), hidden);
    expect(find.text('Lire'), findsOneWidget);

    await start();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await t.pumpAndSettle();
    expect(find.text('Lire'), findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();

    await start();
    await t.pumpWidget(tabs(0, still: true));
    await t.pumpAndSettle();
    expect(find.text('Pas à pas'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('La galerie filtre par niveau et par matière', (t) async {
    screen(t, 375, 812);
    await t.pumpWidget(page(const OfflineAnimations(), still: true));
    expect(find.text('${capsules.length} capsules hors ligne'), findsOneWidget);
    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }

    Finder chip(String s) => find.widgetWithText(ChoiceChip, s);
    await tap(chip('BEPC'));
    expect(find.text('Tir'), findsNothing);
    expect(find.text('Le vol d’une balle'), findsNothing);
    expect(find.text('Pythagore'), findsOneWidget);
    await tap(chip('Histoire'));
    expect(find.text('1 capsule hors ligne'), findsOneWidget);
    expect(find.text('Vers l’indépendance ivoirienne'), findsOneWidget);
    // Aucune capsule d’histoire en BAC, le filtre de matière est levé.
    await tap(chip('BAC'));
    expect(chip('Histoire'), findsNothing);
    expect(
        find.text(
            '${capsules.where((c) => c.level == 'BAC').length} capsules hors ligne'),
        findsOneWidget);
    await tap(chip('SVT'));
    await tap(find.text('Méiose'));
    expect(find.text('La méiose sépare les allèles'), findsOneWidget);
  });

  for (final (width, height, scale) in [
    (320.0, 568.0, 1.6),
    (375.0, 812.0, 1.0),
    (1280.0, 800.0, 1.0)
  ]) {
    testWidgets('Page Animations à $width px, texte × $scale', (t) async {
      screen(t, width, height);
      final semantics = t.ensureSemantics();
      await t.pumpWidget(
          page(const OfflineAnimations(), still: true, scale: scale));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.bySemanticsLabel('Le vol d’une balle, BAC, Physique-Chimie'),
          findsOneWidget);
      await t.scrollUntilVisible(find.text('Laboratoire 3D'), 250,
          scrollable: find
              .byWidgetPredicate((w) =>
                  w is Scrollable && w.axisDirection == AxisDirection.down)
              .first);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.tap(find.text('Laboratoire 3D'));
      await t.pumpAndSettle();
      expect(find.byType(Lab3D), findsOneWidget);
      semantics.dispose();
    });
  }
}
