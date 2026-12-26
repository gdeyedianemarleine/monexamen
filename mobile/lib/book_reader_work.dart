import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'book_reader_blocks.dart';
import 'books_model.dart';
import 'design.dart';
import 'library_progress.dart';
import 'study.dart';

const exerciseLevels = {
  1: ('Niveau 1', 'Fixation'),
  2: ('Niveau 2', 'Renforcement'),
  3: ('Niveau 3', 'Approfondissement'),
};

String points(int n) => n > 1 ? '$n points' : '$n point';

/// Toutes les questions du chapitre, par niveau, corrigées une à une.
class ChapterExercises extends StatefulWidget {
  const ChapterExercises(this.book, this.chapter, {super.key});
  final Book book;
  final Chapter chapter;
  @override
  State<ChapterExercises> createState() => _ChapterExercisesState();
}

class _ChapterExercisesState extends State<ChapterExercises> {
  int attempt = 0;
  bool sending = false;

  Chapter get chapter => widget.chapter;
  List<Exercise> get automatic => [
        for (final e in chapter.exercises)
          if (e.automatic) e
      ];
  Map<String, String> get given =>
      bookProgress.of(chapter.id)?.given ?? const {};
  int get total => automatic.fold(0, (n, e) => n + e.points);
  int get score => automatic.fold(
      0,
      (n, e) =>
          n + (isRight(e, given[e.id], widget.book.subject) ? e.points : 0));
  bool get complete => automatic.every((e) => given.containsKey(e.id));

  void answer(Exercise e, String value) {
    if (given.containsKey(e.id)) return;
    setState(
        () => bookProgress.change(chapter.id, (m) => m.given[e.id] = value));
    if (complete) record();
  }

  Future<void> record() async {
    if (sending || bookProgress.of(chapter.id)?.recorded == true) return;
    setState(() => sending = true);
    try {
      await study.record('Exercices', widget.book.subject, score, total);
      bookProgress.change(chapter.id, (m) => m.recorded = true);
    } catch (_) {
      // Le bouton de reprise reste proposé.
    }
    if (mounted) setState(() => sending = false);
  }

  void restart() => setState(() {
        attempt++;
        bookProgress.change(
            chapter.id,
            (m) => m
              ..recorded = false
              ..given.clear());
      });

  @override
  Widget build(BuildContext context) {
    final done = automatic.where((e) => given.containsKey(e.id)).length;
    final recorded = bookProgress.of(chapter.id)?.recorded ?? false;
    final failed = complete && !recorded && !sending;
    var number = 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text(
          'Réponds sans regarder le cours, puis lis l’explication. Les questions à rédiger se font sur ton cahier.',
          style: bookText),
      if (automatic.isNotEmpty) ...[
        const SizedBox(height: 14),
        LinearProgressIndicator(
            value: done / automatic.length,
            semanticsLabel: 'Questions corrigées'),
        const SizedBox(height: 7),
        Text(
            '$done sur ${automatic.length} ${automatic.length > 1 ? 'questions corrigées' : 'question corrigée'} · $score sur ${points(total)}',
            style: const TextStyle(
                color: bookMuted, fontSize: 15, fontWeight: FontWeight.w600)),
      ],
      for (final level in exerciseLevels.entries)
        if (chapter.exercises.any((e) => e.level == level.key)) ...[
          const SizedBox(height: 28),
          BookHeading('${level.value.$1} · ${level.value.$2}', size: 19),
          for (final e in chapter.exercises)
            if (e.level == level.key) ...[
              const SizedBox(height: 14),
              ExerciseCard(
                  key: ValueKey((e.id, attempt)),
                  number: ++number,
                  exercise: e,
                  subject: widget.book.subject,
                  given: given[e.id],
                  onAnswer: (v) => answer(e, v))
            ]
        ],
      if (automatic.isNotEmpty && complete) ...[
        const SizedBox(height: 24),
        Semantics(
            liveRegion: true,
            container: true,
            child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                    color: ink, borderRadius: BorderRadius.circular(22)),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Ton résultat : $score sur $total',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(
                          failed
                              ? 'Le score n’a pas pu être enregistré.'
                              : sending
                                  ? 'Enregistrement du score…'
                                  : 'Score ajouté à ta progression.',
                          style: const TextStyle(
                              color: Color(0xffdedaf0), height: 1.4)),
                    ]))),
        const SizedBox(height: 10),
        Wrap(spacing: 10, runSpacing: 8, children: [
          if (failed)
            FilledButton.icon(
                onPressed: record,
                icon: const Icon(Icons.sync_rounded),
                label: const Text('Réessayer l’enregistrement')),
          OutlinedButton.icon(
              onPressed: sending ? null : restart,
              icon: const Icon(Icons.replay_rounded),
              label: const Text('Recommencer les exercices'))
        ])
      ],
    ]);
  }
}

