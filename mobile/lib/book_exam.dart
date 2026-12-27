import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'account.dart' show account;
import 'api_config.dart' show offline;
import 'bank_sync.dart' show bankRevision;
import 'book_exam_engine.dart';
import 'book_exam_formats.dart';
import 'books_model.dart';
import 'design.dart';
import 'leave_guard.dart';
import 'main.dart' show remembersLessons;
import 'practice.dart' show Practice;
import 'student.dart' show enableOfflineProgress;
import 'study.dart' show study;
import 'workshops.dart' show workshopRows;

part 'book_exam_view.dart';

/// Examens blancs chronométrés composés avec les livres.
class BookExams extends StatelessWidget {
  const BookExams(
      {super.key,
      required this.books,
      required this.level,
      this.series = '',
      this.subject,
      this.chapter});
  final List<Book> books;
  final String level, series;

  /// Préselection facultative.
  final String? subject, chapter;
  @override
  Widget build(BuildContext context) => BookExamDesk(
      key: ValueKey((level, series)),
      books: books,
      level: level,
      series: series,
      subject: subject,
      chapter: chapter);
}

/// Composition, épreuve et copie corrigée. L’heure, le hasard et les ateliers
/// peuvent être fournis par un test.
class BookExamDesk extends StatefulWidget {
  const BookExamDesk(
      {super.key,
      required this.books,
      required this.level,
      this.series = '',
      this.subject,
      this.chapter,
      this.workshops,
      this.random,
      this.now});
  final List<Book> books;
  final String level, series;
  final String? subject, chapter;
  final List<Map<String, dynamic>>? workshops;
  final math.Random? random;
  final DateTime Function()? now;
  @override
  State<BookExamDesk> createState() => _BookExamDeskState();
}

enum _Stage { setup, ready, doing, plan, result }

enum _Save { none, pending, done, failed, foreign }

const _drafts = 'mission.book-exam.v1.';

