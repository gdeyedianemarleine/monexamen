import 'package:flutter/material.dart';
import 'book_exam.dart';
import 'book_games.dart';
import 'book_reader.dart';
import 'book_reader_blocks.dart' show BookHeading, WholeWords, bookMuted;
import 'books_model.dart';
import 'design.dart';
import 'library_covers.dart';
import 'library_progress.dart';
import 'library_scope.dart';

String chapterCount(int n) => n > 1 ? '$n chapitres' : '$n chapitre';

/// Reprend la lecture où elle s’est arrêtée, ou ouvre le premier chapitre
/// qui n’est pas terminé.
Chapter nextReading(List<Chapter> chapters) {
  final latest = bookProgress.latest(chapters);
  if (latest != null && bookProgress.stateOf(latest).step != ChapterStep.done) {
    return latest;
  }
  for (final c in chapters) {
    if (bookProgress.stateOf(c).step != ChapterStep.done) return c;
  }
  return chapters.first;
}

class BookPage extends StatefulWidget {
  const BookPage(this.scope, this.book, {super.key});
  final LibraryScope scope;
  final Book book;
  @override
  State<BookPage> createState() => _BookPageState();
}

class _BookPageState extends State<BookPage> {
  late final chapters = widget.book.chaptersFor(widget.scope.series);
  @override
  void initState() {
    super.initState();
    bookProgress.load();
  }

  void read(Chapter c) => openPage(context,
      ChapterReader(scope: widget.scope, book: widget.book, chapter: c));

