import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'book_exam.dart';
import 'book_games.dart';
import 'book_reader_blocks.dart';
import 'book_reader_work.dart';
import 'books_model.dart';
import 'capsules.dart' show CapsuleView, capsuleById;
import 'design.dart';
import 'leave_guard.dart';
import 'library_covers.dart';
import 'library_progress.dart';
import 'library_scope.dart';
import 'series.dart' show matchesSeries;
import 'workshops.dart' show workshopRows;

typedef _Row = Map<String, dynamic>;

Future<Map<String, _Row>>? _curriculum;

/// Groupes de notions de la progression, par identifiant.
Future<Map<String, _Row>> curriculumGroups() => _curriculum ??= () async {
      try {
        final data = jsonDecode(await rootBundle
            .loadString('assets/curriculum.json', cache: false));
        return {
          for (final g in (data['progression'] as List).cast<_Row>())
            g['id'] as String: g
        };
      } catch (_) {
        _curriculum = null;
        rethrow;
      }
    }();

/// Un chapitre se lit page après page, comme dans un livre.
class ChapterReader extends StatefulWidget {
  const ChapterReader(
      {super.key,
      required this.scope,
      required this.book,
      required this.chapter,
      this.page});
  final LibraryScope scope;
  final Book book;
  final Chapter chapter;

  /// Identifiant de page ; sans lui, la lecture reprend où elle s’est arrêtée.
  final String? page;
  @override
  State<ChapterReader> createState() => _ChapterReaderState();
}

class _ChapterReaderState extends State<ChapterReader> {
  late final chapters = widget.book.chaptersFor(widget.scope.series);
  late Chapter chapter = widget.chapter;
  late EvaluationClock clock = EvaluationClock(chapter.evaluation.minutes);
  late List<BookPageRef> pages = pagesOf(chapter);
  int index = 0;
  ScrollController scroll = ScrollController();
  final keyboard = FocusNode();

  int get number => chapters.indexWhere((c) => c.id == chapter.id) + 1;
  Chapter? get following => number < chapters.length ? chapters[number] : null;

  @override
  void initState() {
    super.initState();
    index = startOf(widget.page);
    WidgetsBinding.instance.addPostFrameCallback((_) => resume());
  }

  int startOf(String? asked) {
    final id = asked ?? bookProgress.of(chapter.id)?.page;
    final found = pages.indexWhere((p) => p.id == id);
    // Un chapitre terminé se relit depuis le début.
    return found < 0 || asked == null && found == pages.length - 1 ? 0 : found;
  }

  Future<void> resume() async {
    await bookProgress.load();
    if (!mounted) return;
    if (widget.page == null && index == 0) {
      setState(() => index = startOf(null));
    }
    bookProgress.open(chapter, pages[index].id);
  }

  @override
  void dispose() {
    clock.dispose();
    scroll.dispose();
    keyboard.dispose();
    super.dispose();
  }