class _BookExamDeskState extends State<BookExamDesk>
    with WidgetsBindingObserver {
  final _owner = account.id;
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _clock = ValueNotifier<int>(0);
  late final _books = [
    for (final b in widget.books)
      if (b.level == widget.level && b.chaptersFor(widget.series).isNotEmpty) b
  ];
  late Book? _book =
      _books.where((b) => b.subject == widget.subject).firstOrNull ??
          (widget.subject == null ? _books.firstOrNull : null);
  late final Set<String> _chosen = {
    for (final c in _chapters)
      if (c.id == widget.chapter || c.title == widget.chapter) c.id
  };
  late bool _whole = _chosen.isEmpty;
  ExamFormat _format = ExamFormat.quiz;
  late int _mock = _usual;
  List<Map<String, dynamic>> _workshops = const [];
  SharedPreferences? _store;
  ExamCopy? _draft, _copy;
  ExamPaper? _paper;
  _Stage _stage = _Stage.setup;
  _Save _save = _Save.none;
  Timer? _timer;
  BuildContext? _dialog;
  bool _dirty = false, _expired = false, _ended = false, _broken = false;

  DateTime get _now => (widget.now ?? DateTime.now)();
  String get _key => '$_drafts${widget.level}.${widget.series}';

  /// Format publié pour la matière choisie, s’il existe.
  PublishedFormat? get _published => _book == null
      ? null
      : publishedFormat(widget.level, widget.series, _book!.subject);
  int get _usual => _published?.minutes ?? ExamFormat.mock.minutes;
  List<Chapter> get _chapters => _book?.chaptersFor(widget.series) ?? const [];
  bool get _active =>
      !_ended && (_stage == _Stage.doing || _stage == _Stage.plan);

  /// Seul l’accord déjà donné pour les cours autorise une copie sur le
  /// téléphone. Il est relu à chaque écriture, car l’élève peut le retirer.
  bool get _remember =>
      _owner == null &&
      account.id == null &&
      _store != null &&
      remembersLessons(_store!);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    account.addListener(_checkOwner);
    bankRevision.addListener(_loadWorkshops);
    _loadWorkshops();
    _loadDraft();
  }

  Future<void> _loadWorkshops() async {
    var rows = widget.workshops;
    try {
      rows ??= await workshopRows();
    } catch (_) {
      // Les livres suffisent pour composer.
      rows = const [];
    }
    if (mounted) setState(() => _workshops = rows!);
  }

  Future<void> _loadDraft() async {
    try {
      final store = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() => _store = store);
      if (!_remember) {
        // L’accord a été retiré, ou un compte est ouvert.
        if (!remembersLessons(store)) {
          for (final key in store.getKeys().toList()) {
            if (key.startsWith(_drafts)) await store.remove(key);
          }
        }
        return;
      }
      final raw = store.getString(_key);
      if (raw == null) return;
      try {
        final copy = ExamCopy.fromJson(jsonDecode(raw) as Map);
        if (_stage == _Stage.setup) setState(() => _draft = copy);
      } catch (_) {
        await store.remove(_key);
        if (mounted) setState(() => _broken = true);
      }
    } catch (_) {
      // Stockage indisponible : l’épreuve reste en mémoire.
    }
  }

  void _persist() {
    if (!_dirty || !_active || !_remember) return;
    _dirty = false;
    _store!.setString(_key, jsonEncode(_copy!.toJson())).then((ok) {
      if (!ok) _dirty = true;
    }, onError: (_) => _dirty = true);
  }

  Future<void> _forget() async {
    try {
      await _store?.remove(_key);
    } catch (_) {
      // Une copie remise n’est jamais remise une seconde fois ici.
    }
  }

  void _checkOwner() {
    if (!mounted || account.id == _owner) return;
    _timer?.cancel();
    _input.clear();
    _dismiss();
    setState(() {
      _ended = true;
      _copy = null;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_active) return;
    if (state == AppLifecycleState.resumed) {
      _tick();
    } else {
      _persist();
    }
  }

  @override
  void dispose() {
    _persist();
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    account.removeListener(_checkOwner);
    bankRevision.removeListener(_loadWorkshops);
    _input.dispose();
    _scroll.dispose();
    _clock.dispose();
    super.dispose();
  }

  void _change(VoidCallback edit) => setState(edit);

  void _go(_Stage stage) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _stage = stage);
  }

  void _selectBook(Book book) => setState(() {
        if (book == _book) return;
        _book = book;
        _mock = _usual;
        _chosen.clear();
        _whole = true;
      });

  ExamPool get _pool => ExamPool(
      book: _book!,
      series: widget.series,
      chapters: _whole
          ? _chapters
          : [
              for (final c in _chapters)
                if (_chosen.contains(c.id)) c
            ],
      all: _whole,
      workshops: _workshops);

  void _compose() {
    if (_book == null) {
      missionToast(context, 'Choisis d’abord une matière.');
      return;
    }
    if (!_whole && _chosen.isEmpty) {
      missionToast(context, 'Coche au moins un chapitre.');
      return;
    }
    final picked = [
      for (final c in _chapters)
        if (_chosen.contains(c.id)) c.title
    ];
    final paper = _pool.compose(
        book: _book!,
        series: widget.series,
        scope: _whole
            ? 'Tout le livre'
            : picked.length == 1
                ? picked.single
                : '${picked.length} chapitres',
        format: _format,
        minutes: _format == ExamFormat.mock ? _mock : null,
        random: widget.random);
    if (paper.questions.isEmpty) {
      missionToast(context,
          'Aucune question pour ce choix. Ajoute des chapitres ou change de format.');
      return;
    }
    _paper = paper;
    _go(_Stage.ready);
  }

  void _begin(ExamCopy copy) {
    _copy = copy;
    _draft = null;
    _expired = false;
    _save = _Save.none;
    _dirty = true;
    _input.text = _typed(copy.index);
    _clock.value = copy.left(_now);
    _go(_Stage.doing);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _tick();
    _persist();
  }

  String _typed(int i) => _copy!.paper.questions[i].card.options.isEmpty
      ? (_copy!.answers[i] ?? '')
      : '';

  void _tick() {
    if (!mounted || _outOfTime()) return;
    if (!_active) return;
    _clock.value = _copy!.left(_now);
    _persist();
  }

  bool _outOfTime() {
    if (!_active || _copy!.left(_now) > 0) return false;
    _submit(expired: true);
    return true;
  }

  void _answer(String value) {
    if (!_active || _outOfTime()) return;
    final copy = _copy!;
    setState(() {
      if (value.trim().isEmpty) {
        copy.answers.remove(copy.index);
      } else {
        copy.answers[copy.index] = value;
      }
      _dirty = true;
    });
  }

  void _toggle(Set<int> set) {
    if (!_active || _outOfTime()) return;
    final i = _copy!.index;
    setState(() {
      if (!set.remove(i)) set.add(i);
      _dirty = true;
    });
  }

  void _move(int index) {
    if (!_active || _outOfTime()) return;
    _copy!.index = index;
    _input.text = _typed(index);
    _dirty = true;
    _go(_Stage.doing);
    _persist();
  }

  void _plan() {
    if (!_active || _outOfTime()) return;
    _go(_Stage.plan);
  }

  void _dismiss() {
    final dialog = _dialog;
    _dialog = null;
    if (dialog != null && dialog.mounted) Navigator.of(dialog).pop(false);
  }

  Future<bool> _confirm(
      String title, String body, String no, String yes) async {
    if (_dialog != null) return false;
    final ok = await showDialog<bool>(
        context: context,
        animationStyle: MediaQuery.disableAnimationsOf(context)
            ? AnimationStyle.noAnimation
            : null,
        builder: (ctx) {
          _dialog = ctx;
          return AlertDialog(
              scrollable: true,
              title: Text(title),
              content: Text(body),
              actions: [
                TextButton(
                    style:
                        TextButton.styleFrom(minimumSize: const Size(48, 48)),
                    onPressed: () => Navigator.pop(ctx, false),
                    child: Text(no)),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: Text(yes)),
              ]);
        });
    _dialog = null;
    return ok == true && mounted;
  }

  Future<void> _handIn() async {
    if (!_active || _outOfTime()) return;
    final blanks = _copy!.blanks, flags = _copy!.flags.length;
    final yes = await _confirm(
        'Remettre ta copie ?',
        [
          blanks == 0
              ? 'Tu as répondu à toutes les questions.'
              : '${_count(blanks, 'question')} sans réponse.',
          if (flags > 0) '${_count(flags, 'question')} à revoir.',
          'Tu ne pourras plus modifier tes réponses.'
        ].join(' '),
        'Continuer l’épreuve',
        'Remettre ma copie');
    if (yes) _submit();
  }

  /// Une seule remise, volontaire ou à l’échéance.
  Future<void> _submit({bool expired = false}) async {
    if (!_active) return;
    final copy = _copy!;
    if (copy.left(_now) == 0) expired = true;
    _timer?.cancel();
    copy.seal();
    _expired = expired;
    _dirty = false;
    final foreign = study.exam.isNotEmpty &&
        (study.exam != widget.level || study.series != widget.series);
    _save = copy.automaticTotal == 0
        ? _Save.none
        : foreign
            ? _Save.foreign
            : _Save.pending;
    _go(_Stage.result);
    _dismiss();
    // Le brouillon part d’abord : une reprise ne doit rien enregistrer deux fois.
    await _forget();
    if (_save != _Save.pending || account.id != _owner) return;
    try {
      await study.record(copy.paper.format.kind, copy.paper.subject,
          (copy.automaticMark * 4).round(), examUnits);
      if (mounted) setState(() => _save = _Save.done);
    } catch (_) {
      if (mounted) setState(() => _save = _Save.failed);
    }
  }

  Future<void> _drop() async {
    final yes = await _confirm(
        'Abandonner cette épreuve ?',
        'Tes réponses mémorisées seront effacées, sans correction.',
        'Garder ma copie',
        'Abandonner l’épreuve');
    if (!yes) return;
    setState(() => _draft = null);
    await _forget();
  }

  Future<void> _enableSaving() async {
    final yes = await _confirm(
        'Reprendre plus tard ?',
        'Mémoriser tes épreuves en cours, tes étapes de cours, tes essais et tes notes sur ce téléphone. Ces données locales ne sont pas chiffrées. Tu peux désactiver la mémorisation dans les préférences du profil.',
        'Annuler',
        'Activer la reprise');
    if (!yes) return;
    final ok = await enableOfflineProgress();
    if (!mounted) return;
    if (!ok) missionToast(context, 'Sauvegarde indisponible');
    setState(() {});
  }

  void _again() {
    _copy = null;
    _paper = null;
    _go(_Stage.setup);
  }

  @override
  Widget build(BuildContext context) => _page(context);
}
