import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account.dart' show account;
import 'answers.dart' show acceptsAnswer, stripAccents;
import 'api_config.dart' show endpoint, offline;
import 'book_reader.dart' show ChapterReader;
import 'books_data.dart';
import 'books_model.dart';
import 'design.dart';
import 'library_scope.dart' show LibraryScope;
import 'main.dart' show remembersLessons;
import 'practice.dart' show Practice, PracticeQuestion, pairGame;
import 'study.dart' show study;
import 'workshops.dart' show inClass, workshopRows;

part 'games_data.dart';
part 'games_art.dart';
part 'games_memory.dart';
part 'games_word.dart';
part 'games_flash.dart';
part 'games_order.dart';
part 'games_balance.dart';
part 'book_games_data.dart';
part 'book_games_hub.dart';
part 'book_games_play.dart';
part 'book_games_words.dart';
part 'book_games_method.dart';
part 'book_games_duel.dart';

const _berry = Color(0xffb81f50);
const _quiet = Color(0xff57546a);
const _title = TextStyle(
    fontSize: 21,
    height: 1.25,
    fontWeight: FontWeight.w800,
    letterSpacing: -.4,
    color: ink);
const _strong = TextStyle(
    fontSize: 16, height: 1.4, fontWeight: FontWeight.w700, color: ink);
const _text = TextStyle(fontSize: 15, height: 1.45, color: _quiet);
final _light = missionTheme();

Duration _ms(BuildContext context, int millis) => Duration(
    milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : millis);

/// Accorde chaque mot : « 2 bonnes réponses », « 3 ordres exacts ».
String _some(int n, String words) => n < 2
    ? '$n $words'
    : '$n ${words.split(' ').map((w) => '${w}s').join(' ')}';

Widget _panel(List<Widget> children,
        {Color color = Colors.white, Color border = edge}) =>
    Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: border)),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: children));

/// Correction annoncée aux lecteurs d’écran, avec une icône et un mot.
Widget _verdict(bool ok, String heading, List<Widget> children) => Semantics(
    liveRegion: true,
    child: _panel([
      Row(children: [
        Icon(ok ? Icons.check_circle_rounded : Icons.replay_circle_filled,
            color: ok ? jade : _berry),
        const SizedBox(width: 8),
        Expanded(
            child: Text(heading,
                style: _strong.copyWith(color: ok ? jade : _berry)))
      ]),
      for (final child in children)
        Padding(padding: const EdgeInsets.only(top: 8), child: child)
    ],
        color: ok ? const Color(0xffeafaf5) : const Color(0xfffff2f6),
        border: ok ? const Color(0xffb5e3d6) : const Color(0xfff3bfd0)));

Widget _action(String label, VoidCallback? onPressed,
        {IconData icon = Icons.arrow_forward_rounded, bool quiet = false}) =>
    Padding(
        padding: const EdgeInsets.only(top: 14),
        child: SizedBox(
            width: double.infinity,
            child: quiet
                ? OutlinedButton.icon(
                    onPressed: onPressed,
                    icon: Icon(icon),
                    label: Text(label, textAlign: TextAlign.center))
                : FilledButton.icon(
                    onPressed: onPressed,
                    icon: Icon(icon),
                    label: Text(label, textAlign: TextAlign.center))));

/// Une partie appartient à l’élève et au parcours qui l’ont ouverte.
mixin _Session<T extends StatefulWidget> on State<T> {
  final _owner = account.id, _track = study.label;
  bool ended = false;
  @override
  void initState() {
    super.initState();
    account.addListener(_checkSession);
    study.addListener(_checkSession);
  }

  void _checkSession() {
    if (!mounted || ended) return;
    if (_owner != account.id || (_track.isNotEmpty && _track != study.label)) {
      setState(() => ended = true);
      onEnded();
    }
  }

  void onEnded() {}

  @override
  void dispose() {
    account.removeListener(_checkSession);
    study.removeListener(_checkSession);
    super.dispose();
  }

  Widget sessionOver() => Padding(
      padding: const EdgeInsets.all(24),
      child: Semantics(
          liveRegion: true,
          child: const Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.lock_clock_outlined, size: 44, color: iris),
            SizedBox(height: 10),
            Text('Session terminée', style: _title),
            SizedBox(height: 6),
            Text('Le compte ou le parcours a changé. Rouvre les jeux.',
                textAlign: TextAlign.center, style: _text)
          ])));
}

