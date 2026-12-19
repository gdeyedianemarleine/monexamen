import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/curriculum.dart';
import 'package:mission_reader/paper_link_stub.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('ci.missionbepcbac/documents');
  const source = 'https://dpfc-ci.net/dpfc/Extrait%20A.pdf#page=13';

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('Les documents et leurs corrigés sont autorisés avec leur pagination',
      () {
    final papers = jsonDecode(File('assets/epreuves.json').readAsStringSync());
    final release =
        jsonDecode(File('../content/release.json').readAsStringSync());
    for (final row in release.values) {
      for (final url in row['ref']['urls']) {
        expect(isPaperUri(Uri.parse(url)), isTrue, reason: url);
      }
    }
    for (final paper in papers) {
      for (final doc in [paper, ...?paper['corrections']]) {
        final link =
            Uri.parse(doc['url']).replace(fragment: 'page=${doc["page"]}');
        expect(isPaperUri(link), isTrue, reason: link.toString());
      }
    }
  });

  test('Seuls les documents HTTPS autorisés atteignent le canal', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    for (final os in [TargetPlatform.android, TargetPlatform.iOS]) {
      debugDefaultTargetPlatformOverride = os;
      expect(await openPaper(Uri.parse(source)), isTrue);
      expect(calls.last.method, 'open');
      expect(calls.last.arguments, source);
      for (final url in [
        'http://dpfc-ci.net/cours.pdf',
        'https://dpfc-ci.net.evil.test/cours.pdf',
        'https://example.org@dpfc-ci.net/cours.pdf',
        'https://dpfc-ci.net:8443/cours.pdf',
        'https://dpfc-ci.net/redirect.pdf?dest=example.org',
        'https://dpfc-ci.net/cours.pdf#page=0',
        'https://dpfc-ci.net/app.apk',
        'https://pay.geniuspay.ci/payment.pdf',
        'file:///tmp/cours.pdf',
      ]) {
        expect(await openPaper(Uri.parse(url)), isFalse, reason: url);
      }
    }
    expect(calls, hasLength(2));
    expect(() => openWebCheckout(Uri.parse(source)), throwsUnsupportedError);
  });

  testWidgets('La copie reste disponible si le navigateur est absent',
      (t) async {
    messenger.setMockMethodCallHandler(channel, (call) async => false);
    await t.pumpWidget(
        const MaterialApp(home: Scaffold(body: SourceLink(source))));
    await t.tap(find.text('Ouvrir'));
    await t.pumpAndSettle();
    expect(find.textContaining('Ouverture impossible'), findsOneWidget);
    expect(find.text('Copier le lien du PDF'), findsOneWidget);
  },
      variant:
          TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));
}
