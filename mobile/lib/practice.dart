import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'account.dart' show account;
import 'answers.dart';
import 'leave_guard.dart';
import 'study.dart' show study;
import 'api_config.dart' show offline;

part 'practice_view.dart';
part 'practice_flight.dart';
part 'practice_pairs.dart';
part 'practice_motion.dart';
part 'practice_study.dart';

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
      this.feedback, this.hint, this.points,
      {this.subject = '', this.fixed = false});
  final String lesson, prompt, answer, feedback, hint, subject;
  final List<String> options;
  final int points;

  /// Vrai / Faux : l’ordre de lecture est conservé.
  final bool fixed;
  bool correct(String? value) =>
      value != null &&
      (options.isEmpty
          ? acceptsAnswer(value, answer,
              subject: subject.isEmpty ? null : subject, question: prompt)
          : value == answer);

  /// La saisie ne diffère de la réponse que par ses accents.
  bool accentSlip(String? value) =>
      options.isEmpty && checkAnswer(value, answer) == AnswerCheck.accent;

  static final _pair = RegExp(
      r'^(vrai|faux|oui|non|true|false|yes|no|sí|si|ja|nein|richtig|falsch|verdadero|falso)$',
      caseSensitive: false);
  static final _linked = RegExp(
      r'^(aucune?|toutes?|tous|none|all|both|neither|ninguna|ninguno|todas|todos|ambas|ambos|keine|alle|beide)$'
      r'|^(dans )?(les deux|les trois|l’une? (et|ou) l’autre|ni l’une?)\b'
      r'|\b(aucune?|toutes?|tous|none|all|both|either|neither|any|ninguna|todas)\b.{0,14}\b(réponses?|propositions?|options?|choix|answers?|these|respuestas?|opciones)\b'
      r'|ci-dessus|ci-dessous|above|below|anteriores'
      r'|^((les )?(réponses?|options?|propositions?|choix) )?([a-f]|\d)(\)|,? (et|ou|and|or|y|o|und|oder) ([a-f]|\d))',
      caseSensitive: false);
  static final _placed = RegExp(
      r'\b(premi[eè]re?|deuxième|seconde?|troisième|dernière?|first|second|third|last)s? (option|réponse|proposition|answer|choice)'
      r'|\b(option|réponse|proposition|choix|answer) (n° ?)?([A-F]|\d)\b(?! ?[,.]\d)',
      caseSensitive: false);

  /// Une option qui en cite une autre, ou un énoncé qui cite une position,
  /// n’a de sens que dans l’ordre d’origine.
  bool get canShuffle =>
      !fixed &&
      options.length > 1 &&
      !options.every(_pair.hasMatch) &&
      !options.any((o) => _linked.hasMatch(o.replaceAll("'", '’'))) &&
      !_placed.hasMatch(prompt) &&
      !_placed.hasMatch(feedback);

  /// La réponse est conservée en toutes lettres : la correction suit.
  PracticeQuestion shuffled([math.Random? random]) => canShuffle
      ? PracticeQuestion(lesson, prompt, List.of(options)..shuffle(random),
          answer, feedback, hint, points,
          subject: subject)
      : this;

  /// Repère payant du jeu : utile, sans livrer la réponse.
  String get clue {
    if (options.isNotEmpty) return hint;
    final number = readNumber(answer);
    final String text;
    if (number != null) {
      final sign = number < 0 ? ' négatif' : '';
      final digits = number.abs().toString().length;
      text = number is! int
          ? 'Cherche un nombre décimal$sign.'
          : 'Cherche un nombre$sign ${digits == 1 ? "à un seul chiffre" : "à $digits chiffres"}.';
    } else if (answer.characters.length < 3) {
      text = answer.characters.length == 1
          ? 'La réponse tient en un seul caractère.'
          : 'La réponse tient en deux caractères.';
    } else if (RegExp(r'^[+−-]?\d').hasMatch(answer)) {
      text = 'La réponse commence par un nombre.';
    } else {
      text = 'L’initiale est « ${answer.characters.first} ».';
    }
    return hint.isEmpty ? text : '$text\n$hint';
  }

  static List<PracticeQuestion> read(List<Map<String, dynamic>> rows) {
    final result = <PracticeQuestion>[];
    final seen = <(String, String, String)>{};
    for (final row in rows) {
      final doc = row['content'] ?? row;
      if (doc is! Map || doc['blocks'] is! List) continue;
      final lesson = _value(doc['title']), subject = _value(doc['subject']);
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
            score is int && score >= 1 && score <= 100 ? score : 1,
            subject: subject,
            fixed: type == 'boolean'));
      }
    }
    return result;
  }
}