class ExerciseCard extends StatefulWidget {
  const ExerciseCard(
      {super.key,
      required this.number,
      required this.exercise,
      required this.subject,
      required this.given,
      required this.onAnswer});
  final int number;
  final Exercise exercise;
  final String subject;
  final String? given;
  final ValueChanged<String> onAnswer;
  @override
  State<ExerciseCard> createState() => _ExerciseCardState();
}

class _ExerciseCardState extends State<ExerciseCard> {
  late final field = TextEditingController(text: widget.given);
  bool hint = false, solution = false, empty = false;
  Exercise get e => widget.exercise;
  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  void check() {
    if (field.text.trim().isEmpty) {
      setState(() => empty = true);
      return;
    }
    FocusScope.of(context).unfocus();
    widget.onAnswer(field.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final given = widget.given, answered = given != null;
    final right = answered && isRight(e, given, widget.subject);
    return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: edge, width: 1.5),
            borderRadius: BorderRadius.circular(20)),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
              'Exercice ${widget.number} · ${points(e.points)}${e.automatic ? '' : ' · À rédiger'}',
              style: const TextStyle(
                  color: Color(0xff4b2fd0),
                  fontSize: 14,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 7),
          Text(e.text, style: bookText.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          if (e.options.isNotEmpty)
            for (final option in e.options) ...[
              _Option(
                  option: option,
                  answered: answered,
                  chosen: option == given,
                  right: option == e.answer,
                  onTap: () => widget.onAnswer(option)),
              const SizedBox(height: 8)
            ]
          else if (e.kind == 'gap') ...[
            TextField(
                controller: field,
                enabled: !answered,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => check(),
                onChanged: (_) {
                  if (empty) setState(() => empty = false);
                },
                style: const TextStyle(color: ink, fontSize: 17),
                decoration: InputDecoration(
                    labelText: 'Ta réponse',
                    errorText:
                        empty ? 'Écris une réponse avant de vérifier.' : null)),
            if (!answered) ...[
              const SizedBox(height: 10),
              FilledButton(
                  onPressed: check, child: const Text('Vérifier ma réponse'))
            ]
          ],
          if (e.hint.isNotEmpty && !answered && !solution) ...[
            if (hint)
              Semantics(
                  liveRegion: true,
                  child: Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 4),
                      child: _Note(Icons.lightbulb_outline_rounded, 'Indice',
                          [e.hint], bookRust, const Color(0xfffff6e0))))
            else
              Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                      onPressed: () => setState(() => hint = true),
                      icon: const Icon(Icons.lightbulb_outline_rounded),
                      label: const Text('Voir un indice')))
          ],
          if (answered)
            Semantics(
                liveRegion: true,
                container: true,
                child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: _Note(
                        right
                            ? Icons.check_circle_rounded
                            : Icons.highlight_off_rounded,
                        right
                            ? 'Réponse juste'
                            : 'À revoir · Réponse attendue : ${e.answer}',
                        [e.feedback, ...e.solution],
                        right
                            ? const Color(0xff056158)
                            : const Color(0xffa01f45),
                        right
                            ? const Color(0xffe8f7f3)
                            : const Color(0xfffdeef3)))),
          if (!e.automatic)
            if (solution)
              Semantics(
                  liveRegion: true,
                  container: true,
                  child: _Note(Icons.fact_check_outlined, 'Corrigé', e.solution,
                      const Color(0xff056158), const Color(0xffe8f7f3)))
            else
              OutlinedButton.icon(
                  onPressed: () => setState(() => solution = true),
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('Comparer avec le corrigé')),
        ]));
  }
}

