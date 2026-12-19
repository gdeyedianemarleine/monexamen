import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/document_reader.dart';

const source = 'https://dpfc-ci.net/Programme%20national.pdf';
const second = 'https://ecole-ci.org/nouveau.pdf';
const catalog = {
  source: {'id': 'abc_123', 'pages': 4}
};
final sample = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=');

class _Bundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    expect(key, 'assets/documents.json');
    return ByteData.sublistView(utf8.encode(jsonEncode(catalog)));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DocumentIndex index;
  setUp(() async {
    index = await DocumentIndex.parse(jsonEncode(catalog));
  });

  test('Résolution locale, bornes de page et identifiants invalides', () {
    expect(index.resolve(source)!.start, 1);
    expect(index.resolve('$source#page=3')!.pageUri(3).toString(),
        'https://monexamen.vercel.app/documents/abc_123/3.jpg');
    expect(() => index.resolve(source)!.pageUri(5), throwsRangeError);
    for (final s in ['#page=0', '#page=-1', '#page=5', '#x', '?token=secret']) {
      expect(index.resolve('$source$s'), isNull);
    }
  });
  test('Aucun chemin fourni par les métadonnées ne peut sortir du répertoire',
      () async {
    for (final id in ['..', 'a/b', 'evil.com', '%2e', '?token=', '']) {
      final bad = await DocumentIndex.parse(jsonEncode({
        source: {'id': id, 'pages': 2}
      }));
      expect(bad.resolve(source), isNull);
    }
  });
  test(
      'Le nouvel index public est chargé une seule fois pour les références absentes',
      () async {
    final local = _Bundle();
    var hits = 0;
    final client = MockClient((req) async {
      expect(req.url.toString(),
          'https://monexamen.vercel.app/documents/index.json');
      expect(req.headers.containsKey('Authorization'), isFalse);
      expect(req.followRedirects, isFalse);
      hits++;
      return http.Response(
          jsonEncode({
            second: {'id': 'new', 'pages': 7}
          }),
          200);
    });
    final lookup =
        DocumentLookup(fetch: () => fetchDocumentIndex(client: client));
    expect((await lookup.resolve(source, local))!.pages, 4);
    expect(await lookup.resolve('https://example.org/a.pdf', local), isNull);
    expect(hits, 0);
    final pages = await Future.wait([
      lookup.resolve('$second#page=4', local),
      lookup.resolve(second, local),
      lookup.resolve('https://dpfc-ci.net/inconnu.pdf', local)
    ]);
    expect(hits, 1);
    expect(pages[0]!.start, 4);
    expect(pages[1]!.start, 1);
    expect(pages[2], isNull);
  });
  test('Aucun jeton, aucune redirection, aucun HTML à la place du JPEG',
      () async {
    final ref = index.resolve(source)!;
    final client = MockClient((req) async {
      expect(req.headers.containsKey('Authorization'), isFalse);
      expect(req.followRedirects, isFalse);
      expect(req.url.host, 'monexamen.vercel.app');
      switch (req.url.pathSegments.last) {
        case '1.jpg':
          return http.Response.bytes([255, 216, 255, 217], 200);
        case '2.jpg':
          return http.Response('redirection', 302);
        default:
          return http.Response('<html>', 200);
      }
    });
    expect((await fetchDocumentPage(ref, 1, client: client)).length, 4);
    for (final p in [2, 3]) {
      await expectLater(
          fetchDocumentPage(ref, p, client: client), throwsFormatException);
    }
  });
  testWidgets(
      'Index présent, libellé sans adresse et consultation à la demande',
      (t) async {
    await t.pumpWidget(MaterialApp(
        home: DefaultAssetBundle(
            bundle: _Bundle(),
            child: const Scaffold(
                body: DocumentButton(
                    source: '$source#page=3', title: 'Programme')))));
    await t.pumpAndSettle();
    expect(find.text('Lire le document'), findsOneWidget);
    expect(find.textContaining('https:'), findsNothing);
    expect(find.byType(DocumentReader), findsNothing);
  });
  testWidgets('Pagination, zoom, retour depuis la mémoire et saisie de page',
      (t) async {
    t.view.physicalSize = const Size(320, 680);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final requests = <int>[];
    await t.pumpWidget(MaterialApp(
        home: DocumentReader(
            document: index.resolve('$source#page=2')!,
            title: 'Document',
            load: (doc, page) async {
              requests.add(page);
              return sample;
            })));
    await t.pumpAndSettle();
    expect(requests, [2]);
    expect(find.text('Page 2 / 4'), findsOneWidget);
    await t.tap(find.byTooltip('Agrandir'));
    await t.pumpAndSettle();
    expect(find.text('150 %'), findsOneWidget);
    await t.tap(find.byTooltip('Page suivante'));
    await t.pumpAndSettle();
    expect(requests, [2, 3]);
    expect(find.text('100 %'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await t.pumpAndSettle();
    expect(requests, [2, 3]);
    await t.tap(find.text('Page 2 / 4'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '5');
    await t.tap(find.text('Afficher'));
    await t.pumpAndSettle();
    expect(find.text('Indique un nombre de 1 à 4.'), findsOneWidget);
    await t.enterText(find.byType(TextField), '4');
    await t.tap(find.text('Afficher'));
    await t.pumpAndSettle();
    expect(requests, [2, 3, 4]);
    expect(
        t
            .widget<IconButton>(find.byWidgetPredicate(
                (w) => w is IconButton && w.tooltip == 'Page suivante'))
            .onPressed,
        isNull);
    expect(t.takeException(), isNull);
  });
  testWidgets('Échec de page, réessai et réponse tardive sans fuite d’adresse',
      (t) async {
    final slow = Completer<Uint8List>();
    int hits = 0;
    await t.pumpWidget(MaterialApp(
        home: DocumentReader(
            document: index.resolve(source)!,
            title: 'Programme',
            load: (ref, page) async {
              hits++;
              if (page == 1) return slow.future;
              if (hits == 2) throw Exception(source);
              return sample;
            })));
    await t.pump();
    await t.tap(find.byTooltip('Page suivante'));
    await t.pumpAndSettle();
    slow.complete(sample);
    await t.pumpAndSettle();
    expect(find.textContaining('Page 2 indisponible'), findsOneWidget);
    expect(find.textContaining('https:'), findsNothing);
    await t.tap(find.text('Réessayer'));
    await t.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(hits, 3);
  });
}