enum _Stage { setup, doing, review, result }

enum _Save { pending, done, failed }

enum _Format {
  quiz(
      'Questions corrigées',
      'Tes réponses sont vérifiées et ton score rejoint ton parcours.',
      Icons.fact_check_outlined),
  cards(
      'Cartes mémoire',
      'Réfléchis, retourne la carte, puis juge toi-même. Aucune note.',
      Icons.style_outlined),
  guided(
      'Exercices guidés',
      'Cherche au brouillon, puis compare avec la leçon. Aucune note.',
      Icons.draw_outlined);

  const _Format(this.title, this.intro, this.icon);
  final String title, intro;
  final IconData icon;
}

class _PracticeState extends State<Practice>
    with WidgetsBindingObserver, _Pace {
  final _page = FocusNode(debugLabel: 'Série', skipTraversal: true);
  final _field = FocusNode(debugLabel: 'Réponse');
  final _feedbackKey = GlobalKey();
  final _owner = account.id;
  final _input = TextEditingController();
  final _scroll = ScrollController();
  late final _bank = widget._questions ?? PracticeQuestion.read(widget.rows);
  late final _cards = _collectPairs(widget.rows, widget.subject);
  late final _flips = _collectFlips(widget.rows);
  late final _tasks = _collectTasks(widget.rows);
  late final _formats = [
    if (_bank.isNotEmpty) _Format.quiz,
    if (_mode == _Mode.practice) ...[
      if (_flips.isNotEmpty) _Format.cards,
      if (_tasks.isNotEmpty) _Format.guided,
    ]
  ];
  late _Format _format = _formats.firstOrNull ?? _Format.quiz;
  final _track = study.label;
  late final _mode = switch (widget.kind) {
    'Devoirs' => _Mode.assignment,
    'Interrogations' => _Mode.timed,
    'Jeux' => _Mode.flight,
    _ => _Mode.practice,
  };
  late int _limit = _mode == _Mode.assignment ? 10 : 5;
  final _answers = <int, String>{};
  final _hints = <int>{}, _flags = <int>{};
  final _locked = <int>{};
  List<PracticeQuestion> _round = [];
  _Stage _stage = _Stage.setup;
  _Save _save = _Save.pending;
  String? _lesson, _focused;
  Timer? _timer;
  int _elapsed = 0, _carried = 0, _secondsEach = 45, _index = 0;
  int _gain = 0, _stars = 0, _streak = 0, _best = 0;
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
  bool get _active =>
      (_stage == _Stage.doing || _stage == _Stage.review) && !_sessionEnded;

  /// La même question peut figurer dans deux leçons voisines.
  List<PracticeQuestion> get _pool {
    final seen = <(String, String, String)>{};
    return _bank
        .where((q) =>
            (_lesson == null || q.lesson == _lesson) &&
            seen.add(
                (q.prompt, q.answer, (List.of(q.options)..sort()).join('\n'))))
        .toList();
  }

  List<PracticeQuestion> get _errors => [
        for (final (i, q) in _round.indexed)
          if (!q.correct(_answers[i])) q
      ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    account.addListener(_checkOwner);
    study.addListener(_checkOwner);
  }

  void _change(VoidCallback edit) => setState(edit);

  /// Le temps passé hors de l’application ne compte que dans une épreuve
  /// chronométrée, où l’échéance est vérifiée dès le retour.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_active) return;
    if (_timed) {
      if (state == AppLifecycleState.resumed) _outOfTime();
    } else if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _timer?.cancel();
      _timer = null;
      _carried = _elapsed;
    } else if (state == AppLifecycleState.resumed && _timer == null) {
      _tick();
    }
  }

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
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    release();
    _page.dispose();
    _field.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _top() {
    _page.requestFocus();
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _start([List<PracticeQuestion>? errors]) {
    final pool = errors ?? _pool;
    if (pool.isEmpty || _sessionEnded) return;
    if (errors == null && (_mode != _Mode.assignment || pool.length > _limit))
      pool.shuffle();
    _top();
    setState(() {
      _round = [for (final q in errors ?? pool.take(_limit)) q.shuffled()];
      _carried = _elapsed = _streak = _best = _stars = _index = 0;
      _expired = false;
      _answers.clear();
      _locked.clear();
      _hints.clear();
      _flags.clear();
      _input.clear();
      _stage = _Stage.doing;
    });
    _tick();
  }

  void _tick() {
    _started = DateTime.now().toUtc();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _sessionEnded) return;
      final elapsed = _carried +
          math.max<int>(timer.tick,
              DateTime.now().toUtc().difference(_started).inSeconds);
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
    if (!_answered || _checked || _stage != _Stage.doing || held) return;
    hold();
    _page.requestFocus();
    final ok = _question.correct(_answers[_index]);
    setState(() {
      _locked.add(_index);
      if (_game) {
        _streak = ok ? _streak + 1 : 0;
        _best = math.max(_streak, _best);
        _gain = ok ? math.min(3, _streak) : 0;
        _stars += _gain;
      }
    });
    final still = MediaQuery.disableAnimationsOf(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _feedbackKey.currentContext;
      if (target != null && target.mounted)
        Scrollable.ensureVisible(target,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
            duration: Duration(milliseconds: still ? 0 : 260),
            curve: Curves.easeOutCubic);
    });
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

  void _next({bool keyboard = false}) {
    if (_stage != _Stage.doing || held || _outOfTime()) return;
    hold();
    if (_index + 1 < _round.length) {
      _move(_index + 1);
      if (keyboard && _question.options.isEmpty)
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _stage == _Stage.doing && !_checked)
            _field.requestFocus();
        });
    } else if (_instant) {
      _finish();
    } else {
      _review();
    }
  }

  /// Entrée valide, puis une seconde pression passe à la question suivante.
  void _enter() {
    if (_instant && !_checked) {
      _check();
    } else if (_checked || _answered) {
      _next(keyboard: true);
    }
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (_stage != _Stage.doing || _sessionEnded) return KeyEventResult.ignored;
    final enter = event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter;
    // Une touche maintenue ne doit pas faire défiler la copie.
    if (event is KeyRepeatEvent)
      return enter && !_field.hasFocus
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    if (event is! KeyDownEvent || _field.hasFocus)
      return KeyEventResult.ignored;
    if (enter) {
      final chosen = _focused != null && _focused == _answers[_index];
      if (!_page.hasPrimaryFocus && !chosen) return KeyEventResult.ignored;
      _enter();
      return KeyEventResult.handled;
    }
    final digit = int.tryParse(event.character ?? '');
    if (digit == null || digit < 1 || digit > _question.options.length)
      return KeyEventResult.ignored;
    final option = _question.options[digit - 1];
    if (option != _removed) _answer(option);
    return KeyEventResult.handled;
  }

  /// Mauvaise piste retirée par l’indice du jeu.
  String? get _removed =>
      _game && _hints.contains(_index) && _question.options.length > 2
          ? _question.options.firstWhere((o) => o != _question.answer)
          : null;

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