  @override
  Widget build(BuildContext context) {
    final book = widget.book, scope = widget.scope;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final lessons = scope.lessonsBySubject[book.subject] ?? 0;
    return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
            backgroundColor: Colors.white,
            title: Text(shortSubject(book.subject))),
        body: SafeArea(
            child: ListenableBuilder(
                listenable: bookProgress,
                builder: (context, _) => Center(
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 860),
                        child: CustomScrollView(slivers: [
                          SliverPadding(
                              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                              sliver: SliverToBoxAdapter(
                                  child: header(context, wide))),
                          ...contents(),
                          SliverPadding(
                              padding:
                                  const EdgeInsets.fromLTRB(20, 20, 20, 36),
                              sliver: SliverToBoxAdapter(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    const SaveReadingButton(),
                                    if (lessons > 0 && scope.onSubject != null)
                                      TextButton.icon(
                                          onPressed: () =>
                                              scope.onSubject!(book.subject),
                                          icon: const Icon(
                                              Icons.menu_book_outlined),
                                          label: Text(lessons > 1
                                              ? 'Voir les $lessons leçons et ateliers de la matière'
                                              : 'Voir la leçon de la matière'))
                                  ])))
                        ]))))));
  }

  Widget header(BuildContext context, bool wide) {
    final book = widget.book, scope = widget.scope;
    final target = nextReading(chapters);
    final ratio = bookProgress.ratio(chapters);
    final exercises = chapters.fold(0, (n, c) => n + c.exercises.length);
    final done = chapters
        .where((c) => bookProgress.stateOf(c).step == ChapterStep.done)
        .length;
    final state = bookProgress.stateOf(target);
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final tall =
        !wide && (scale > 1.3 || MediaQuery.sizeOf(context).width < 360);
    final titles =
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      BookHeading(book.title, size: wide ? 30 : 23),
      const SizedBox(height: 7),
      Text(levelName(book.level, scope.series),
          style: const TextStyle(color: bookMuted, fontSize: 15)),
      Text('${chapterCount(chapters.length)} · $exercises exercices',
          style: const TextStyle(color: bookMuted, fontSize: 15, height: 1.5)),
    ]);
    final actions =
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (ratio > 0) ...[
        LinearProgressIndicator(
            value: ratio, semanticsLabel: 'Pages lues du livre'),
        const SizedBox(height: 7),
        Text(
            '${(ratio * 100).round()} % des pages lues${done == 0 ? '' : ' · ${chapterCount(done)} ${done > 1 ? 'terminés' : 'terminé'}'}',
            style: const TextStyle(
                color: bookMuted, fontSize: 14.5, fontWeight: FontWeight.w600)),
        const SizedBox(height: 14),
      ],
      FilledButton.icon(
          onPressed: () => read(target),
          icon: const Icon(Icons.auto_stories_rounded),
          label: Text(state.step == ChapterStep.started
              ? 'Reprendre la lecture'
              : ratio > 0 && state.step == ChapterStep.done
                  ? 'Relire le livre'
                  : ratio > 0
                      ? 'Lire le chapitre suivant'
                      : 'Commencer la lecture')),
      if (ratio > 0)
        Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Text(target.title,
                textAlign: TextAlign.center,
                style: const TextStyle(color: bookMuted, height: 1.35))),
      const SizedBox(height: 10),
      Wrap(spacing: 10, runSpacing: 10, children: [
        OutlinedButton.icon(
            onPressed: () => openPage(
                context,
                BookExams(
                    books: scope.books,
                    level: book.level,
                    series: scope.series,
                    subject: book.subject)),
            icon: const Icon(Icons.timer_outlined),
            label: const Text('Composer un examen')),
        OutlinedButton.icon(
            onPressed: () => openPage(
                context,
                BookGames(
                    books: scope.books,
                    level: book.level,
                    series: scope.series,
                    subject: book.subject)),
            icon: const Icon(Icons.sports_esports_outlined),
            label: const Text('Jouer'))
      ]),
    ]);
    final notice = !scope.borrowed
        ? null
        : Container(
            margin: const EdgeInsets.only(bottom: 18),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: const Color(0xfffff6e0),
                borderRadius: BorderRadius.circular(16)),
            child: Text(
                'Chapitres écrits pour la série ${scope.series}. Ils t’aident à réviser, mais ils ne suivent pas forcément le programme de la série ${scope.pupil}.',
                style:
                    const TextStyle(color: ink, fontSize: 15.5, height: 1.45)));
    final cover = BookCover(book, width: wide ? 190 : 118);
    if (tall) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (notice != null) notice,
        Align(alignment: Alignment.centerLeft, child: cover),
        const SizedBox(height: 16),
        titles,
        const SizedBox(height: 18),
        actions
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (notice != null) notice,
      Row(
          crossAxisAlignment:
              wide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
          children: [
            cover,
            SizedBox(width: wide ? 34 : 18),
            Expanded(
                child: wide
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            const SizedBox(height: 8),
                            titles,
                            const SizedBox(height: 20),
                            actions
                          ])
                    : titles)
          ]),
      if (!wide) ...[const SizedBox(height: 20), actions]
    ]);
  }

  List<Widget> contents() {
    // Un intertitre par thème, sans déplacer un chapitre du programme.
    final entries = <Object>[];
    for (final (i, c) in chapters.indexed) {
      if (i == 0 || chapters[i - 1].theme != c.theme) entries.add(c.theme);
      entries.add((i + 1, c));
    }
    return [
      const SliverPadding(
          padding: EdgeInsets.fromLTRB(20, 30, 20, 0),
          sliver: SliverToBoxAdapter(child: BookHeading('Sommaire', size: 22))),
      SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          sliver: SliverList.builder(
              itemCount: entries.length,
              itemBuilder: (context, i) => switch (entries[i]) {
                    (final int n, final Chapter c) =>
                      _ChapterTile(n, c, () => read(c)),
                    final theme => Padding(
                        padding: const EdgeInsets.fromLTRB(8, 20, 8, 4),
                        child: Semantics(
                            header: true,
                            child: Text('$theme',
                                style: TextStyle(
                                    color: subjectColor(widget.book.subject),
                                    fontSize: 16,
                                    height: 1.3,
                                    fontWeight: FontWeight.w800))))
                  }))
    ];
  }
}