/// Ce que l’élève retrouve dans le bilan.
class Learned {
  const Learned(this.ok, this.question, this.answer, this.note);
  final bool ok;
  final String question, answer, note;
}

enum _Phase { intro, playing, done }

enum _Save { nothing, pending, done, failed }

abstract class GameWidget extends StatefulWidget {
  const GameWidget(
      {super.key, required this.rows, required this.subject, this.random});
  final List<Map<String, dynamic>> rows;
  final String subject;
  final math.Random? random;
}

abstract class _GameState<T extends GameWidget> extends State<T>
    with WidgetsBindingObserver, _Session<T> {
  late final math.Random rng = widget.random ?? math.Random();
  final scroll = ScrollController();
  _Phase phase = _Phase.intro;
  _Save save = _Save.nothing;
  Timer? _clock;
  int leftMs = 0;
  bool paused = false, timed = true, _asking = false, _leaving = false;

  _Art get art;
  String get name;
  String get rule;

  /// Durée de la manche en secondes, ou null sans chronomètre.
  int? get seconds => null;

  /// Le temps ne court pas pendant la lecture d’une correction.
  bool get reading => false;

  /// Fin du temps : la manche s’arrête, ou seulement la question en cours.
  void timeUp() => finish();
  void rewind() => leftMs = (seconds ?? 0) * 1000;
  String get timing =>
      '$seconds secondes. Le temps s’arrête pendant les corrections.';

  /// Vrai si demander à quitter cache aussi la question.
  bool get strict => false;

  /// Appelé une fois à chaque arrêt du chronomètre.
  void interrupted() {}
  String get pauseText =>
      'Le chronomètre est arrêté. Reprends quand tu es prêt.';

  /// Compléments du bilan.
  Widget? crown(BuildContext context) => null;
  Widget? debrief(BuildContext context) => null;
  String? get closing => null;
  void onFinished() {}
  void deal();
  Widget board(BuildContext context);
  (int, int) get result;
  String get recordSubject;
  List<Learned> get learned;
  String get advice;
  Widget? options(BuildContext context) => null;
  bool get ready => true;

  bool get counting => seconds != null && timed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    scroll.dispose();
    super.dispose();
  }

  @override
  void onEnded() => _clock?.cancel();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed &&
        phase == _Phase.playing &&
        counting &&
        !ended) {
      pause();
    }
  }

  void pause() {
    if (paused) return;
    setState(() {
      paused = true;
      interrupted();
    });
  }

  void top() {
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void start() {
    if (ended || !ready || save == _Save.pending) return;
    top();
    setState(() {
      deal();
      phase = _Phase.playing;
      save = _Save.nothing;
      paused = false;
    });
    _clock?.cancel();
    if (!counting) return;
    rewind();
    _clock = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted || paused || _asking || reading) return;
      setState(() => leftMs = math.max(0, leftMs - 250));
      if (leftMs == 0) timeUp();
    });
  }

  /// Enregistre au plus une fois par manche.
  Future<void> finish() async {
    if (phase != _Phase.playing || ended || _owner != account.id) return;
    _clock?.cancel();
    final (score, total) = result;
    top();
    setState(() {
      phase = _Phase.done;
      paused = false;
      save = total > 0 ? _Save.pending : _Save.nothing;
    });
    if (total <= 0) return;
    onFinished();
    try {
      await study.record('Jeux', recordSubject, score.clamp(0, total), total);
      if (mounted && !ended) setState(() => save = _Save.done);
    } catch (_) {
      if (mounted && !ended) setState(() => save = _Save.failed);
    }
  }

  Future<void> _askLeave() async {
    if (_asking) return;
    if (strict && counting) pause();
    setState(() => _asking = true);
    final leave = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                scrollable: true,
                title: const Text('Quitter la partie ?'),
                content: const Text(
                    'Cette partie n’est pas finie. Son score ne sera pas enregistré.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Quitter la partie')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Continuer à jouer'))
                ]));
    if (!mounted) return;
    if (leave == true) {
      _clock?.cancel();
      setState(() => _leaving = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
    } else {
      setState(() => _asking = false);
    }
  }

  @override
  Widget build(BuildContext context) => Theme(
      data: _light,
      child: PopScope(
          canPop: phase != _Phase.playing || ended || _leaving,
          onPopInvokedWithResult: (did, _) {
            if (!did) _askLeave();
          },
          child: Builder(
              builder: (context) => Scaffold(
                  appBar: AppBar(title: Text(name), actions: [
                    if (phase == _Phase.playing && counting && !ended)
                      IconButton(
                          tooltip: paused ? 'Reprendre' : 'Mettre en pause',
                          onPressed: () =>
                              paused ? setState(() => paused = false) : pause(),
                          icon: Icon(paused
                              ? Icons.play_arrow_rounded
                              : Icons.pause_rounded))
                  ]),
                  body: SafeArea(
                      child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 680),
                              child: ended
                                  ? SingleChildScrollView(child: sessionOver())
                                  : switch (phase) {
                                      _Phase.intro => page([_intro(context)]),
                                      _Phase.playing => paused
                                          ? page([_pause()])
                                          : board(context),
                                      _Phase.done => page([_report(context)])
                                    })))))));

  Widget page(List<Widget> children) => SingleChildScrollView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: children));

  Widget _pause() => _panel([
        const Text('Partie en pause', style: _title),
        const SizedBox(height: 6),
        Text(pauseText, style: _text),
        _action('Reprendre la partie', () => setState(() => paused = false),
            icon: Icons.play_arrow_rounded)
      ]);

  Widget _intro(BuildContext context) {
    final extra = options(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(height: 150, child: _GameArt(art, radius: 24)),
      const SizedBox(height: 16),
      Semantics(header: true, child: Text(name, style: _title)),
      const SizedBox(height: 6),
      Text(rule, style: _text),
      if (extra != null) extra,
      if (seconds != null)
        Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: timed,
                onChanged: (v) => setState(() => timed = v),
                title: const Text('Jouer contre la montre'),
                subtitle: Text(timed ? timing : 'Sans limite de temps.'))),
      if (!ready)
        _panel([
          const Text(
              'Pas assez de questions courtes dans cette sélection pour ce jeu.',
              style: _strong)
        ]),
      _action('Commencer', ready ? start : null, icon: Icons.play_arrow_rounded)
    ]);
  }

  /// Avancement et temps restant de la manche.
  Widget progress(int done, int total, {String unit = 'question'}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, children: [
          Text(
              total > 0
                  ? '${unit[0].toUpperCase()}${unit.substring(1)} ${math.min(done + 1, total)} sur $total'
                  : _some(done, unit),
              style: _strong),
          if (counting)
            Text('${(leftMs / 1000).ceil()} s',
                semanticsLabel: '${(leftMs / 1000).ceil()} secondes restantes',
                style: _strong.copyWith(color: leftMs <= 10000 ? _berry : iris))
        ]),
        const SizedBox(height: 8),
        ExcludeSemantics(
            child: LinearProgressIndicator(
                value: counting ? leftMs / (seconds! * 1000) : done / total,
                minHeight: 8,
                borderRadius: BorderRadius.circular(8)))
      ]);

  Widget _report(BuildContext context) {
    final (score, total) = result;
    final all = learned;
    final errors = all.where((e) => !e.ok).toList();
    final good = all.where((e) => e.ok).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _panel([
        crown(context) ??
            Center(
                child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: total == 0 ? 0 : score / total),
                    duration: _ms(context, 800),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, child) =>
                        CustomPaint(painter: _RingPainter(v), child: child),
                    child: SizedBox.square(
                        dimension: 118,
                        child: Center(
                            child: FittedBox(
                                child: Padding(
                                    padding: const EdgeInsets.all(22),
                                    child: Text('$score / $total',
                                        style: _title))))))),
        const SizedBox(height: 12),
        Semantics(
            header: true,
            child: Text(
                closing ??
                    (total == 0
                        ? 'Aucune réponse donnée'
                        : score == total
                            ? 'Sans faute !'
                            : score * 2 >= total
                                ? 'Tu progresses !'
                                : 'Reprends les corrections, puis rejoue.'),
                style: _title)),
        const SizedBox(height: 6),
        Semantics(
            liveRegion: true,
            child: Text(
                switch (save) {
                  _Save.nothing => 'Rien n’est enregistré pour cette partie.',
                  _Save.pending => 'Enregistrement du score…',
                  _Save.done => offline
                      ? 'Score enregistré sur cet appareil.'
                      : 'Score enregistré.',
                  _Save.failed =>
                    'Enregistrement non confirmé. Lis tes corrections avant de quitter.'
                },
                style: _text)),
        _action('Rejouer', save == _Save.pending ? null : start,
            icon: Icons.replay_rounded),
        _action('Choisir un autre jeu', () => Navigator.of(context).maybePop(),
            icon: Icons.grid_view_rounded, quiet: true)
      ]),
      _panel([
        const Text('À retenir', style: _title),
        const SizedBox(height: 6),
        Text(advice, style: _text)
      ], color: const Color(0xfff4f1ff)),
      if (debrief(context) case final Widget extra) extra,
      for (final (heading, items) in [
        ('Erreurs corrigées', errors),
        ('Réussi', good)
      ])
        if (items.isNotEmpty) ...[
          Padding(
              padding: const EdgeInsets.only(top: 22),
              child: Semantics(
                  header: true,
                  child: Text('$heading · ${items.length}', style: _title))),
          for (final item in items)
            _panel([
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(
                    item.ok
                        ? Icons.check_circle_rounded
                        : Icons.replay_circle_filled,
                    semanticLabel: item.ok ? 'Réussi' : 'À revoir',
                    color: item.ok ? jade : _berry),
                const SizedBox(width: 10),
                Expanded(child: Text(item.question, style: _strong))
              ]),
              const SizedBox(height: 6),
              Text(item.answer, style: _strong.copyWith(color: jade)),
              if (item.note.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(item.note, style: _text)
              ]
            ])
        ]
    ]);
  }
}

