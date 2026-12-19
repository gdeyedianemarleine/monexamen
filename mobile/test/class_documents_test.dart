import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/document_reader.dart';

final hash = 'a' * 64;
Map<String, dynamic> book(String title, List<String> tracks,
        {String type = 'Cours', String subject = 'Mathématiques'}) =>
    {
      'id': hash,
      'title': title,
      'level': tracks.isEmpty ? 'BEPC' : 'BAC',
      'subject': subject,
      'kind': type,
      'series': tracks,
      'pages': 3
    };
final catalogue = [
  book('Triangles et angles', []),
  book('Conclusion littéraire', ['A']),
  book('Liaisons logiques', ['A1', 'A2'], subject: 'Français'),
  book('Équations et inégalités', ['F']),
  book('Schéma du montage', ['F1']),
  book('Électricité appliquée', ['F1', 'F2'],
      type: 'Devoir', subject: 'Génie électrique'),
];

void main() {
  final data = ClassDocument.parse(jsonEncode(catalogue));
  test('Classe et série exactes, matière, type et recherche sans accents', () {
    List<String> select(String level, String series,
            [String kind = '', String query = '']) =>
        data
            .where((d) => d.matches(level, series, kind, query))
            .map((d) => d.title)
            .toList();
    expect(select('BEPC', ''), ['Triangles et angles']);
    expect(select('BAC', 'F'), ['Équations et inégalités']);
    expect(select('BAC', 'A1'), ['Liaisons logiques']);
    expect(select('BAC', 'A'), ['Conclusion littéraire']);
    expect(select('BAC', 'F1', 'Devoir', 'genie appliquee'),
        ['Électricité appliquée']);
    expect(select('BAC', 'F2', 'Cours'), isEmpty);
    expect(select('BAC', ''), isEmpty);
    expect(data.first.document.pageUri(2).toString(),
        'https://monexamen.vercel.app/documents/$hash/2.jpg');
  });

  test('Filtre les chemins, adresses, classes et séries incorrectes', () {
    final first = catalogue.first;
    final invalid = [
      {...first, 'title': 'https://example.org/livre'},
      {...first, 'id': '../source'},
      {...first, 'pages': 0},
      {...first, 'level': 'BAC'},
      {
        ...first,
        'series': ['A']
      },
      book('Série absente', ['F14']),
    ];
    expect(ClassDocument.parse(jsonEncode([...invalid, first])), hasLength(1));
    expect(
        () => ClassDocument.parse(jsonEncode(invalid)), throwsFormatException);
    expect(ClassDocument.parse('[]'), isEmpty);
  });

  test('Catalogue public sans jeton ni redirection', () async {
    final rows = await fetchClassDocuments(client: MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.toString(),
          'https://monexamen.vercel.app/documents/classes.json');
      expect(request.followRedirects, isFalse);
      expect(request.headers.containsKey('Authorization'), isFalse);
      return http.Response.bytes(utf8.encode(jsonEncode(catalogue)), 200);
    }));
    expect(rows, hasLength(catalogue.length));
    expect(rows.last.title, 'Électricité appliquée');
  });
  testWidgets(
      'Sélection de type, recherche et changement de parcours à 320 pixels',
      (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 760);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        home: ClassDocumentsPage(
            exam: 'BAC', series: 'F1', load: () async => data)));
    await t.pumpAndSettle();
    expect(find.text('Schéma du montage'), findsOneWidget);
    expect(find.text('Équations et inégalités'), findsNothing);
    await t.tap(find.text('Tous les types'));
    await t.pumpAndSettle();
    await t.tap(find.text('Devoir').last);
    await t.pumpAndSettle();
    expect(find.text('Schéma du montage'), findsNothing);
    expect(find.text('Électricité appliquée'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'schéma');
    await t.pumpAndSettle();
    expect(find.textContaining('Aucun document'), findsOneWidget);
    await t.tap(find.byTooltip('Effacer'));
    await t.pumpAndSettle();
    await t.tap(find.text('3e · BEPC'));
    await t.pumpAndSettle();
    expect(find.text('Triangles et angles'), findsOneWidget);
    expect(find.text('Électricité appliquée'), findsNothing);
    expect(find.textContaining('https://'), findsNothing);
    expect(t.takeException(), isNull);
  });
  testWidgets('Retente un échec du catalogue sans exposer de lien', (t) async {
    var attempt = 0;
    await t.pumpWidget(MaterialApp(
        home: ClassDocumentsPage(
            exam: 'BEPC',
            series: '',
            load: () async {
              if (attempt++ == 0) throw Exception('https://example.org');
              return data;
            })));
    await t.pumpAndSettle();
    expect(find.textContaining('https://'), findsNothing);
    await t.tap(find.text('Réessayer'));
    await t.pumpAndSettle();
    expect(find.text('Triangles et angles'), findsOneWidget);
  });
}