  void turn(int page) {
    if (page < 0 || page >= pages.length) return;
    FocusScope.of(context).unfocus();
    final old = scroll;
    setState(() {
      index = page;
      scroll = ScrollController();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    bookProgress.open(chapter, pages[page].id);
    keyboard.requestFocus();
  }

  void openChapter(Chapter next) {
    final old = clock;
    chapter = next;
    pages = pagesOf(next);
    clock = EvaluationClock(next.evaluation.minutes);
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    turn(startOf(null));
  }

  KeyEventResult key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || !node.hasPrimaryFocus) {
      return KeyEventResult.ignored;
    }
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowRight => 1,
      LogicalKeyboardKey.arrowLeft => -1,
      _ => 0,
    };
    if (step == 0) return KeyEventResult.ignored;
    turn(index + step);
    return KeyEventResult.handled;
  }

  Future<void> sheet(Widget Function(BuildContext) builder) =>
      showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
              ? AnimationStyle.noAnimation
              : null,
          builder: (ctx) => SafeArea(
              child: ConstrainedBox(
                  constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * .8),
                  child: builder(ctx))));

  void openContents() => sheet((ctx) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
      child: contents(() => Navigator.pop(ctx))));

  void openSizes() => sheet((_) => ListenableBuilder(
      listenable: bookProgress,
      builder: (context, _) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const BookHeading('Taille du texte'),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final (i, name) in BookProgress.sizeNames.indexed)
                    ChoiceChip(
                        label: Text(name),
                        selected: bookProgress.size == i,
                        onSelected: (_) => bookProgress.resize(i))
                ]),
                const SizedBox(height: 16),
                MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: readerScale(context)),
                    child: const Text(
                        'Lis cette phrase : si elle est nette sans effort, la taille est bonne.',
                        style: bookText))
              ]))));

  TextScaler readerScale(BuildContext context) =>
      TextScaler.linear(MediaQuery.textScalerOf(context).scale(16) /
          16 *
          BookProgress.sizes[bookProgress.size]);

  Widget contents(VoidCallback? close) => ListenableBuilder(
      listenable: bookProgress,
      builder: (context, _) {
        final read = bookProgress.of(chapter.id)?.read ?? const <String>{};
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                  padding: EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: BookHeading('Sommaire du chapitre', size: 18)),
              for (final (i, p) in pages.indexed)
                Semantics(
                    selected: i == index,
                    child: ListTile(
                        minTileHeight: 48,
                        selected: i == index,
                        selectedTileColor: const Color(0xfff0edff),
                        selectedColor: const Color(0xff4b2fd0),
                        leading: SizedBox(
                            width: 24,
                            child: read.contains(p.id)
                                ? const Icon(Icons.check_rounded,
                                    size: 21,
                                    color: jade,
                                    semanticLabel: 'Page lue')
                                : Text('${i + 1}',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        color: bookMuted, fontSize: 14))),
                        title: Text(p.title,
                            style: TextStyle(
                                fontSize: 15.5,
                                color: ink,
                                fontWeight: i == index
                                    ? FontWeight.w800
                                    : FontWeight.w500)),
                        onTap: () {
                          close?.call();
                          turn(i);
                        }))
            ]);
      });

  @override
  Widget build(BuildContext context) {
    final page = pages[index], size = MediaQuery.sizeOf(context);
    final large = size.width >= 1000;
    final last = index == pages.length - 1;
    return ListenableBuilder(
        listenable: Listenable.merge([clock, bookProgress]),
        builder: (context, child) => LeaveGuard(
            what: 'évaluation',
            active: clock.started &&
                !clock.over &&
                bookProgress.of(chapter.id)?.corrected != true,
            message: 'Le chronomètre repartira de zéro la prochaine fois.',
            child: child!),
        child: Scaffold(
            backgroundColor: large ? const Color(0xffeeedf4) : Colors.white,
            appBar: AppBar(
                backgroundColor: Colors.white,
                title: Text('Chapitre $number'),
                shape: const Border(bottom: BorderSide(color: edge)),
                actions: [
                  IconButton(
                      tooltip: 'Régler la taille du texte',
                      onPressed: openSizes,
                      icon: const Icon(Icons.text_fields_rounded)),
                  if (!large)
                    IconButton(
                        tooltip: 'Sommaire du chapitre',
                        onPressed: openContents,
                        icon: const Icon(Icons.toc_rounded)),
                  const SizedBox(width: 4),
                ]),
            body: SafeArea(
                bottom: false,
                child: Focus(
                    focusNode: keyboard,
                    autofocus: true,
                    onKeyEvent: key,
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (large)
                            Material(
                                color: Colors.white,
                                child: SizedBox(
                                    width: 290,
                                    child: SingleChildScrollView(
                                        padding: const EdgeInsets.fromLTRB(
                                            10, 24, 10, 24),
                                        child: contents(null)))),
                          Expanded(
                              child: Scrollbar(
                                  controller: scroll,
                                  child: SingleChildScrollView(
                                      key: ValueKey((chapter.id, page.id)),
                                      controller: scroll,
                                      child: Center(
                                          child: ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                  maxWidth: 740),
                                              child: sheetOfPaper(
                                                  large, page)))))),
                        ]))),
            bottomNavigationBar: ColoredBox(
                color: Colors.white,
                child: SafeArea(
                    top: false,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      ExcludeSemantics(
                          child: LinearProgressIndicator(
                              minHeight: 3,
                              borderRadius: BorderRadius.zero,
                              value: (index + 1) / pages.length)),
                      Padding(
                          padding: const EdgeInsets.fromLTRB(8, 7, 12, 7),
                          child: Center(
                              heightFactor: 1,
                              child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 740),
                                  child: Row(children: [
                                    IconButton(
                                        tooltip: 'Page précédente',
                                        constraints: const BoxConstraints(
                                            minWidth: 48, minHeight: 48),
                                        onPressed: index == 0
                                            ? null
                                            : () => turn(index - 1),
                                        icon: const Icon(
                                            Icons.arrow_back_rounded)),
                                    Expanded(
                                        child: Semantics(
                                            label:
                                                'Page ${index + 1} sur ${pages.length}',
                                            excludeSemantics: true,
                                            child: Text(
                                                '${index + 1} / ${pages.length}',
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                    color: bookMuted,
                                                    fontWeight: FontWeight.w700,
                                                    fontFeatures: [
                                                      FontFeature
                                                          .tabularFigures()
                                                    ])))),
                                    Tooltip(
                                        message: last
                                            ? 'Fermer le chapitre'
                                            : 'Page suivante',
                                        child: FilledButton(
                                            onPressed: last
                                                ? () =>
                                                    Navigator.maybePop(context)
                                                : () => turn(index + 1),
                                            child: Text(last
                                                ? 'Terminer'
                                                : 'Continuer')))
                                  ]))))
                    ])))));
  }

  Widget sheetOfPaper(bool large, BookPageRef page) {
    final narrow = MediaQuery.sizeOf(context).width < 360;
    final body = Padding(
        padding: large
            ? const EdgeInsets.fromLTRB(58, 36, 58, 52)
            : EdgeInsets.fromLTRB(narrow ? 16 : 20, 16, narrow ? 16 : 20, 36),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (index > 0) ...[
            // Titre courant : le chapitre en tête de chaque page.
            Text(chapter.title,
                style: const TextStyle(
                    color: bookMuted,
                    fontSize: 13.5,
                    height: 1.3,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Container(height: 1, color: edge),
            const SizedBox(height: 20),
          ],
          content(page),
        ]));
    return ListenableBuilder(
        listenable: bookProgress,
        child: Reveal(
            key: ValueKey((chapter.id, page.id)), millis: 240, child: body),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: readerScale(context)),
            child: large
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: DecoratedBox(
                        decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(color: edge),
                            borderRadius: BorderRadius.circular(6)),
                        child: child))
                : child!));
  }

  Widget content(BookPageRef page) {
    final heading = BookHeading(page.title, size: 26);
    Widget column(List<Widget> children) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
    if (page.section case final int s) {
      final finder = TermFinder(chapter.glossary);
      final capsule = s == 0 && chapter.capsule != null
          ? capsuleById(chapter.capsule!)
          : null;
      return column([
        heading,
        for (final b in chapter.sections[s].blocks) ...[
          SizedBox(height: b.type == 'p' ? 16 : 20),
          BookBlockView(b, finder)
        ],
        if (capsule != null) ...[
          const SizedBox(height: 28),
          const BookHeading('Vois-le en mouvement', size: 19),
          const SizedBox(height: 12),
          CapsuleView(capsule, key: ValueKey('capsule-${capsule.id}'))
        ],
      ]);
    }
    return switch (page.id) {
      'ouverture' => _Opening(widget.book, chapter, number),
      'retenir' =>
        column([heading, const SizedBox(height: 18), _Keep(chapter)]),
      'exercices' => column([
          heading,
          const SizedBox(height: 14),
          ChapterExercises(widget.book, chapter, key: ValueKey(chapter.id))
        ]),
      'evaluation' => column([
          heading,
          const SizedBox(height: 14),
          ChapterEvaluation(chapter, clock, key: ValueKey(chapter.id))
        ]),
      _ => column([
          heading,
          const SizedBox(height: 14),
          _Further(widget.scope, widget.book, chapter,
              next: following,
              onNext: () => openChapter(following!),
              key: ValueKey(chapter.id))
        ]),
    };
  }
}

