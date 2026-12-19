part of 'community.dart';

/// Local workspace only. Credentials live in _ServerPanelState, never here.
class _LocalStore {
  static const storageKey =
      offline ? 'mission.community.offline.v1' : 'mission.community.v1';
  final values = <String, String>{};
  final records = <String, List<String>>{};
  final audit = <String>['Système · Création du journal local'];
  final spentCodes = <String>{};
  DateTime codeExpiry = DateTime.now().add(const Duration(minutes: 15));
  final expiry = <String, DateTime>{};
  final marks = <String, int>{};
  int refunded = 0;
  int requests = 0;
  SharedPreferences? _preferences;
  Future<void>? _ready;
  bool loaded = false;
  final failure = ValueNotifier<String>('');
  Future<void> load() => _ready ??= _load();

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(storageKey);
      if (raw != null) {
        final saved = decode(raw);
        values.addAll(saved.values);
        records.addAll(saved.records);
        audit
          ..clear()
          ..addAll(saved.audit);
        spentCodes.addAll(saved.spentCodes);
        codeExpiry = saved.codeExpiry;
        expiry.addAll(saved.expiry);
        marks.addAll(saved.marks);
        refunded = saved.refunded;
        requests = saved.requests;
      }
      _preferences = p;
    } catch (_) {
      failure.value =
          'Stockage local indisponible. Les changements restent en mémoire.';
    } finally {
      loaded = true;
    }
  }

  String encode() => jsonEncode({
        'schema': 1,
        'values': {
          for (final e in values.entries)
            if (!['verify', 'mfa', 'proof', 'invite', 'private']
                .contains(e.key))
              e.key: e.value
        },
        'records': records,
        'audit': audit.take(500).toList(),
        'spent': spentCodes.toList(),
        'expires': codeExpiry.toIso8601String(),
        'expiry': expiry.map((k, v) => MapEntry(k, v.toIso8601String())),
        'marks': marks,
        'refunded': refunded,
        'requests': requests,
      });

  static _LocalStore decode(String raw) {
    final data = jsonDecode(raw) as _Doc;
    if (data['schema'] != 1) throw const FormatException();
    final result = _LocalStore();
    result.values.addAll(Map<String, String>.from(data['values']));
    for (final e in (data['records'] as Map).entries) {
      result.records[e.key] = List<String>.from(e.value);
    }
    result.audit
      ..clear()
      ..addAll(List<String>.from(data['audit']));
    result.spentCodes.addAll(List<String>.from(data['spent']));
    result.codeExpiry = DateTime.parse(data['expires']);
    for (final e in (data['expiry'] as Map).entries) {
      result.expiry[e.key] = DateTime.parse(e.value);
    }
    result.marks.addAll(Map<String, int>.from(data['marks']));
    result.refunded = data['refunded'];
    result.requests = data['requests'];
    return result;
  }

  Future<void> _writes = Future.value();
  void persist() {
    final p = _preferences;
    if (p == null) return;
    final data = encode();
    _writes = _writes.then((_) async {
      try {
        if (!await p.setString(storageKey, data)) throw const FormatException();
        failure.value = '';
      } catch (_) {
        failure.value =
            'Échec de la sauvegarde locale. Vérifiez l’espace disponible.';
      }
    });
  }

  Future<bool> snapshot(int days) async {
    final p = _preferences;
    if (p == null) return false;
    try {
      return await p.setString(
          '$storageKey.backup',
          jsonEncode({
            'expires':
                DateTime.now().add(Duration(days: days)).toIso8601String(),
            'content': encode(),
          }));
    } catch (_) {
      return false;
    }
  }

  bool verifyBackup() {
    try {
      final raw = _preferences?.getString('$storageKey.backup');
      if (raw == null) return false;
      final data = jsonDecode(raw);
      if (DateTime.parse(data['expires']).isBefore(DateTime.now()))
        return false;
      final restored = decode(data['content']);
      return restored.encode() == data['content'];
    } catch (_) {
      return false;
    }
  }
}

final _demo = _LocalStore();