/// Jeu alimenté par les questions d’une matière de la sélection.
abstract class _CourseGameState<T extends GameWidget> extends _GameState<T> {
  Map<String, List<Fact>> readBank();
  late final bank = readBank();
  late String subject = bank.containsKey(widget.subject)
      ? widget.subject
      : bank.isEmpty
          ? widget.subject
          : _pick(rng, bank.keys.toList());
  List<Fact> get facts => bank[subject] ?? const [];
  @override
  bool get ready => bank.isNotEmpty;
  @override
  String get recordSubject => subject;
  @override
  Widget? options(BuildContext context) => bank.isEmpty
      ? null
      : Padding(
          padding: const EdgeInsets.only(top: 16),
          child: bank.length == 1
              ? Text('Matière · $subject', style: _strong)
              : DropdownButtonFormField<String>(
                  initialValue: subject,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Matière'),
                  items: [
                    for (final s in bank.keys.toList()..sort())
                      DropdownMenuItem(
                          value: s,
                          child: Text(s, overflow: TextOverflow.ellipsis))
                  ],
                  onChanged: (s) => setState(() => subject = s ?? subject)));
}

/// Salle de jeux : [rows] sont les leçons déjà filtrées pour le parcours.
class GamesHub extends StatefulWidget {
  const GamesHub(
      {super.key, required this.rows, required this.subject, this.random});
  final List<Map<String, dynamic>> rows;
  final String subject;
  final math.Random? random;
  @override
  State<GamesHub> createState() => _GamesHubState();
}

