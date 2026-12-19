import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/speech.dart';
import 'package:mission_reader/speech_field.dart';

class _Capture implements SpeechCapture {
  @override
  String? unavailable;
  int starts = 0, aborts = 0;
  late ValueChanged<String> feed;
  late ValueChanged<String?> finish;
  @override
  void start(
      {required VoidCallback ready,
      required ValueChanged<String> transcript,
      required ValueChanged<String?> finished}) {
    starts++;
    feed = transcript;
    finish = finished;
    ready();
  }

  @override
  void abort() {
    aborts++;
  }
}

void main() {
  late _Capture mic;
  String? received;
  final button = find.text('Dicter en français • 1 min');
  final field = find.byType(TextField);
  final confirm = find.text('Confirmer la transcription');
  Future<void> open(WidgetTester t, {bool enabled = true}) async {
    mic = _Capture();
    received = null;
    if (!enabled) mic.unavailable = 'Micro indisponible.';
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child:
                    SpeechField(capture: mic, confirm: (v) => received = v)))));
  }

  Future<void> begin(WidgetTester t) async {
    await t.tap(find.byType(Checkbox));
    await t.pump();
    await t.tap(button);
    await t.pump();
  }

  testWidgets(
      'Consentement, hypothèse corrigée, arrêt, relecture et transmission explicite',
      (t) async {
    await open(t);
    await t.tap(button);
    expect(mic.starts, 0);
    await t.enterText(field, 'Comment');
    await begin(t);
    expect(mic.starts, 1);
    expect(t.widget<TextField>(field).readOnly, isTrue);
    mic.feed('trouver');
    mic.feed('résoudre cette équation');
    await t.pump();
    expect(find.text('Comment résoudre cette équation'), findsOneWidget);
    await t.tap(confirm);
    expect(received, isNull);
    await t.tap(find.text('Arrêter la dictée'));
    await t.pump();
    expect(mic.aborts, 1);
    mic.feed('réponse tardive');
    await t.pump();
    expect(find.text('Comment résoudre cette équation'), findsOneWidget);
    expect(t.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
    await t.enterText(field, 'Comment résoudre cette équation ?');
    await t.tap(confirm);
    expect(received, 'Comment résoudre cette équation ?');
  });
  testWidgets('Refus et fin de session sans perte de saisie', (t) async {
    await open(t);
    await t.enterText(field, 'Brouillon');
    await begin(t);
    mic.finish('Autorisation refusée');
    await t.pump();
    expect(find.text('Autorisation refusée'), findsOneWidget);
    expect(find.text('Brouillon'), findsOneWidget);
    await begin(t);
    mic.feed('suite');
    mic.finish(null);
    await t.pump();
    expect(find.text('Brouillon suite'), findsOneWidget);
    expect(t.widget<TextField>(field).readOnly, isFalse);
  });
  testWidgets('Micro désactivé sur plateforme sans API, saisie utilisable',
      (t) async {
    await open(t, enabled: false);
    expect(find.text('Micro indisponible.'), findsOneWidget);
    expect(find.byType(Checkbox), findsNothing);
    await t.tap(button);
    expect(mic.starts, 0);
    await t.enterText(field, 'La tension');
    await t.pump();
    await t.tap(confirm);
    expect(received, 'La tension');
  });
  testWidgets(
      'Limite, mise en arrière-plan et fermeture interrompent la reconnaissance',
      (t) async {
    await open(t);
    await begin(t);
    await t.pump(const Duration(seconds: 61));
    expect(mic.aborts, 1);
    await begin(t);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(mic.aborts, 2);
    await begin(t);
    await t.pumpWidget(const SizedBox.shrink());
    mic.feed('ignoré');
    expect(mic.aborts, 3);
    expect(t.takeException(), isNull);
  });
  testWidgets('Couvrir E057 libère immédiatement le microphone', (t) async {
    await open(t);
    await begin(t);
    final nav = Navigator.of(t.element(field));
    nav.push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Autre page'))));
    await t.pumpAndSettle();
    expect(mic.aborts, 1);
    nav.pop();
    await t.pumpAndSettle();
    expect(find.byType(Checkbox), findsOneWidget);
  });
}
