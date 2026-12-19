import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/learning_live_media.dart';
import 'package:mission_reader/paper_link_stub.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const voice = MethodChannel('ci.missionbepcbac/summary');
  const documents = MethodChannel('ci.missionbepcbac/documents');
  final mobile =
      TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS});
  Widget page(Widget child) => MaterialApp(home: Scaffold(body: child));
  tearDown(() {
    messenger.setMockMethodCallHandler(voice, null);
    messenger.setMockMethodCallHandler(documents, null);
  });

  testWidgets(
      'Les synthèses restent muettes avant une action et s’arrêtent en quittant la page',
      (t) async {
    final calls = <MethodCall>[];
    final reading = Completer<bool>();
    messenger.setMockMethodCallHandler(voice, (call) async {
      calls.add(call);
      if (call.method == 'speak') return reading.future;
      return true;
    });
    await t.pumpWidget(page(Column(children: [
      const Text('Note personnelle'),
      spokenSummary('Résumé pédagogique'),
    ])));
    expect(calls, isEmpty);
    await t.tap(find.text('Écouter localement'));
    await t.pump();
    expect(calls.single.arguments, 'Résumé pédagogique');
    expect(find.text('Arrêter'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    expect(calls.map((c) => c.method), ['speak', 'stop']);
    expect(calls.last.arguments, isNull);
    reading.complete(false);
    await t.pump();
    expect(t.takeException(), isNull);
  }, variant: mobile);

  testWidgets(
      'Une seconde lecture interrompt la précédente et ignore sa réponse tardive',
      (t) async {
    final pending = <Completer<bool>>[];
    final events = <String>[];
    messenger.setMockMethodCallHandler(voice, (call) async {
      events.add(call.method);
      if (call.method == 'stop') return true;
      pending.add(Completer<bool>());
      return pending.last.future;
    });
    await t.pumpWidget(
        page(Column(children: [spokenSummary('A'), spokenSummary('B')])));
    await t.tap(find.text('Écouter localement').first);
    await t.pump();
    await t.tap(find.text('Écouter localement'));
    await t.pump();
    expect(events, ['speak', 'stop', 'speak']);
    pending.first.complete(false);
    await t.pump();
    expect(find.text('Arrêter'), findsOneWidget);
    expect(find.textContaining('Lecture indisponible'), findsNothing);
    await t.tap(find.text('Arrêter'));
    await t.pump();
    expect(events.last, 'stop');
    pending.last.complete(true);
    await t.pump();
    expect(find.text('Écouter localement'), findsNWidgets(2));
  }, variant: mobile);

  testWidgets('Une voix absente laisse le résumé accessible', (t) async {
    messenger.setMockMethodCallHandler(voice, (call) async => false);
    await t.pumpWidget(page(spokenSummary('Une règle à retenir.')));
    await t.tap(find.text('Écouter localement'));
    await t.pumpAndSettle();
    expect(find.textContaining('Lecture indisponible'), findsOneWidget);
    expect(find.text('Une règle à retenir.'), findsOneWidget);
    expect(find.text('Écouter localement'), findsOneWidget);
  }, variant: mobile);

  testWidgets('Seules les trois vidéos prévues sont transmises au système',
      (t) async {
    final links = <String>[];
    messenger.setMockMethodCallHandler(documents, (call) async {
      expect(call.method, 'open');
      links.add(call.arguments as String);
      return true;
    });
    const base = 'https://monexamen.vercel.app/media/';
    for (final name in ['tir', 'tangente', 'proportion']) {
      final url = '$base$name.mp4';
      await t.pumpWidget(page(mediaPlayer(Uri.parse(url), true)));
      await t.tap(find.text('Ouvrir le film'));
      await t.pump();
      expect(links.last, url);
    }
    for (final url in [
      '${base}autre.mp4',
      '${base}tir.mp4?data=1',
      '${base}tir.mp4#x',
      'https://dpfc-ci.net/media/tir.mp4',
      'http://monexamen.vercel.app/media/tir.mp4'
    ]) {
      final uri = Uri.parse(url);
      await t.pumpWidget(page(mediaPlayer(uri, true)));
      expect(find.text('Ouvrir le film'), findsNothing);
      expect(await openPaper(uri), isFalse);
    }
    expect(links, hasLength(3));
  }, variant: mobile);

  testWidgets(
      'Une lecture terminée libère le bouton et une mise en veille arrête la suivante',
      (t) async {
    final pending = Completer<bool>();
    final events = <String>[];
    messenger.setMockMethodCallHandler(voice, (call) async {
      events.add(call.method);
      if (events.length == 2) return pending.future;
      return true;
    });
    await t.pumpWidget(page(spokenSummary('Leçon libre')));
    await t.tap(find.text('Écouter localement'));
    await t.pumpAndSettle();
    expect(find.text('Écouter localement'), findsOneWidget);
    await t.tap(find.text('Écouter localement'));
    await t.pump();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await t.pump();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    pending.complete(true);
    await t.pump();
    expect(events, ['speak', 'speak', 'stop']);
    expect(find.text('Arrêter'), findsNothing);
  }, variant: mobile);
}