/// Vignette d’un jeu, inactive si [onTap] est nul.
Widget _gameTile(_Art art, Widget words, VoidCallback? onTap,
        {Color color = Colors.white}) =>
    Material(
        color: onTap != null ? color : const Color(0xfff2f2f6),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: const BorderSide(color: edge)),
        child: InkWell(
            onTap: onTap,
            child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  SizedBox(
                      width: 84,
                      height: 84,
                      child: Opacity(
                          opacity: onTap != null ? 1 : .45,
                          child: _GameArt(art, radius: 18))),
                  const SizedBox(width: 14),
                  Expanded(child: words)
                ]))));

List<Widget> _tileRows(List<Widget> tiles, bool wide) {
  final step = wide ? 2 : 1;
  return [
    for (int i = 0; i < tiles.length; i += step)
      Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: wide
              ? IntrinsicHeight(
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                      Expanded(child: tiles[i]),
                      const SizedBox(width: 12),
                      Expanded(
                          child: i + 1 < tiles.length
                              ? tiles[i + 1]
                              : const SizedBox())
                    ]))
              : tiles[i])
  ];
}

typedef _Entry = ({
  _Art art,
  String name,
  String goal,
  String? missing,
  Widget Function() open
});

class _GamesHubState extends State<GamesHub> with _Session<GamesHub> {
  late final List<_Entry> course = _course();
  late final List<_Entry> maths = _maths();
  List<Book> books = const [];