/// Choix proposé quand un livre n’a aucun chapitre pour la série de l’élève.
Future<void> chooseSeries(
    BuildContext context, LibraryScope scope, Book book) async {
  final lessons = scope.lessonsBySubject[book.subject] ?? 0;
  final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      builder: (ctx) => SafeArea(
          child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * .85),
              child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        BookHeading(book.subject),
                        const SizedBox(height: 8),
                        Text(
                            'Ce livre n’a pas encore de chapitre écrit pour la série ${scope.series}.',
                            style: const TextStyle(
                                color: ink, fontSize: 16, height: 1.45)),
                        if (lessons > 0 && scope.onSubject != null) ...[
                          const SizedBox(height: 14),
                          FilledButton.icon(
                              onPressed: () => Navigator.pop(ctx, ''),
                              icon: const Icon(Icons.menu_book_outlined),
                              label: Text(lessons > 1
                                  ? 'Voir mes $lessons leçons et ateliers'
                                  : 'Voir ma leçon')),
                        ],
                        const SizedBox(height: 22),
                        const BookHeading('Réviser avec une autre série',
                            size: 18),
                        const SizedBox(height: 4),
                        const Text(
                            'Le contenu ne suit pas forcément ton programme.',
                            style: TextStyle(
                                color: bookMuted, fontSize: 15, height: 1.4)),
                        for (final g in seriesOf(book))
                          ListTile(
                              minTileHeight: 56,
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.auto_stories_outlined),
                              title:
                                  Text('Réviser avec ${seriesNames(g.series)}'),
                              subtitle: Text(chapterCount(g.chapters)),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => Navigator.pop(ctx, g.series.first))
                      ])))));
  if (choice == null || !context.mounted) return;
  if (choice.isEmpty) {
    scope.onSubject!(book.subject);
  } else {
    openPage(context, BookPage(scope.withSeries(choice), book));
  }
}

class _ChapterTile extends StatelessWidget {
  const _ChapterTile(this.number, this.chapter, this.onTap);
  final int number;
  final Chapter chapter;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final state = bookProgress.stateOf(chapter);
    final (icon, label, tone) = switch (state.step) {
      ChapterStep.fresh => (Icons.circle_outlined, 'À lire', bookMuted),
      ChapterStep.started => (
          Icons.timelapse_rounded,
          'En cours · ${state.read} ${state.read > 1 ? 'pages lues' : 'page lue'} sur ${state.pages}',
          const Color(0xff4b2fd0)
        ),
      ChapterStep.done => (Icons.check_circle_rounded, 'Terminé', jade),
    };
    return Semantics(
        button: true,
        child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Container(
                constraints: const BoxConstraints(minHeight: 64),
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                          width: MediaQuery.textScalerOf(context).scale(30),
                          child: Text('$number',
                              style: const TextStyle(
                                  color: bookMuted,
                                  fontSize: 19,
                                  height: 1.25,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: [
                                    FontFeature.tabularFigures()
                                  ]))),
                      const SizedBox(width: 6),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            WholeWords(chapter.title,
                                style: const TextStyle(
                                    color: ink,
                                    fontSize: 17,
                                    height: 1.3,
                                    fontWeight: FontWeight.w700)),
                            const SizedBox(height: 5),
                            Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                      padding: const EdgeInsets.only(top: 1),
                                      child: Icon(icon, size: 17, color: tone)),
                                  const SizedBox(width: 6),
                                  Expanded(
                                      child: Text(label,
                                          style: TextStyle(
                                              color: tone,
                                              fontSize: 14,
                                              height: 1.35,
                                              fontWeight: FontWeight.w600)))
                                ])
                          ])),
                      const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Icon(Icons.chevron_right_rounded,
                              color: bookMuted))
                    ]))));
  }
}