class _Note extends StatelessWidget {
  const _Note(this.icon, this.title, this.lines, this.tone, this.color);
  final IconData icon;
  final String title;
  final List<String> lines;
  final Color tone, color;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(14),
      decoration:
          BoxDecoration(color: color, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: tone, size: 21),
          const SizedBox(width: 8),
          Expanded(
              child: Text(title,
                  style: TextStyle(
                      color: tone,
                      fontSize: 15.5,
                      height: 1.35,
                      fontWeight: FontWeight.w800)))
        ]),
        for (final l in lines) ...[
          const SizedBox(height: 6),
          Text(l, style: bookText.copyWith(fontSize: 16, height: 1.45))
        ]
      ]));
}

class _Option extends StatelessWidget {
  const _Option(
      {required this.option,
      required this.answered,
      required this.chosen,
      required this.right,
      required this.onTap});
  final String option;
  final bool answered, chosen, right;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final good = answered && right, bad = answered && chosen && !right;
    final tone = good
        ? const Color(0xff056158)
        : bad
            ? const Color(0xffa01f45)
            : const Color(0xffc9cfe0);
    return Semantics(
        button: true,
        enabled: !answered,
        selected: chosen,
        label: [
          option,
          if (chosen) 'ta réponse',
          if (good) 'réponse attendue',
        ].join(', '),
        excludeSemantics: true,
        onTap: answered ? null : onTap,
        child: Material(
            color: good
                ? const Color(0xffe8f7f3)
                : bad
                    ? const Color(0xfffdeef3)
                    : Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: tone, width: good || bad ? 2 : 1.3)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
                onTap: answered ? null : onTap,
                child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 50),
                    child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 11),
                        child: Row(children: [
                          Expanded(
                              child: Text(option,
                                  style: bookText.copyWith(
                                      fontSize: 16, height: 1.4))),
                          if (good || bad) ...[
                            const SizedBox(width: 10),
                            Icon(
                                good
                                    ? Icons.check_circle_rounded
                                    : Icons.highlight_off_rounded,
                                color: tone)
                          ]
                        ]))))));
  }
}

// -------------------------------------------------------------- Évaluation

/// Compte à rebours facultatif. Il survit au changement de page du lecteur.
class EvaluationClock extends ChangeNotifier {
  EvaluationClock(this.minutes) : left = Duration(minutes: minutes);
  final int minutes;
  Duration left;
  DateTime? _end;
  Timer? _tick;
  bool get running => _end != null;
  bool get over => left <= Duration.zero;
  bool get started => running || left < Duration(minutes: minutes);

  void toggle() {
    if (running) {
      _measure();
      _stop();
    } else {
      if (over) left = Duration(minutes: minutes);
      _end = DateTime.now().add(left);
      _tick = Timer.periodic(const Duration(seconds: 1), (_) => _measure());
    }
    notifyListeners();
  }

  void reset() {
    _stop();
    left = Duration(minutes: minutes);
    notifyListeners();
  }

  void _stop() {
    _tick?.cancel();
    _tick = _end = null;
  }

  void _measure() {
    if (_end == null) return;
    left = _end!.difference(DateTime.now());
    if (over) {
      left = Duration.zero;
      _stop();
    }
    notifyListeners();
  }

  String get label {
    final s = (left.inMilliseconds / 1000).ceil();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}

class ChapterEvaluation extends StatefulWidget {
  const ChapterEvaluation(this.chapter, this.clock, {super.key});
  final Chapter chapter;
  final EvaluationClock clock;
  @override
  State<ChapterEvaluation> createState() => _ChapterEvaluationState();
}

class _ChapterEvaluationState extends State<ChapterEvaluation> {
  Evaluation get test => widget.chapter.evaluation;
  void edit(void Function(ChapterMark) f) =>
      setState(() => bookProgress.change(widget.chapter.id, f));

