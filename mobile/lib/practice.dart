import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'account.dart' show account;
import 'study.dart' show study;
import 'api_config.dart' show offline;

part 'practice_view.dart';
part 'practice_flight.dart';
part 'practice_pairs.dart';

const _ink = Color(0xff181626);
const _purple = Color(0xff6746f6);
const _soft = Color(0xfff1eeff);
const _muted = Color(0xff615e72);
const _green = Color(0xff077455);
const _berry = Color(0xffcf265d);
const _orange = Color(0xffff8937);
const _edge = Color(0xffe6e4f0);

/// [rows] are the lesson versions already authorized for the current learner.
class Practice extends StatefulWidget {
  const Practice(
      {super.key,
      required this.rows,
      required this.kind,
      required this.subject})
      : _questions = null;
  const Practice.retry(
      {super.key,
      required List<PracticeQuestion> questions,
      required this.subject})
      : rows = const [],
        kind = 'Exercices',
        _questions = questions;
  final List<PracticeQuestion>? _questions;
  final List<Map<String, dynamic>> rows;
  final String kind;
  final String subject;
  @override
  State<Practice> createState() => _PracticeState();
}

enum _Mode {
  practice(
      'À ton rythme',
      'Vérifie chaque réponse et consulte les rappels de la leçon.',
      Icons.edit_note_rounded),
  assignment(
      'Devoir à rendre',
      'Passe d’une question à l’autre. Relis tes réponses avant de rendre ta copie.',
      Icons.assignment_outlined),
  timed(
      'Contre la montre',
      'Quand le temps est écoulé, ta copie est corrigée automatiquement.',
      Icons.timer_outlined),
  flight(
      'Cap sur Orion',
      'Gagne des étoiles et dépense-les pour obtenir un indice. Enchaîne les bonnes réponses pour multiplier tes gains.',
      Icons.rocket_launch_rounded);

  const _Mode(this.title, this.intro, this.icon);
  final String title, intro;
  final IconData icon;
}

String _value(Object? v) => v is String ? v.trim() : '';

class PracticeQuestion {
  const PracticeQuestion(this.lesson, this.prompt, this.options, this.answer,
      this.feedback, this.hint, this.points);
  final String lesson, prompt, answer, feedback, hint;
  final List<String> options;
  final int points;
  bool correct(String? value) =>
      value != null &&
      (options.isEmpty
          ? value.trim().toLowerCase() == answer.toLowerCase()
          : value == answer);

  static List<PracticeQuestion> read(List<Map<String, dynamic>> rows) {
    final result = <PracticeQuestion>[];
    final seen = <(String, String, String)>{};
    for (final row in rows) {
      final doc = row['content'] ?? row;
      if (doc is! Map || doc['blocks'] is! List) continue;
      final lesson = _value(doc['title']);
      final blocks = (doc['blocks'] as List).whereType<Map>();
      String reminder(String kind) {
        for (final item in blocks) {
          final data = item['data'];
          if (item['type'] == kind &&
              data is Map &&
              _value(data['text']).isNotEmpty) return _value(data['text']);
        }
        return '';
      }

      final hint = ['summary', 'definition', 'text', 'objective']
          .map(reminder)
          .firstWhere((s) => s.isNotEmpty, orElse: () => _value(doc['skill']));
      for (final item in blocks) {
        final type = item['type'],
            data = item['data'],
            settings = item['settings'];
        if (data is! Map || !const ['gap', 'choice', 'boolean'].contains(type))
          continue;
        final prompt = _value(data['text']);
        if (prompt.isEmpty) continue;
        final raw = data['answer'];
        String answer;
        final options = <String>[];
        if (type == 'gap') {
          answer = _value(raw);
          if (answer.isEmpty) continue;
        } else {
          final labels = data['options'];
          if (labels is! List ||
              labels.length < 2 ||
              labels.length > 6 ||
              raw is! int ||
              raw < 0 ||
              raw >= labels.length) continue;
          options.addAll(labels.map(_value));
          if (options.any((e) => e.isEmpty) ||
              options.toSet().length != options.length) continue;
          answer = options[raw];
        }
        if (!seen.add((lesson, prompt, answer))) continue;
        final score = settings is Map ? settings['points'] : null;
        result.add(PracticeQuestion(
            lesson,
            prompt,
            options,
            answer,
            _value(data['feedback']),
            hint,
            score is int && score >= 1 && score <= 100 ? score : 1));
      }
    }
    return result;
  }
}

enum _Stage { setup, doing, review, result }

enum _Save { pending, done, failed }

