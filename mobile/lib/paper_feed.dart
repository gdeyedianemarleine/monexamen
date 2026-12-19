import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'api_config.dart' show endpoint, live, offline;

const _sources = {
  'dpfc-ci.net',
  'ecole-ci.org',
  'www.fomesoutra.com',
  'fomesoutra.com'
};

void _checkLink(dynamic item) {
  if (item is! Map || item['url'] is! String) throw const FormatException();
  final uri = Uri.parse(item['url']);
  if (uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      uri.hasPort ||
      !_sources.contains(uri.host) ||
      uri.path.length <= 1) {
    throw const FormatException();
  }
}

/// Public catalogue only. No account credentials are sent.
Future<List<dynamic>> loadPaperFeed({http.Client? client}) async {
  if (!offline) return _parse(await _fetch(client));
  return [
    for (final file in ['epreuves.json', 'annales_g.json'])
      ..._parse(Uint8List.sublistView(await rootBundle.load('assets/$file'))),
  ];
}

Future<List<int>> _fetch(http.Client? client) async {
  final uri =
      Uri.parse(endpoint).resolve(live ? '/references.json' : 'epreuves');
  if (uri.scheme != 'https' &&
      !(uri.scheme == 'http' &&
          const ['localhost', '127.0.0.1', '::1'].contains(uri.host))) {
    throw const FormatException();
  }
  final transport = client ?? http.Client();
  try {
    final request = http.Request('GET', uri)..followRedirects = false;
    final res =
        await transport.send(request).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) throw const FormatException();
    final bytes = <int>[];
    await for (final chunk in res.stream.timeout(const Duration(seconds: 10))) {
      if (bytes.length + chunk.length > 4 * 1024 * 1024)
        throw const FormatException();
      bytes.addAll(chunk);
    }
    return bytes;
  } finally {
    if (client == null) transport.close();
  }
}

List<dynamic> _parse(List<int> bytes) {
  if (bytes.length > 4 * 1024 * 1024) throw const FormatException();
  final rows = jsonDecode(utf8.decode(bytes));
  if (rows is! List || rows.isEmpty) throw const FormatException();
  for (final row in rows) {
    _checkLink(row);
    bool missing(dynamic value) => value is! String || value.trim().isEmpty;
    if (row['kind'] == 'annale' &&
        (missing(row['session']) ||
            missing(row['evidence']) ||
            !RegExp(r'^(19|20)[0-9]{2}$').hasMatch(row['year'] as String)))
      throw const FormatException();
    final proposal = row['proposal'];
    if (proposal != null &&
        (row['kind'] != 'annale' ||
            proposal is! Map ||
            missing(proposal['id']) ||
            missing(proposal['text']) ||
            !(proposal['text'] as String).startsWith('## ')))
      throw const FormatException();
    for (final item in row['corrections'] ?? []) {
      _checkLink(item);
      if (row['kind'] == 'annale' && missing(item['evidence'])) {
        throw const FormatException();
      }
    }
  }
  return rows;
}