class _Opening extends StatelessWidget {
  const _Opening(this.book, this.chapter, this.number);
  final Book book;
  final Chapter chapter;
  final int number;
  @override
  Widget build(BuildContext context) {
    final color = subjectColor(book.subject);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
          decoration: BoxDecoration(
              color: color, borderRadius: BorderRadius.circular(22)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${book.subject} · Chapitre $number',
                style: const TextStyle(
                    color: sun,
                    fontSize: 14,
                    height: 1.3,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Semantics(
                header: true,
                child: WholeWords(chapter.title,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 27,
                        height: 1.14,
                        letterSpacing: -.5,
                        fontWeight: FontWeight.w800))),
            const SizedBox(height: 10),
            Text(chapter.theme,
                style: const TextStyle(
                    color: Color(0xe6ffffff), fontSize: 15, height: 1.35)),
          ])),
      const SizedBox(height: 28),
      const BookHeading('Ce que tu vas savoir faire', size: 19),
      const SizedBox(height: 10),
      BookTable([
        const ['Habiletés', 'Contenus'],
        for (final s in chapter.skills) [s.verb, s.content]
      ]),
      const SizedBox(height: 28),
      const BookHeading('Situation d’apprentissage', size: 19),
      const SizedBox(height: 10),
      Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
              color: const Color(0xfffff6e0),
              borderRadius: BorderRadius.circular(20)),
          child: Text(chapter.situation, style: bookText)),
    ]);
  }
}

class _Keep extends StatelessWidget {
  const _Keep(this.chapter);
  final Chapter chapter;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                color: const Color(0xfff0edff),
                borderRadius: BorderRadius.circular(22)),
            child: NumberedSteps(chapter.keep)),
        const SizedBox(height: 30),
        const BookHeading('Glossaire', size: 19),
        const SizedBox(height: 4),
        for (final g in chapter.glossary)
          Container(
              padding: const EdgeInsets.symmetric(vertical: 13),
              decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: edge))),
              child: MergeSemantics(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                    Text(g.word,
                        style: const TextStyle(
                            color: Color(0xff4b2fd0),
                            fontSize: 17,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(g.meaning, style: bookText)
                  ])))
      ]);
}

