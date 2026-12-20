import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'main.dart' show decodeLibrary;
import 'offline_catalog.dart' show invalidateCatalogue;
import 'series.dart';
import 'workshops.dart' show parseWorkshops;

typedef _Row = Map<String, dynamic>;
typedef BankPack = ({
  List<_Row> workshops,
  List<_Row> lessons,
  List<_Row> sources,
  Set<String> removed,
});

final bankRevision = ValueNotifier<int>(0);
BankPack? _pack;
BankPack? get bankPack => _pack;
const _channel = MethodChannel('mission/bank');
final _observer = _BankObserver();
bool _started = false;
int _request = 0;

class _BankObserver extends WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(refreshBank());
  }
}

Future<void> startBankSync() async {
  if (_started || kIsWeb || defaultTargetPlatform != TargetPlatform.android)
    return;
  _started = true;
  WidgetsBinding.instance.addObserver(_observer);
  _channel.setMethodCallHandler((call) async {
    if (call.method == 'changed') await _read();
  });
  await _resume();
}

Future<void> _resume() async {
  await _read();
  await refreshBank();
}

Future<bool> refreshBank() async {
  if (!_started) return false;
  try {
    await _channel.invokeMethod<void>('refresh');
    return true;
  } on Exception {
    return false;
  }
}

Future<void> _read() async {
  final ticket = ++_request;
  try {
    final raw = await _channel.invokeMethod<String>('read');
    if (raw == null || ticket != _request) return;
    final next = await compute(parseBankPack, raw);
    if (ticket != _request) return;
    _pack = next;
    invalidateCatalogue();
    bankRevision.value++;
  } catch (_) {
    // An incomplete download, old Android build or invalid schema must
    // never replace the last usable library.
  }
}

void _check(bool valid) {
  if (!valid) throw const FormatException('Banque incompatible.');
}

bool _text(dynamic v) => v is String && v.trim().isNotEmpty;
bool _id(dynamic v) => v is String && RegExp(r'^[0-9a-f]{24}$').hasMatch(v);
bool _lessonId(dynamic v) =>
    v is String && RegExp(r'^[0-9a-f]{32}$').hasMatch(v);
bool _scope(dynamic level, dynamic series) =>
    series is List &&
    (level == 'BEPC' && series.isEmpty ||
        level == 'BAC' &&
            series.isNotEmpty &&
            series.every(bacSeries.contains));

bool _choice(dynamic options, dynamic answer) =>
    options is List &&
    options.length >= 2 &&
    options.every(_text) &&
    answer is int &&
    answer >= 0 &&
    answer < options.length;

BankPack parseBankPack(String raw) {
  final data = jsonDecode(raw) as _Row;
  _check(data['version'] == 1);
  final workshops =
      parseWorkshops(jsonEncode(data['workshops']), fullPack: true);
  final ids = workshops.map((r) => r['id'] as String).toSet();
  final lessons = decodeLibrary(jsonEncode({'lessons': data['lessons']}));
  _check(lessons.isNotEmpty);
  for (final r in lessons) {
    final c = r['content'];
    _check(_lessonId(r['id']) &&
        ids.add(r['id']) &&
        r['version'] is int &&
        r['reserved'] != true &&
        r['order'] is int &&
        r['ref'] is Map &&
        _text(c['title']) &&
        _text(c['skill']) &&
        _text(c['subject']) &&
        (r['series'] == null
            ? const ['BAC', 'BEPC'].contains(c['level'])
            : _scope(c['level'], r['series'])));
    for (final b in c['blocks']) {
      final d = b['data'];
      _check(_text(b['id']) && b['settings'] is Map && _text(d['text']));
      if (b['type'] == 'choice') _check(_choice(d['options'], d['answer']));
      if (b['type'] == 'card' || b['type'] == 'gap') _check(_text(d['answer']));
    }
  }
  final removed = (data['removed'] as List).cast<String>().toSet();
  _check(removed.every(_id));
  final sources = (data['sources'] as List).cast<_Row>();
  final seen = <String>{};
  for (final r in sources) {
    final parts = r['sections'] as List, quiz = r['quiz'] as List;
    _check(!r.containsKey('_local') &&
        _id(r['id']) &&
        seen.add(r['id']) &&
        (r['origin'] == null || _id(r['origin'])) &&
        _scope(r['level'], r['series']) &&
        _text(r['title']) &&
        _text(r['subject']) &&
        _text(r['kind']) &&
        r['year'] is String &&
        r['related'] is List &&
        (r['related'] as List).every(_lessonId) &&
        parts.isNotEmpty &&
        r['count'] == parts.length &&
        r['questions'] == quiz.length);
    for (final part in parts) {
      _check(part is List &&
          part.length == 2 &&
          part[0] is String &&
          _text(part[1]));
    }
    for (final q in quiz) {
      _check(q is List &&
          q.length == 5 &&
          q[0] is int &&
          q[0] >= 0 &&
          q[0] < parts.length &&
          _text(q[1]) &&
          _choice(q[2], q[3]) &&
          _text(q[4]));
    }
  }
  return (
    workshops: workshops,
    lessons: lessons,
    sources: sources,
    removed: removed
  );
}
