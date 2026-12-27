part of 'student.dart';

// One namespace per opaque user id. No username, session token or
// authentication form field is used as a preferences key.
class _Session {
  final String? owner;
  final values = <String, String>{};
  final flags = <String>{};
  final days = <String>{'Lun', 'Mer', 'Sam'};
  final favorites = <String, _Visit>{};
  final history = <String, _Visit>{};
  final notes = <_Note>[];
  final agenda = <DateTime, String>{};
  final reminders = <DateTime>{};
  final quizzes = <String, List<int>>{};
  final results = <_QuizScore>[];
  final diagnostic = <int>[];
  final picks = <int>{};
  final attempts = <_Attempt>[];
  final exams = <_Exam>[];
  int hints = 0, focus = 0, cloudVersion = 0;
  String exercise = _bank.first.key;
  DateTime? started;
  final clocks = <String, DateTime>{};
  String get exam => value('exam', 'BEPC');
  String get profile => exam == 'BEPC' ? exam : 'BAC ${value('series', 'A1')}';
  String get subject => value('subject', 'Mathématiques');
  String value(String key, [String fallback = '']) => values[key] ?? fallback;
  String get name => value('alias').trim().isEmpty
      ? (account.alias ?? 'élève')
      : value('alias');
  String get storageKey =>
      owner == null ? 'student.v2.guest' : 'student.v2.user.$owner';
  String get archiveKey => '$storageKey.archive';
  bool get saveProgress => owner != null || flags.contains('rememberGuest');
  bool get current => identical(_activeSession, this) && account.id == owner;
  SharedPreferences? _prefs;
  bool ready = false, failed = false, unreadable = false;
  String? _previous;
  late final Future<void> loading = _load();
  Future<void> _writes = Future.value();
  _Session(this.owner);

  Future<void> _load() async {
    try {
      final prefs = _prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw != null) {
        try {
          final other = _Session(owner).._restore(jsonDecode(raw));
          _restore(other._snapshot());
          _previous = raw;
        } catch (_) {
          // Never replace an unreadable record with an empty one.
          unreadable = true;
        }
      }
      final pack = prefs.getString(archiveKey);
      if (pack != null) values['offline'] = pack;
    } catch (_) {
      failed = true;
    }
    ready = true;
  }

  Future<void> save() {
    if (!ready || !current || _prefs == null || unreadable) return _writes;
    final data = jsonEncode(_snapshot());
    if (data == _previous && !failed) return _writes;
    _previous = data;
    _writes = _writes.then((_) async {
      try {
        failed = !await _prefs!.setString(storageKey, data);
        // Sans mémorisation, rien de la lecture ne reste sur l’appareil.
        if (!failed && offline && !saveProgress) {
          await _prefs!.remove('$endpoint/livres');
        }
      } catch (_) {
        failed = true;
      }
    });
    return _writes;
  }

  Future<void> erase() async {
    await _writes;
    final prefs = _prefs;
    if (prefs == null) throw Exception('Effacement indisponible.');
    final prefix = owner == null ? '$endpoint/' : '$owner/';
    final work = 'mission.tools.v2.${owner ?? "guest"}.';
    clearWorkspace(owner);
    final keys = prefs
        .getKeys()
        .where((key) =>
            key == storageKey ||
            key == archiveKey ||
            key.startsWith(prefix) ||
            key.startsWith(work))
        .toList();
    for (final key in keys) {
      if (!await prefs.remove(key))
        throw Exception('Effacement local incomplet.');
    }
  }

  _Doc _snapshot() => {
        'schema': 2,
        'cloudVersion': cloudVersion,
        'flags': flags
            .where((f) =>
                saveProgress || ['dark', 'contrast', 'visited'].contains(f))
            .toList(),
        if (saveProgress) ...{
          'values': {
            for (final e in values.entries)
              if (![
                'offline',
                'query',
                'searchEx',
                'find',
                'archives',
                'archiveSubject',
                'favSearch'
              ].contains(e.key))
                e.key: e.value
          },
          'days': days.toList(),
          'favorites': [for (final e in favorites.values) e.json],
          'history': [for (final e in history.values) e.json],
          'notes': [for (final e in notes) e.json],
          'agenda': {
            for (final e in agenda.entries) e.key.toIso8601String(): e.value
          },
          'reminders': [for (final e in reminders) e.toIso8601String()],
          'diagnostic': diagnostic,
          'quizzes': quizzes,
          'results': [for (final e in results) e.json],
          'attempts': [for (final e in attempts) e.json],
          'exams': [for (final e in exams) e.json],
          'clocks': {
            for (final e in clocks.entries) e.key: e.value.toIso8601String()
          },
          'exercise': exercise,
          'started': started?.toIso8601String(),
          'picks': picks.toList(),
          'hints': hints,
          'focus': focus,
        }
      };

  void _restore(_Doc d) {
    if (d['schema'] != 2) throw const FormatException();
    cloudVersion = d['cloudVersion'] ?? 0;
    flags.addAll((d['flags'] as List).cast<String>());
    if (!saveProgress) return;
    values.addAll(Map<String, String>.from(d['values']));
    days
      ..clear()
      ..addAll((d['days'] as List).cast<String>());
    for (final v in d['favorites']) {
      final ref = _Visit.read(v);
      favorites[ref.key] = ref;
    }
    for (final v in d['history']) {
      final ref = _Visit.read(v);
      history[ref.key] = ref;
    }
    for (final note in d['notes']) {
      notes.add(_Note.read(note));
    }
    for (final v in (d['agenda'] as Map).entries) {
      agenda[DateTime.parse(v.key)] = v.value;
    }
    for (final v in d['reminders']) {
      reminders.add(DateTime.parse(v));
    }
    diagnostic.addAll((d['diagnostic'] as List).cast<int>());
    for (final e in (d['quizzes'] as Map).entries) {
      quizzes[e.key] = List<int>.from(e.value);
    }
    for (final v in d['results']) {
      results.add(_QuizScore.read(v));
    }
    for (final v in d['attempts']) {
      attempts.add(_Attempt.read(v));
    }
    for (final v in d['exams']) {
      exams.add(_Exam.read(v));
    }
    for (final v in (d['clocks'] as Map).entries) {
      clocks[v.key] = DateTime.parse(v.value);
    }
    exercise = d['exercise'];
    picks.addAll((d['picks'] as List).cast<int>());
    started = DateTime.tryParse(d['started'] ?? '');
    hints = d['hints'];
    focus = d['focus'];
    if (focus < 0 || focus >= attempts.length) focus = 0;
    if (diagnostic.length > _pretest.length) diagnostic.clear();
    if (![1, 2, 3, 4].contains(int.tryParse(value('weeks'))))
      values.remove('weeks');
    if (![3, 5, 10].contains(int.tryParse(value('duration'))))
      values.remove('duration');
    if (![7, 30, 90].contains(int.tryParse(value('period'))))
      values.remove('period');
    if (![1, 1.5, 2].contains(double.tryParse(value('speed'))))
      values.remove('speed');
    final zoom = double.tryParse(value('zoom'));
    if (zoom == null || !zoom.isFinite || zoom < 1 || zoom > 2)
      values.remove('zoom');
  }

  _Visit location(int id) {
    final meta = <String, String>{
      if (study.exam.isNotEmpty) ...{'exam': study.exam, 'series': study.series}
    };
    String title = _titles[id];
    if (id >= 23 && id <= 30) {
      meta.addAll(
          {'subject': subject, 'exam': exam, 'lesson': value('lesson')});
      title = '${value('lesson', subject)} · $title';
    } else if (id == 34) {
      meta['exercise'] = exercise;
      title = _findExercise(exercise)?.topic ?? 'Exercice indisponible';
    } else if (id >= 45) {
      meta.addAll({
        'exam': exam,
        'archiveYear': value('archiveYear', '2025'),
        'archiveSeries': value('archiveSeries', 'A1')
      });
      title = '$title · $exam · ${meta['archiveYear']}';
    }
    return _Visit(id, title, meta, DateTime.now());
  }

  void record(int id) {
    final visit = location(id);
    history.remove(visit.key);
    history[visit.key] = visit;
    if (history.length > 100) history.remove(history.keys.first);
    save();
  }
}