  @override
  Widget build(BuildContext context) {
    final mark = bookProgress.of(widget.chapter.id);
    final shown = mark?.corrected ?? false;
    final marks = mark?.marks ?? const <int, int>{};
    final rated = marks.length == test.questions.length;
    final note = marks.values.fold(0, (a, b) => a + b);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
          'Durée conseillée : ${test.minutes} minutes · ${points(test.total)}. Compose sur ton cahier, comme en classe.',
          style:
              const TextStyle(color: bookMuted, fontSize: 15.5, height: 1.45)),
      if (!shown) ...[const SizedBox(height: 12), _Clock(widget.clock)],
      const SizedBox(height: 18),
      Text(test.context, style: bookText),
      for (final (i, q) in test.questions.indexed) ...[
        const SizedBox(height: 22),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: BookHeading('Question ${i + 1}', size: 17.5)),
          const SizedBox(width: 8),
          Text(points(q.points),
              style: const TextStyle(
                  color: Color(0xff4b2fd0),
                  fontSize: 15,
                  height: 1.4,
                  fontWeight: FontWeight.w700))
        ]),
        const SizedBox(height: 5),
        Text(q.text, style: bookText),
        if (shown) ...[
          const SizedBox(height: 10),
          _Note(Icons.fact_check_outlined, 'Corrigé', q.solution,
              const Color(0xff056158), const Color(0xffe8f7f3)),
          const SizedBox(height: 6),
          _Marker(
              question: i + 1,
              max: q.points,
              value: marks[i],
              onChanged: (v) => edit((m) => m.marks[i] = v))
        ]
      ],
      const SizedBox(height: 26),
      if (!shown)
        FilledButton.icon(
            onPressed: () {
              if (widget.clock.running) widget.clock.toggle();
              edit((m) => m.corrected = true);
            },
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('Voir le corrigé et me noter'))
      else ...[
        Semantics(
            liveRegion: true,
            container: true,
            child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                    color: ink, borderRadius: BorderRadius.circular(22)),
                child: Text(
                    rated
                        ? 'Ton auto-évaluation : $note sur ${test.total}'
                        : 'Donne-toi des points à chaque question. Pour l’instant : $note sur ${test.total}.',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        height: 1.35,
                        fontWeight: FontWeight.w700)))),
        const SizedBox(height: 8),
        const Text(
            'Cette note vient de toi. Elle aide à voir ce qui reste à travailler et ne compte pas dans tes scores.',
            style: TextStyle(color: bookMuted, height: 1.45)),
        Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
                onPressed: () {
                  widget.clock.reset();
                  edit((m) => m
                    ..corrected = false
                    ..marks.clear());
                },
                icon: const Icon(Icons.replay_rounded),
                label: const Text('Refaire l’évaluation')))
      ]
    ]);
  }
}

class _Clock extends StatelessWidget {
  const _Clock(this.clock);
  final EvaluationClock clock;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: clock,
      builder: (context, _) => Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          decoration: BoxDecoration(
              color: const Color(0xfff5f5fa),
              borderRadius: BorderRadius.circular(18)),
          child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.timer_outlined, color: iris),
                  const SizedBox(width: 8),
                  Flexible(
                      child: Semantics(
                          liveRegion: clock.over,
                          child: Text(
                              clock.over
                                  ? 'Temps écoulé'
                                  : clock.started
                                      ? clock.label
                                      : 'Chronomètre facultatif',
                              style: const TextStyle(
                                  color: ink,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [
                                    FontFeature.tabularFigures()
                                  ]))))
                ]),
                TextButton(
                    onPressed: clock.toggle,
                    child: Text(clock.running
                        ? 'Mettre en pause'
                        : clock.over
                            ? 'Relancer'
                            : clock.started
                                ? 'Reprendre'
                                : 'Lancer ${clock.minutes} min'))
              ])));
}

class _Marker extends StatelessWidget {
  const _Marker(
      {required this.question,
      required this.max,
      required this.value,
      required this.onChanged});
  final int question, max;
  final int? value;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            const Text('Je me donne',
                style: TextStyle(color: ink, fontSize: 15.5)),
            Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                  tooltip: 'Retirer un point à la question $question',
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: value == 0
                      ? null
                      : () => onChanged(math.max(0, (value ?? 1) - 1)),
                  icon: const Icon(Icons.remove_circle_outline_rounded,
                      color: iris)),
              Semantics(
                  liveRegion: value != null,
                  label: value == null
                      ? 'Question $question non notée, sur $max'
                      : 'Question $question : $value sur $max',
                  excludeSemantics: true,
                  child: Text('${value ?? '–'} / $max',
                      style: const TextStyle(
                          color: ink,
                          fontSize: 17,
                          fontWeight: FontWeight.w800))),
              IconButton(
                  tooltip: 'Ajouter un point à la question $question',
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: value == max
                      ? null
                      : () => onChanged(math.min(max, (value ?? 0) + 1)),
                  icon:
                      const Icon(Icons.add_circle_outline_rounded, color: iris))
            ])
          ]);
}
