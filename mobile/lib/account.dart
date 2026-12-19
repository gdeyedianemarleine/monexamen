import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'api_config.dart' show endpoint;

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

  Future<String> _request(String action, String alias, String secret,
      [String code = '']) async {
    final uri = Uri.parse(endpoint).resolve('accounts');
    if (uri.scheme != 'https' &&
        !['localhost', '127.0.0.1', '::1'].contains(uri.host)) {
      throw Exception('Une connexion HTTPS est requise.');
    }
    final response = await client
        .post(uri,
            headers: {
              'Content-Type': 'application/json',
              if (_session != null) 'Authorization': 'Bearer $_session',
            },
            body: jsonEncode({
              'action': action,
              'alias': alias.trim(),
              'secret': secret,
              'code': code.trim()
            }))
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
