import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'account.dart';

final study = Study();

class Study extends ChangeNotifier {
  String exam = '', series = '';
  List<Map<String, dynamic>> results = const [];
  String get label => [exam, if (series.isNotEmpty) series].join(' ');
  int _generation = 0;
  void clear() {
    _generation++;
    exam = series = '';
    results = const [];
    notifyListeners();
  }

  Future<void> load() => _send({'action': 'get'});
  Future<void> select(String exam, String series) =>
      _send({'action': 'set', 'exam': exam, 'series': series});
  Future<void> record(String kind, String subject, int score, int total) =>
      _send({
        'action': 'result',
        'kind': kind,
        'subject': subject,
        'score': score,
        'total': total
      });

  Future<void> _send(Map<String, dynamic> body) async {
    final generation = ++_generation;
    final owner = account.id;
    final response = await account.studyRequest(body);
    if (owner == null || owner != account.id || generation != _generation) {
      throw StateError('La session a changé.');
    }
    if (response.statusCode != 200)
      throw Exception('Synchronisation indisponible. Réessaie.');
    final data =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final records = (data['results'] as List).cast<Map<String, dynamic>>();
    exam = data['exam'] as String;
    series = data['series'] as String;
    results = List.unmodifiable(records);
    notifyListeners();
  }
}
