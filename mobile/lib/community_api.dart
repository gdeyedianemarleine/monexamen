import 'dart:convert';
import 'api_config.dart' show offline;
import 'package:http/http.dart' as http;

/// Talks only to the configured application server. Credentials are passed per
/// request, never written to the local community store or placed in a URL.
class LessonGateway {
  final Uri uri;
  LessonGateway(this.uri);

  Future<Map<String, dynamic>> request(String key,
      [Map<String, dynamic>? body]) async {
    if (offline)
      throw const LessonFailure(
          0, 'Les échanges en ligne sont désactivés dans cette édition.');
    if (key.isEmpty || !RegExp(r'^[!-~]+$').hasMatch(key)) {
      throw const LessonFailure(401, 'Clé absente ou invalide.');
    }
    if (uri.scheme != 'https' &&
        !(uri.scheme == 'http' &&
            ['127.0.0.1', 'localhost', '::1'].contains(uri.host))) {
      throw const LessonFailure(0, 'Utilisez HTTPS ou le serveur local.');
    }
    final client = http.Client();
    try {
      final request = http.Request(body == null ? 'GET' : 'POST', uri)
        ..followRedirects = false
        ..headers['Authorization'] = 'Bearer $key';
      if (body != null) {
        request.headers['Content-Type'] = 'application/json; charset=utf-8';
        request.bodyBytes = utf8.encode(jsonEncode(body));
      }
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 12));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200) {
        throw LessonFailure(
            response.statusCode, data is String ? data : 'Requête refusée.');
      }
      if (data is! Map<String, dynamic>) throw const FormatException();
      return data;
    } on LessonFailure {
      rethrow;
    } catch (_) {
      throw const LessonFailure(0,
          'Connexion interrompue ou réponse illisible. Actualisez la liste avant tout nouvel envoi.');
    } finally {
      client.close();
    }
  }

  Future<Map<String, dynamic>> change(
          String key, String action, Map<String, dynamic> row,
          {String note = ''}) =>
      request(key, {
        'id': row['id'] ?? '',
        'revision': row['revision'] ?? 0,
        'action': action,
        'content': row['content'],
        'note': note,
      });
}

class LessonFailure implements Exception {
  final int status;
  final String message;
  const LessonFailure(this.status, this.message);
  @override
  String toString() => message;
}
