import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/lab3d.dart';
import 'package:mission_reader/lab3d_model.dart';
import 'package:mission_reader/lab3d_assistant.dart';
import 'package:mission_reader/lab3d_painter.dart';

void main() {
  test('Portée, symétrie, vol et défis des trois expériences', () {
    final tir = LabPhysics(LabScene.projectile, 18, 33);
    expect(tir.range,
        closeTo(LabPhysics(LabScene.projectile, 18, 57).range, 1e-8));
    expect(tir.at(0.5).y, closeTo(tir.peak, 1e-9));
    expect(tir.at(1).y, 0);
    expect(tir.at(1).x, closeTo(18 * math.cos(tir.angle) * tir.period, 1e-9));
    expect(tir.solved, isTrue);
    expect(LabPhysics(LabScene.orbit, 800).solved, isTrue);
    expect(LabPhysics(LabScene.pendulum, 1, 10).solved, isTrue);
  });
  test('Pendule non linéaire et orbite dans le plan incliné', () {
    final pendulum = LabPhysics(LabScene.pendulum, 1.5, 70);
    expect(pendulum.period, greaterThan(2 * math.pi * math.sqrt(1.5 / 9.81)));
    expect(pendulum.at(0.25).x, closeTo(0, 1e-6));
    expect(pendulum.at(0.5).x, closeTo(-pendulum.at(0).x, 1e-6));
    final orbit = LabPhysics(LabScene.orbit, 800, 70);
    for (int i = 0; i <= 30; i++) {
      expect(pendulum.at(i / 30).norm, closeTo(1.5, 1e-9));
      expect(orbit.at(i / 30).norm, closeTo(7171, 1e-8));
    }
    expect(orbit.period,
        closeTo(LabPhysics(LabScene.orbit, 800, 10).period, 1e-8));
    expect(orbit.at(0.25).y, closeTo(7171 * math.sin(orbit.angle), 1e-8));
  });
  test('Perspective, rotation et réduction par la distance', () {
    final lens = LabPerspective(const Size(400, 350), 0, 0, 1);
    expect(lens.scale(const LabPoint(1, 0, 1)),
        greaterThan(lens.scale(const LabPoint(1, 0, -1))));
    expect(lens.project(const LabPoint(0, 0, 0)), const Offset(200, 175));
    final rotated = LabPerspective(lens.size, math.pi / 2, 0, 1);
    expect(rotated.project(const LabPoint(1, 0, 0)).dx, closeTo(200, 1e-8));
  });
  test('Intentions françaises et bornes', () {
    final n = LabAssistant.instance;
    for (final pair in {
      'Vitesse 18 m/s': LabIntent.speed,
      'longueur 1,25 m': LabIntent.length,
      'angle 33°': LabIntent.angle,
      'Altitude 800 km': LabIntent.altitude,
      'explique la formule': LabIntent.explain,
      'montre le satellite': LabIntent.orbit,
      'un indice': LabIntent.hint,
      'démarre': LabIntent.play,
      'arrête': LabIntent.stop,
      'ralentis': LabIntent.slow,
      'pendule': LabIntent.pendulum,
      'javascript:alert(1);': LabIntent.unknown,
      'fromage': LabIntent.unknown
    }.entries) {
      expect(n.classify(pair.key), pair.value, reason: pair.key);
    }
    final p = LabPhysics(LabScene.projectile);
    expect(n.adjust(LabIntent.length, 'longueur 1,25 m', p).$1!.a, 1.25);
    expect(n.adjust(LabIntent.speed, 'vitesse 10 et 20', p).$1, isNull);
    expect(n.adjust(LabIntent.speed, 'vitesse -20', p).$1, isNull);
    expect(n.adjust(LabIntent.altitude, 'altitude 800 m', p).$1, isNull);
  });
  testWidgets('Scènes, rotation, commande locale et arrêt', (t) async {
    t.view.physicalSize = const Size(1080, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t
        .pumpWidget(const MaterialApp(home: Lab3D(initialModel: 'pendulum')));
    await t.pumpAndSettle();
    expect(find.text('Longueur'), findsOneWidget);
    await t.tap(find.text('Lancer'));
    await t.pump(const Duration(milliseconds: 250));
    await t.tap(find.text('Pause'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Rotation à droite'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Altitude 800 km');
    await t.tap(find.byTooltip('Envoyer la commande'));
    await t.pumpAndSettle();
    expect(find.text('Défi réussi !'), findsOneWidget);
    await t.tap(find.text('Tir'));
    await t.pumpAndSettle();
    expect(find.text('Portée'), findsOneWidget);
    t.view.physicalSize = const Size(320, 720);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
