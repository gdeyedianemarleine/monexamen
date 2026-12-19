import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/curriculum.dart';
import 'package:mission_reader/document_reader.dart';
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
      () async {
    final index = await DocumentIndex.parse(
        File('assets/documents.json').readAsStringSync());
    final papers = jsonDecode(File('assets/epreuves.json').readAsStringSync());
    final release =
        jsonDecode(File('../content/release.json').readAsStringSync());
    for (final row in release.values) {
      for (final url in row['ref']['urls']) {
        expect(isPaperUri(Uri.parse(url)), isTrue, reason: url);
        expect(index.resolve(url), isNotNull,
            reason: 'Référence DPFC introuvable');
      }
    }
    for (final paper in papers) {
      for (final doc in [paper, ...?paper['corrections']]) {
        final link =
            Uri.parse(doc['url']).replace(fragment: 'page=${doc["page"]}');
        expect(isPaperUri(link), isTrue, reason: link.toString());
        final ref = index.resolve(link.toString());
        expect(ref, isNotNull, reason: 'Document absent ou page hors limites');
        expect(ref!.start, doc['page']);
        if (doc['end'] != null)
          expect(ref.pages, greaterThanOrEqualTo(doc['end'] as int));
      }
    }
  });

  test('Aucun document ne passe par le canal externe', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    for (final os in [TargetPlatform.android, TargetPlatform.iOS]) {
      debugDefaultTargetPlatformOverride = os;
      expect(await openPaper(Uri.parse(source)), isFalse);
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
        expect(isPaperUri(Uri.parse(url)), isFalse, reason: url);
        expect(await openPaper(Uri.parse(url)), isFalse, reason: url);
      }
    }
    expect(calls, isEmpty);
    expect(() => openWebCheckout(Uri.parse(source)), throwsUnsupportedError);
  });

  testWidgets('Une référence absente ne propose ni adresse ni navigateur',
      (t) async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    await t.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: SourceLink('https://example.org/source.pdf#page=13'))));
    await t.pumpAndSettle();
    expect(find.textContaining('Page 13'), findsOneWidget);
    expect(find.textContaining('Document indisponible'), findsOneWidget);
    expect(find.textContaining('https:'), findsNothing);
    expect(find.byType(SelectableText), findsNothing);
    expect(find.byIcon(Icons.open_in_new), findsNothing);
    expect(calls, isEmpty);
  },
      variant:
          TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));
}
