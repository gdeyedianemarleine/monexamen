import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'api_config.dart' show endpoint, offline;

final account = Account();

/// Le jeton reste en mémoire. Le code de récupération n’est jamais conservé ici.
class Account extends ChangeNotifier {
  http.Client client = http.Client();
  String? _id, _alias, _session;
  String? get id => _id;
  String? get alias => _alias;
  Timer? _expiry;

  void _clear() {
    _expiry?.cancel();
    _id = _alias = _session = null;
    notifyListeners();
  }

  Uri _resource(String name) {
    if (offline)
      throw StateError(
          'Aucun service de compte dans cette édition hors ligne.');
    final uri = Uri.parse(endpoint).resolve(name);
    if (uri.scheme != 'https' &&
        !['localhost', '127.0.0.1', '::1'].contains(uri.host)) {
      throw Exception('Une connexion HTTPS est requise.');
    }
    return uri;
  }

  /// GET without a body, otherwise versioned PUT. No redirects or token export.
  Future<http.Response> progress({Map<String, dynamic>? body}) =>
      _authenticated('progress', body == null ? 'GET' : 'PUT', body);

  Future<http.Response> support({Map<String, dynamic>? body}) =>
      _authenticated('support', 'POST', body ?? {'action': 'list'});

  Future<http.Response> community({required Map<String, dynamic> body}) =>
      _authenticated('community', 'POST', body);

  Future<http.Response> labAi(Map<String, dynamic> body) =>
      _authenticated('lab-ai', 'POST', body);

  Future<http.Response> studyRequest(Map<String, dynamic> body) async {
    final response = await _authenticated('study', 'POST', body);
    if (response.statusCode == 401) _clear();
    return response;
  }

  Future<void> erase(String password) async {
    final response = await _authenticated(
        'accounts', 'POST', {'action': 'erase', 'secret': password});
    if (response.statusCode != 200 ||
        jsonDecode(utf8.decode(response.bodyBytes))['erased'] != true) {
      throw StateError('Vérifie ton mot de passe et ta connexion.');
    }
    _clear();
  }

  Future<http.Response> premium() => _authenticated('premium', 'GET', null);

  Future<http.Response> billing({Map<String, dynamic>? body}) =>
      _authenticated('billing', 'POST', body ?? {'action': 'status'});

  Future<http.Response> _authenticated(
      String resource, String method, Map<String, dynamic>? body) async {
    if (offline) throw StateError('Service indisponible hors ligne.');
    final token = _session;
    if (token == null) throw StateError('Session fermée.');
    final request = http.Request(method, _resource(resource))
      ..followRedirects = false
      ..headers['Authorization'] = 'Bearer $token'
      ..headers['Accept'] = 'application/json';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.bodyBytes = utf8.encode(jsonEncode(body));
      if (request.bodyBytes.length > 256 * 1024) throw const FormatException();
    }
    final response = await client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 15));
    if (_session != token) throw StateError('Session fermée.');
    return response;
  }

  Future<String> _request(String action, String alias, String secret,
      [String code = '']) async {
    final uri = _resource('accounts');
    final request = http.Request('POST', uri)
      ..followRedirects = false
      ..headers['Content-Type'] = 'application/json'
      ..bodyBytes = utf8.encode(jsonEncode({
        'action': action,
        'alias': alias.trim(),
        'secret': secret,
        'code': code.trim()
      }));
    if (_session != null) request.headers['Authorization'] = 'Bearer $_session';
    final response = await client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 15));
    if (action == 'logout' && response.statusCode == 200) return '';
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode != 200 || data is! Map) {
      throw Exception(
          data is String ? data : 'Service de connexion indisponible.');
    }
    final id = data['id'] as String,
        name = data['alias'] as String,
        token = data['token'] as String;
    _id = id;
    _alias = name;
    _session = token;
    _expiry?.cancel();
    _expiry = Timer(const Duration(hours: 12), _clear);
    notifyListeners();
    return data['code'] as String? ?? '';
  }

  Future<String> register(String alias, String secret) =>
      _request('register', alias, secret);
  Future<void> login(String alias, String secret) async {
    await _request('login', alias, secret);
  }

  Future<String> recover(String alias, String code, String newSecret) =>
      _request('recover', alias, newSecret, code);
  Future<void> logout() async {
    try {
      if (_session != null) await _request('logout', '', '');
    } finally {
      _clear();
    }
  }
}