class _Visit {
  final int id;
  final String label;
  final Map<String, String> state;
  final DateTime date;
  _Visit(this.id, this.label, this.state, this.date);
  String get key => jsonEncode([id, state]);
  _Doc get json => {
        'id': id,
        'label': label,
        'state': state,
        'date': date.toIso8601String()
      };
  factory _Visit.read(_Doc d) {
    if (![23, 24, 25, 26, 29, 34, 35, 45, 49].contains(d['id']))
      throw const FormatException();
    return _Visit(d['id'], d['label'], Map<String, String>.from(d['state']),
        DateTime.parse(d['date']));
  }
}

class _Note {
  final String lesson, block, title, text;
  final DateTime date;
  _Note(this.lesson, this.block, this.title, this.text, this.date);
  _Doc get json => {
        'lesson': lesson,
        'block': block,
        'title': title,
        'text': text,
        'date': date.toIso8601String()
      };
  factory _Note.read(_Doc d) => _Note(d['lesson'], d['block'], d['title'],
      d['text'], DateTime.parse(d['date']));
}

class _QuizScore {
  final String title, subject, exam;
  final String? series;
  final int points, max;
  final DateTime date;
  _QuizScore(
      this.title, this.subject, this.exam, this.points, this.max, this.date,
      {this.series});
  _Doc get json => {
        'title': title,
        'subject': subject,
        'exam': exam,
        if (series != null) 'series': series,
        'points': points,
        'max': max,
        'date': date.toIso8601String()
      };
  factory _QuizScore.read(_Doc d) => _QuizScore(d['title'], d['subject'],
      d['exam'], d['points'], d['max'], DateTime.parse(d['date']),
      series: d['series']);
}

_Session? _activeSession;

_Session _sessionForUser() {
  if (_activeSession?.owner != account.id || _activeSession == null)
    _activeSession = _Session(account.id);
  return _activeSession!;
}

@visibleForTesting
Future<void> restartStudentSession() async {
  _activeSession = null;
}

Future<bool> recordLiveResult(
    String? owner, Map<String, dynamic> doc, int points, int maximum) async {
  if (account.id != owner || maximum < 1 || points < 0 || points > maximum)
    return false;
  final profile = _sessionForUser();
  await profile.loading;
  if (!profile.current || !profile.saveProgress || profile.unreadable)
    return false;
  profile.results.add(_QuizScore(doc['title'], doc['subject'], doc['level'],
      points, maximum, DateTime.now(),
      series: offline ? study.series : null));
  await profile.save();
  return !profile.failed;
}

Future<bool> enableOfflineProgress() async {
  if (!offline || account.id != null) return false;
  final session = _sessionForUser();
  await session.loading;
  if (!session.current || session.unreadable || session.failed) return false;
  session.flags.add('rememberGuest');
  await session.save();
  if (session.failed) session.flags.remove('rememberGuest');
  return session.current && !session.failed;
}