class _PracticeState extends State<Practice> {
  final _owner = account.id;
  final _input = TextEditingController();
  final _scroll = ScrollController();
  late final _bank = widget._questions ?? PracticeQuestion.read(widget.rows);
  late final _cards = _collectPairs(widget.rows, widget.subject);
  final _track = study.label;
  late final _mode = switch (widget.kind) {
    'Devoirs' => _Mode.assignment,
    'Interrogations' => _Mode.timed,
    'Jeux' => _Mode.flight,
    _ => _Mode.practice,
  };
  late int _limit = _mode == _Mode.assignment ? 10 : 5;
  final _answers = <int, String>{};
  final _hints = <int>{};
  final _locked = <int>{};
  List<PracticeQuestion> _round = [];
  _Stage _stage = _Stage.setup;
  _Save _save = _Save.pending;
  String? _lesson;
  Timer? _timer;
  int _elapsed = 0, _secondsEach = 45, _index = 0;
  int _stars = 0, _streak = 0, _best = 0;
  bool _expired = false, _sessionEnded = false;
  late DateTime _started;
  bool get _game => _mode == _Mode.flight;
  bool get _timed => _mode == _Mode.timed;
  bool get _instant => _game || _mode == _Mode.practice;
  int get _duration => _round.length * _secondsEach;
  PracticeQuestion get _question => _round[_index];
  bool get _answered => _answers.containsKey(_index);
  bool get _checked => _locked.contains(_index);
  int get _total => _round.fold(0, (n, q) => n + q.points);
  int get _score => _round.indexed.fold(
      0,
      (n, item) =>
          n + (item.$2.correct(_answers[item.$1]) ? item.$2.points : 0));
  List<PracticeQuestion> get _pool =>
      _bank.where((q) => _lesson == null || q.lesson == _lesson).toList();
  List<PracticeQuestion> get _errors => [
        for (final (i, q) in _round.indexed)
          if (!q.correct(_answers[i])) q
      ];

  @override
  void initState() {
    super.initState();
    account.addListener(_checkOwner);
    study.addListener(_checkOwner);
  }

  void _change(VoidCallback edit) => setState(edit);

  void _checkOwner() {
    if (mounted &&
        (_owner != account.id ||
            (_track.isNotEmpty && study.label != _track))) {
      _timer?.cancel();
      _input.clear();
      setState(() => _sessionEnded = true);
    }
  }

  @override
  void dispose() {
    account.removeListener(_checkOwner);
    study.removeListener(_checkOwner);
    _timer?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(SnackBar(
        content: Text(msg),
        duration: const Duration(seconds: 2),
        backgroundColor: _ink,
        behavior: SnackBarBehavior.floating));
  }

  void _top() {
    FocusScope.of(context).unfocus();
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _start([List<PracticeQuestion>? errors]) {
    final pool = errors ?? _pool;
    if (pool.isEmpty || _sessionEnded) return;
    if (errors == null && (_mode != _Mode.assignment || pool.length > _limit))
      pool.shuffle();
    _top();
    setState(() {
      _round = errors ?? pool.take(_limit).toList();
      _elapsed = _streak = _best = _stars = _index = 0;
      _expired = false;
      _answers.clear();
      _locked.clear();
      _hints.clear();
      _input.clear();
      _started = DateTime.now().toUtc();
      _stage = _Stage.doing;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _sessionEnded) return;
      final elapsed = math.max(
          timer.tick, DateTime.now().toUtc().difference(_started).inSeconds);
      if (_timed && elapsed >= _duration) {
        _elapsed = _duration;
        _finish(expired: true);
      } else {
        setState(() => _elapsed = elapsed);
      }
    });
  }

  bool _outOfTime() {
    if (!_timed || _stage == _Stage.result) return false;
    if (DateTime.now().toUtc().difference(_started).inSeconds < _duration)
      return false;
    _elapsed = _duration;
    _finish(expired: true);
    return true;
  }

  void _answer(String raw) {
    if (_checked || _stage != _Stage.doing || _outOfTime()) return;
    setState(() {
      final value = raw.trim();
      if (value.isEmpty) {
        _answers.remove(_index);
      } else {
        _answers[_index] = value;
      }
    });
  }

  void _check() {
    if (!_answered || _checked || _stage != _Stage.doing) return;
    FocusScope.of(context).unfocus();
    final ok = _question.correct(_answers[_index]);
    setState(() {
      _locked.add(_index);
      if (_game) {
        _streak = ok ? _streak + 1 : 0;
        _best = math.max(_streak, _best);
        if (ok) _stars += math.min(3, _streak);
      }
    });
    if (_game && ok)
      _toast('+ ${math.min(3, _streak)} ★  •  Série de $_streak');
  }

  void _move(int index) {
    if (_outOfTime()) return;
    _top();
    setState(() {
      _stage = _Stage.doing;
      _index = index;
      _input.text = _question.options.isEmpty ? (_answers[index] ?? '') : '';
    });
  }

  void _next() {
    if (_stage != _Stage.doing || _outOfTime()) return;
    if (_index + 1 < _round.length) {
      _move(_index + 1);
    } else if (_instant) {
      _finish();
    } else {
      _review();
    }
  }

  void _review() {
    if (_outOfTime()) return;
    _top();
    setState(() => _stage = _Stage.review);
  }

  Future<void> _finish({bool expired = false}) async {
    if (!expired && _outOfTime()) return;
    if (_stage == _Stage.result || _sessionEnded || _owner != account.id)
      return;
    _timer?.cancel();
    _top();
    final points = _score, total = _total;
    setState(() {
      _expired = expired;
      _stage = _Stage.result;
      _save = _Save.pending;
    });
    try {
      await study.record(widget.kind, widget.subject, points, total);
      if (mounted && !_sessionEnded) setState(() => _save = _Save.done);
    } catch (_) {
      if (mounted && !_sessionEnded) setState(() => _save = _Save.failed);
    }
  }

  @override
  Widget build(BuildContext context) => _layout();
}
