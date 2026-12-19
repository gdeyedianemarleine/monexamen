import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/paper_feed.dart';

void main() {
  const url = 'https://dpfc-ci.net/ressource.pdf';
  test('Catalogue public sans envoi de session', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/epreuves');
      expect(request.headers.containsKey('Authorization'), false);
      expect(request.followRedirects, false);
      return http.Response.bytes(
          utf8.encode(jsonEncode([
            {'url': url, 'kind': 'exemple', 'title': 'Épreuve'}
          ])),
          200);
    });
    expect((await loadPaperFeed(client: client)).single['title'], 'Épreuve');
  });
  test('Rejette source externe, correction invalide et session sans preuve',
      () async {
    for (final data in [
      [],
      [
        {'url': 'https://example.org/examen.pdf'}
      ],
      [
        {
          'url': url,
          'corrections': [
            {'url': 'file:///test.pdf'}
          ]
        }
      ],
      [
        {'url': url, 'kind': 'annale'}
      ],
      [
        {
          'url': url,
          'kind': 'annale',
          'year': '2025',
          'session': '2025',
          'evidence': 'En-tête du sujet',
          'corrections': [
            {'url': url, 'evidence': ' '}
          ]
        }
      ]
    ]) {
      final client =
          MockClient((request) async => http.Response(jsonEncode(data), 200));
      await expectLater(loadPaperFeed(client: client), throwsFormatException);
    }
  });
}