class _Further extends StatefulWidget {
  const _Further(this.scope, this.book, this.chapter,
      {super.key, required this.next, required this.onNext});
  final LibraryScope scope;
  final Book book;
  final Chapter chapter;
  final Chapter? next;
  final VoidCallback onNext;
  @override
  State<_Further> createState() => _FurtherState();
}

class _FurtherState extends State<_Further> {
  late final groups = curriculumGroups();
  late final workshops = workshopRows();

  Widget link(
          IconData icon, String title, String detail, VoidCallback? tap) =>
      Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Material(
              color: const Color(0xfff7f7fb),
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                  minTileHeight: 56,
                  leading: Icon(icon, color: iris),
                  title:
                      Text(
                          title,
                          style:
                              const TextStyle(
                                  color: ink,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700)),
                  subtitle: Text(detail,
                      style: const TextStyle(color: bookMuted, height: 1.35)),
                  trailing: tap == null
                      ? null
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: tap)));

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope, c = widget.chapter, book = widget.book;
    final lessons = [
      for (final title in c.lessons)
        for (final r in scope.rows
            .where((r) =>
                r['content']['title'] == title &&
                r['content']['level'] == book.level &&
                r['content']['subject'] == book.subject)
            .take(1))
          r
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const BookHeading('S’entraîner sur ce chapitre', size: 19),
      const SizedBox(height: 10),
      Wrap(spacing: 10, runSpacing: 10, children: [
        OutlinedButton.icon(
            onPressed: () => openPage(
                context,
                BookGames(
                    books: scope.books,
                    level: book.level,
                    series: scope.series,
                    subject: book.subject,
                    chapter: c.id)),
            icon: const Icon(Icons.sports_esports_outlined),
            label: const Text('Jouer')),
        OutlinedButton.icon(
            onPressed: () => openPage(
                context,
                BookExams(
                    books: scope.books,
                    level: book.level,
                    series: scope.series,
                    subject: book.subject,
                    chapter: c.id)),
            icon: const Icon(Icons.timer_outlined),
            label: const Text('Composer un examen'))
      ]),
      if (lessons.isNotEmpty) ...[
        const SizedBox(height: 28),
        const BookHeading('Leçons guidées', size: 19),
        for (final r in lessons)
          link(
              Icons.menu_book_rounded,
              r['content']['title'],
              'Leçon pas à pas',
              scope.onLesson == null ? null : () => scope.onLesson!(r)),
      ],
      if (c.workshops.isNotEmpty)
        FutureBuilder<List<_Row>>(
            future: workshops,
            builder: (context, snap) {
              final all = {
                for (final r in [...?snap.data, ...scope.rows])
                  if (matchesSeries(r, scope.exam, scope.pupil)) r['id']: r
              };
              final found = [
                for (final id in c.workshops)
                  if (all[id] case final _Row r) r
              ];
              if (found.isEmpty) return const SizedBox.shrink();
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 28),
                    const BookHeading('Ateliers', size: 19),
                    for (final r in found)
                      link(
                          Icons.bolt_rounded,
                          r['content']['title'],
                          'Défi en 5 étapes',
                          scope.onLesson == null
                              ? null
                              : () => scope.onLesson!(r)),
                  ]);
            }),
      const SizedBox(height: 28),
      const BookHeading('Dans le programme', size: 19),
      FutureBuilder<Map<String, _Row>>(
          future: groups,
          builder: (context, snap) =>
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final id in c.refs)
                  if (snap.data?[id] case final _Row g)
                    Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(g['competency'],
                                  style: bookText.copyWith(
                                      fontSize: 16,
                                      height: 1.4,
                                      fontWeight: FontWeight.w700)),
                              Text((g['topics'] as List).join(' · '),
                                  style: bookText.copyWith(
                                      fontSize: 15.5, height: 1.45)),
                              Text(
                                  'Progression DPFC 2026-2027, ${g['scope']}, page ${g['page']}',
                                  style: const TextStyle(
                                      color: bookMuted, height: 1.45))
                            ])),
                if (snap.hasError)
                  const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                          'Les références du programme sont indisponibles pour le moment.',
                          style: TextStyle(color: bookMuted)))
              ])),
      if (widget.next != null) ...[
        const SizedBox(height: 32),
        FilledButton(
            onPressed: widget.onNext,
            style: FilledButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 14)),
            child: Row(children: [
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    const Text('Lire le chapitre suivant',
                        style: TextStyle(fontSize: 14)),
                    Text(widget.next!.title,
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w800))
                  ])),
              const SizedBox(width: 10),
              const Icon(Icons.arrow_forward_rounded)
            ]))
      ]
    ]);
  }
}