  @override
  void initState() {
    super.initState();
    _shelve();
  }

  /// La carte des livres n’apparaît que si un livre du niveau existe.
  Future<void> _shelve() async {
    final exam = study.exam, series = study.series;
    if (exam.isEmpty) return;
    try {
      final all = await loadLibrary(exam);
      if (!mounted || ended) return;
      setState(() => books = booksFor(all, exam, series));
    } catch (_) {
      // Sans livre lisible, les autres jeux restent proposés.
    }
  }

  bool get everything => widget.subject == 'Toutes les matières';

  List<_Entry> _course() {
    final rows = widget.rows, subject = widget.subject, random = widget.random;
    Widget quiz() => Practice(rows: rows, kind: 'Jeux', subject: subject);
    final duos = pairGame(rows, subject);
    return [
      (
        art: _Art.memory,
        name: 'Mémo',
        goal: 'Retrouve chaque réponse et fixe-la en mémoire.',
        missing: memoryBank(rows).isEmpty
            ? 'Il faut au moins $memoryLeast questions à réponse courte.'
            : null,
        open: () => MemoryGame(rows: rows, subject: subject, random: random)
      ),
      (
        art: _Art.word,
        name: 'Le mot mystère',
        goal: 'Retrouve le vocabulaire du cours, lettre par lettre.',
        missing: wordBank(rows).isEmpty
            ? 'Il faut au moins $wordLeast réponses en un mot.'
            : null,
        open: () => WordGame(rows: rows, subject: subject, random: random)
      ),
      (
        art: _Art.claims,
        name: 'Vrai ou faux ?',
        goal: 'Juge vite une réponse et comprends pourquoi.',
        missing: claimBank(rows).isEmpty
            ? 'Il faut au moins $claimLeast questions à choix sans piège de formulation.'
            : null,
        open: () => ClaimGame(rows: rows, subject: subject, random: random)
      ),
      (
        art: _Art.orion,
        name: 'Cap sur Orion',
        goal: 'Réponds au quiz et fais avancer la fusée.',
        missing: PracticeQuestion.read(rows).isEmpty
            ? 'Aucune question dans cette sélection.'
            : null,
        open: quiz
      ),
      (
        art: _Art.pairs,
        name: 'Les duos',
        goal: 'Associe les questions de tes fiches aux bonnes réponses.',
        missing: duos == null ? 'Il faut au moins deux fiches.' : null,
        open: () => duos!
      ),
    ];
  }

