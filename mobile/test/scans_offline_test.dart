// flutter test --dart-define=MISSION_OFFLINE=true test/scans_offline_test.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:mission_reader/api_config.dart' show offline;
import 'package:mission_reader/document_reader.dart';
import 'package:mission_reader/paper_feed.dart';

const url = 'https://dpfc-ci.net/programme.pdf';
final docId = 'd' * 64;
final jpeg = base64Decode(
    '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAMCAgICAgMCAgIDAwMDBAYEBAQEBAgGBgUGCQgKCgkICQkKDA8MCgsOCwkJDRENDg8QEBEQCgwSExIQEw8QEBD/wAALCAABAAEBAREA/8QAFAABAAAAAAAAAAAAAAAAAAAACf/EABQQAQAAAAAAAAAAAAAAAAAAAAD/2gAIAQEAAD8AVN//2Q==');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (!offline) {
    test('Le catalogue complémentaire contient les épreuves G1 et G2',
        () async {
      final rows =
          jsonDecode(await rootBundle.loadString('assets/annales_g.json'))
              as List;
      expect(rows, hasLength(17));
      expect(rows.map((r) => r['series']).toSet(), {'G1', 'G2'});
    });
    return;
  }
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final reads = <String>[];
  final blocked = MockClient((request) async => fail('Accès HTTP inattendu'));
  test('Lecture locale du fichier des annales livré dans Flutter', () async {
    final rows = await loadPaperFeed(client: blocked);
    expect(rows, hasLength(272 + 17));
    expect(rows.where((r) => r['kind'] == 'annale'), hasLength(231 + 17));
    expect(rows.where((r) => r['series'] == 'G1' && r['year'] == '2026'),
        hasLength(2));
    expect(rows.where((r) => r['series'] == 'G2' && r['year'] == '2026'),
        hasLength(2));
    expect(rows.where((r) => r['corrections']?.isNotEmpty == true), isNotEmpty);
  });

  group('Édition avec scans', () {
    setUp(() {
      reads.clear();
      messenger.setMockMessageHandler('flutter/assets', (message) async {
        final key = utf8.decode(Uint8List.sublistView(message!));
        reads.add(key);
        ByteData json(Object data) =>
            ByteData.sublistView(utf8.encode(jsonEncode(data)));
        if (key == 'assets/scans/index.json') {
          return json({
            url: {'id': docId, 'pages': 3}
          });
        }
        if (key == 'assets/scans/classes.json') {
          return json([
            {
              'title': 'Devoir de physique',
              'subject': 'Physique-Chimie',
              'kind': 'Devoir',
              'level': 'BEPC',
              'series': [],
              'id': docId,
              'pages': 3
            }
          ]);
        }
        if (key == 'assets/scans/$docId/1.jpg' ||
            key == 'assets/scans/$docId/2.jpg') {
          return ByteData.sublistView(jpeg);
        }
        return null;
      });
    });
    tearDown(() => messenger.setMockMessageHandler('flutter/assets', null));

    test('Index autonome, plage des pages et absence de repli HTTP', () async {
      final index = await fetchDocumentIndex(client: blocked);
      final classes = await fetchClassDocuments(client: blocked);
      final ref = index.resolve('$url#page=2')!;
      expect(ref.start, 2);
      expect(
          await fetchDocumentPage(classes.single.document, 1, client: blocked),
          jpeg);
      expect(await fetchDocumentPage(ref, 2, client: blocked), jpeg);
      await expectLater(
          fetchDocumentPage(ref, 4, client: blocked), throwsRangeError);
      await expectLater(
          fetchDocumentPage(ref, 3, client: blocked), throwsFlutterError);
      expect(reads, [
        'assets/scans/index.json',
        'assets/scans/classes.json',
        for (var i = 1; i <= 3; i++) 'assets/scans/$docId/$i.jpg'
      ]);
    });

    testWidgets('Annale, page demandée et référence sans scan', (t) async {
      await t.pumpWidget(const MaterialApp(
          home: Scaffold(
              body: Column(children: [
        DocumentButton(source: '$url#page=2', title: 'Sujet'),
        DocumentButton(source: 'https://dpfc-ci.net/autre.pdf', title: 'Autre'),
      ]))));
      await t.pumpAndSettle();
      expect(find.textContaining('Référence seule'), findsOneWidget);
      expect(reads.where((p) => p.endsWith('index.json')), hasLength(1));
      expect(reads, isNot(contains('assets/documents.json')));
      expect(reads.where((p) => p.endsWith('.jpg')), isEmpty);
      await t.tap(find.text('Lire le document'));
      await t.pumpAndSettle();
      expect(find.text('Page 2 / 3'), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await t.tap(find.byTooltip('Page suivante'));
      await t.pumpAndSettle();
      expect(
          find.textContaining(
              'Page 3 indisponible dans cette édition hors ligne'),
          findsOneWidget);
      expect(find.textContaining('connexion'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('Bibliothèque de classe, navigation et zoom sans Internet',
        (t) async {
      await t.pumpWidget(const MaterialApp(
          home: ClassDocumentsPage(exam: 'BEPC', series: '')));
      await t.pumpAndSettle();
      await t.tap(find.text('Devoir de physique'));
      await t.pumpAndSettle();
      expect(find.text('Page 1 / 3'), findsOneWidget);
      await t.tap(find.byTooltip('Agrandir'));
      await t.pumpAndSettle();
      expect(find.text('150 %'), findsOneWidget);
      await t.tap(find.byTooltip('Page suivante'));
      await t.pumpAndSettle();
      expect(find.text('Page 2 / 3'), findsOneWidget);
      expect(reads.where((p) => p.endsWith('.jpg')),
          ['assets/scans/$docId/1.jpg', 'assets/scans/$docId/2.jpg']);
      expect(t.takeException(), isNull);
    });
  });
}
