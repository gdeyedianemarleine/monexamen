import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'account.dart';
import 'api_config.dart' show offline, endpoint;
import 'series.dart' show bacSeries;
import 'package:shared_preferences/shared_preferences.dart';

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

  String get _key => '$endpoint/offline/study';
  Future<void> _local(Map<String, dynamic> body) async {
    final generation = _generation;
    final action = body['action'];
    try {
      final prefs = await SharedPreferences.getInstance();
      if (generation != _generation) return;
      String selected = exam, track = series;
      var records = results;
      if (action == 'get') {
        final data = jsonDecode(prefs.getString(_key) ?? '{}') as Map;
        selected = data['exam'] ?? '';
        track = data['series'] ?? '';
        records = (data['results'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .toList();
      } else if (action == 'set') {
        selected = body['exam'];
        track = body['series'];
      } else {
        records = [
          {
            'exam': exam,
            'series': series,
            'kind': body['kind'],
            'subject': body['subject'],
            'score': body['score'],
            'total': body['total'],
            'date': DateTime.now().toIso8601String()
          },
          ...results.take(199)
        ];
      }
      if (!(selected == 'BEPC' && track.isEmpty ||
          selected == 'BAC' && bacSeries.contains(track))) {
        throw const FormatException('Parcours invalide.');
      }
      // L'état change avant l'écriture : un second bilan simultané s'y ajoute.
      final before = (exam, series, results);
      final after = List<Map<String, dynamic>>.unmodifiable(records);
      exam = selected;
      series = track;
      results = after;
      if (action != 'get') {
        var saved = false;
        try {
          saved = await prefs.setString(
              _key,
              jsonEncode(
                  {'exam': selected, 'series': track, 'results': records}));
        } finally {
          if (!saved && identical(results, after)) {
            exam = before.$1;
            series = before.$2;
            results = before.$3;
          }
        }
        if (!saved) throw StateError('Enregistrement impossible.');
      }
      if (generation == _generation) notifyListeners();
    } catch (_) {
      if (action != 'get') rethrow;
      if (generation == _generation) clear();
    }
  }

  Future<void> _send(Map<String, dynamic> body) async {
    if (offline) return _local(body);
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