  List<_Entry> _maths() {
    final rows = widget.rows, subject = widget.subject, random = widget.random;
    return [
      (
        art: _Art.calc,
        name: 'Calcul éclair',
        goal: 'Signes, priorités, fractions, pourcentages et puissances.',
        missing: null,
        open: () => CalcGame(rows: rows, subject: subject, random: random)
      ),
      (
        art: _Art.order,
        name: 'L’ordre juste',
        goal: hasHistory(rows)
            ? 'Range des nombres, des étapes d’équation ou des dates.'
            : 'Range des nombres ou les étapes d’une équation.',
        missing: null,
        open: () => OrderGame(rows: rows, subject: subject, random: random)
      ),
      (
        art: _Art.balance,
        name: 'La balance',
        goal: 'Résous une équation en gardant l’équilibre.',
        missing: null,
        open: () => BalanceGame(rows: rows, subject: subject, random: random)
      ),
    ];
  }

  void play(_Entry entry) {
    if (ended) return;
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => entry.open()));
  }

  Widget tile(_Entry e, _Entry fallback) {
    final open = e.missing == null;
    final words = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(e.name, style: _title.copyWith(fontSize: 18)),
          const SizedBox(height: 4),
          Text(open ? e.goal : e.missing!, style: _text),
          if (!open)
            TextButton(
                style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: EdgeInsets.zero,
                    alignment: Alignment.centerLeft),
                onPressed: () => play(fallback),
                child: Text('Jouer plutôt à ${fallback.name}'))
        ]);
    return _gameTile(e.art, words, open ? () => play(e) : null);
  }

  Widget _shelf() => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: _gameTile(
          _Art.books,
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Jouer avec les livres', style: _title.copyWith(fontSize: 18)),
            const SizedBox(height: 4),
            const Text(
                'Cinq jeux chronométrés avec les questions, les méthodes et le vocabulaire de tes livres.',
                style: _text)
          ]), () {
        if (ended) return;
        Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => BookGames(
                books: books,
                level: study.exam,
                series: study.series,
                subject: everything ? null : widget.subject)));
      }, color: const Color(0xfff4f1ff)));

  Widget section(String heading, List<_Entry> entries, bool wide) {
    final fallback = [...course, ...maths].firstWhere((e) => e.missing == null);
    final list = [
      ...entries.where((e) => e.missing == null),
      ...entries.where((e) => e.missing != null)
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
          padding: const EdgeInsets.fromLTRB(2, 20, 2, 10),
          child: Semantics(header: true, child: Text(heading, style: _title))),
      ..._tileRows([for (final e in list) tile(e, fallback)], wide)
    ]);
  }

  @override
  Widget build(BuildContext context) => Theme(
      data: _light,
      child: Scaffold(
          appBar: AppBar(title: const Text('Salle de jeux')),
          body: SafeArea(
              child: ended
                  ? Center(child: SingleChildScrollView(child: sessionOver()))
                  : LayoutBuilder(
                      builder: (context, box) => Center(
                          child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 920),
                              child: SingleChildScrollView(
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 4, 16, 24),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        if (books.isNotEmpty) _shelf(),
                                        section(
                                            'Avec tes cours · ${widget.subject}',
                                            course,
                                            box.maxWidth >= 720),
                                        section(
                                            'Calcul et logique · Mathématiques',
                                            maths,
                                            box.maxWidth >= 720)
                                      ]))))))));
}
