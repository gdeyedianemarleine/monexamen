import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'api_config.dart' show booksHeld;
import 'book_reader.dart';
import 'book_reader_blocks.dart' show BookHeading, WholeWords, bookMuted;
import 'books_data.dart';
import 'books_model.dart';
import 'design.dart';
import 'library_book.dart';
import 'library_covers.dart';
import 'library_progress.dart';
import 'library_scope.dart';
import 'library_search.dart';

export 'library_book.dart' show BookPage;
export 'library_scope.dart' show LibraryScope;

typedef _Row = Map<String, dynamic>;

/// Livres embarqués, avec un état de chargement et une reprise sur erreur.
class LibraryLoader extends StatefulWidget {
  const LibraryLoader({super.key, required this.builder, this.load});
  final Future<List<Book>> Function()? load;
  final Widget Function(
      BuildContext, List<Book>? books, bool failed, VoidCallback retry) builder;
  @override
  State<LibraryLoader> createState() => _LibraryLoaderState();
}

class _LibraryLoaderState extends State<LibraryLoader> {
  List<Book>? books;
  bool failed = false;
  @override
  void initState() {
    super.initState();
    read();
  }

  Future<void> read() async {
    if (failed) setState(() => failed = false);
    bookProgress.load();
    try {
      final result = await (widget.load ?? loadLibrary)();
      if (mounted) setState(() => books = result);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, books, failed, read);
}

/// La bibliothèque : rayons, recherche et accès aux autres ressources.
class LibraryPage extends StatefulWidget {
  const LibraryPage(this.scope, {super.key, this.load});

  /// [LibraryScope.books] est ignoré : la page lit les livres embarqués.
  final LibraryScope scope;
  final Future<List<Book>> Function()? load;
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  final search = TextEditingController();
  String query = '';
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LibraryLoader(
      load: widget.load,
      builder: (context, books, failed, retry) => ListenableBuilder(
          listenable: bookProgress,
          builder: (context, _) {
            final scope = widget.scope.withBooks(books ?? const []);
            // Quelques résultats ne remplissent pas l’écran : le champ de
            // recherche reste en haut.
            return Align(
                alignment: Alignment.topCenter,
                child: SingleChildScrollView(
                    key: const PageStorageKey('bibliotheque'),
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 34),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                const BookHeading('Bibliothèque', size: 26),
                                if (scope.onChange != null)
                                  TextButton.icon(
                                      onPressed: scope.onChange,
                                      icon: const Icon(Icons.school_outlined),
                                      label: Text([
                                        scope.exam,
                                        if (scope.series.isNotEmpty)
                                          scope.series
                                      ].join(' ')))
                              ]),
                          const SizedBox(height: 10),
                          TextField(
                              controller: search,
                              textInputAction: TextInputAction.search,
                              onChanged: (v) =>
                                  setState(() => query = plainText(v)),
                              decoration: InputDecoration(
                                  labelText: 'Chercher dans la bibliothèque',
                                  hintText: 'Une notion, un mot, une leçon',
                                  prefixIcon: const Icon(Icons.search),
                                  suffixIcon: query.isEmpty
                                      ? null
                                      : IconButton(
                                          tooltip: 'Effacer la recherche',
                                          icon: const Icon(Icons.clear),
                                          onPressed: () {
                                            search.clear();
                                            setState(() => query = '');
                                          }))),
                          if (query.isNotEmpty)
                            _Results(scope, query)
                          else ...[
                            if (scope.onOpen != null) _Shortcuts(scope.onOpen!),
                            if (books != null)
                              ...shelvesOf(scope)
                            else if (failed)
                              _Message(
                                  Icons.menu_book_outlined,
                                  'Les livres ne s’ouvrent pas. Les leçons restent disponibles.',
                                  FilledButton(
                                      onPressed: retry,
                                      child: const Text('Réessayer')))
                            else
                              const _Message(Icons.menu_book_outlined,
                                  'Ouverture de la bibliothèque…', null),
                          ],
                        ])));
          }));

  List<Widget> shelvesOf(LibraryScope scope) {
    final shelf = scope.shelf;
    final known = {for (final s in shelves.values) ...s};
    final others = [
      for (final b in shelf)
        if (!known.contains(b.subject)) b
    ];
    final elsewhere = scope.elsewhere;
    final without = [
      for (final e in scope.lessonsBySubject.entries)
        if (scope.bookOf(e.key) == null &&
            !elsewhere.any((b) => b.subject == e.key))
          e
    ]..sort((a, b) => plainText(a.key).compareTo(plainText(b.key)));
    return [
      if (shelf.isNotEmpty) _Resume(scope),
      for (final e in shelves.entries)
        if ([for (final s in e.value) ...shelf.where((b) => b.subject == s)]
            case final books when books.isNotEmpty)
          _Shelf(e.key, books, scope),
      if (others.isNotEmpty) _Shelf('Autres matières', others, scope),
      if (shelf.isEmpty)
        const _Message(
            Icons.menu_book_outlined,
            booksHeld
                ? 'Les livres sont en relecture. Tes leçons sont classées par matière ci-dessous.'
                : 'Aucun livre n’a encore de chapitre pour cette série. Tes leçons sont classées par matière ci-dessous.',
            null),
      if (elsewhere.isNotEmpty) ...[
        const SizedBox(height: 32),
        const BookHeading('Livres d’autres séries', size: 20),
        const SizedBox(height: 5),
        Text(
            'Ces livres n’ont pas encore de chapitre pour la série ${scope.series}. Ouvre tes leçons, ou révise avec le livre d’une autre série.',
            style:
                const TextStyle(color: bookMuted, fontSize: 15, height: 1.4)),
        const SizedBox(height: 6),
        for (final b in elsewhere)
          ListTile(
              minTileHeight: 64,
              contentPadding: const EdgeInsets.symmetric(horizontal: 6),
              leading: BookCover(b, width: 36),
              title: Text(b.subject),
              subtitle: Text(switch (scope.lessonsBySubject[b.subject] ?? 0) {
                0 => 'Pas de leçon pour ta série',
                1 => '1 leçon ou atelier pour ta série',
                final n => '$n leçons et ateliers pour ta série'
              }),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => chooseSeries(context, scope, b)),
      ],
      if (without.isNotEmpty) ...[
        const SizedBox(height: 32),
        const BookHeading('Matières sans livre', size: 20),
        const SizedBox(height: 5),
        const Text(
            'Le livre n’est pas encore écrit. Tu peux déjà travailler avec les leçons et les ateliers.',
            style: TextStyle(color: bookMuted, fontSize: 15, height: 1.4)),
        const SizedBox(height: 6),
        for (final e in without)
          ListTile(
              minTileHeight: 56,
              contentPadding: const EdgeInsets.symmetric(horizontal: 6),
              leading:
                  Icon(Icons.folder_open_rounded, color: subjectColor(e.key)),
              title: Text(e.key),
              subtitle: Text(e.value > 1
                  ? '${e.value} leçons et ateliers'
                  : '1 leçon ou atelier'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: scope.onSubject == null
                  ? null
                  : () => scope.onSubject!(e.key)),
      ],
      const SizedBox(height: 14),
      const Align(alignment: Alignment.centerLeft, child: SaveReadingButton()),
    ];
  }
}

class _Message extends StatelessWidget {
  const _Message(this.icon, this.text, this.action);
  final IconData icon;
  final String text;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(top: 30),
      child: Column(children: [
        Icon(icon, size: 40, color: iris),
        const SizedBox(height: 10),
        Text(text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, height: 1.45)),
        if (action != null) ...[const SizedBox(height: 12), action!]
      ]));
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts(this.onOpen);
  final ValueChanged<String> onOpen;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(spacing: 8, runSpacing: 4, children: [
        for (final (action, label, icon) in const [
          ('Cours', 'Toutes les leçons', Icons.list_alt_rounded),
          ('Ateliers', 'Ateliers', Icons.bolt_rounded),
          ('Annales', 'Annales', Icons.inventory_2_outlined),
          ('Banque pédagogique', 'Banque', Icons.local_library_outlined),
        ])
          ActionChip(
              avatar: Icon(icon, size: 19, color: iris),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              label: Text(label,
                  style: const TextStyle(
                      color: ink, fontSize: 14, fontWeight: FontWeight.w600)),
              onPressed: () => onOpen(action))
      ]));
}

/// Dernier chapitre ouvert, à reprendre d’un geste.
class _Resume extends StatelessWidget {
  const _Resume(this.scope);
  final LibraryScope scope;
  @override
  Widget build(BuildContext context) {
    final latest = bookProgress
        .latest([for (final b in scope.shelf) ...b.chaptersFor(scope.series)]);
    if (latest == null) return const SizedBox.shrink();
    final book = scope.shelf.firstWhere((b) => b.chapters.contains(latest));
    final target = nextReading(book.chaptersFor(scope.series));
    final state = bookProgress.stateOf(target);
    return Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Semantics(
            button: true,
            child: Material(
                color: const Color(0xfff3f0ff),
                borderRadius: BorderRadius.circular(22),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                    onTap: () => openPage(
                        context,
                        ChapterReader(
                            scope: scope, book: book, chapter: target)),
                    child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(children: [
                          BookCover(book, width: 58),
                          const SizedBox(width: 16),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(
                                    state.step == ChapterStep.fresh
                                        ? 'Lire la suite'
                                        : 'Reprendre la lecture',
                                    style: const TextStyle(
                                        color: Color(0xff4b2fd0),
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700)),
                                const SizedBox(height: 2),
                                Text(target.title,
                                    style: const TextStyle(
                                        color: ink,
                                        fontSize: 17,
                                        height: 1.25,
                                        fontWeight: FontWeight.w800)),
                                const SizedBox(height: 3),
                                Text(
                                    '${shortSubject(book.subject)} · ${state.read} ${state.read > 1 ? 'pages lues' : 'page lue'} sur ${state.pages}',
                                    style: const TextStyle(
                                        color: bookMuted, height: 1.35))
                              ])),
                          const Icon(Icons.arrow_forward_rounded, color: iris)
                        ]))))));
  }
}

/// Rangées de couvertures posées sur leur tablette.
class _Shelf extends StatelessWidget {
  const _Shelf(this.name, this.books, this.scope);
  final String name;
  final List<Book> books;
  final LibraryScope scope;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(top: 30),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        BookHeading(name, size: 20),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, box) {
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final columns = math.max(2,
              math.min(5, (box.maxWidth / (112 * math.max(1, scale))).floor()));
          const gap = 14.0;
          final width =
              math.min(158.0, (box.maxWidth - gap * (columns - 1)) / columns);
          return Column(children: [
            for (var i = 0; i < books.length; i += columns)
              Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : 22),
                  child: row(context, books.skip(i).take(columns).toList(),
                      width, gap))
          ]);
        })
      ]));

  Widget row(BuildContext context, List<Book> row, double width, double gap) =>
      Stack(children: [
        Positioned(
            left: 0,
            right: 0,
            top: width * 1.4,
            child: Container(
                height: 8,
                decoration: BoxDecoration(
                    color: const Color(0xffe3dfee),
                    borderRadius: BorderRadius.circular(3)))),
        Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: gap,
            children: [for (final b in row) _Volume(b, width, scope)])
      ]);
}

class _Volume extends StatelessWidget {
  const _Volume(this.book, this.width, this.scope);
  final Book book;
  final double width;
  final LibraryScope scope;
  @override
  Widget build(BuildContext context) {
    final chapters = book.chaptersFor(scope.series);
    final ratio = bookProgress.ratio(chapters);
    final state = ratio == 0
        ? chapterCount(chapters.length)
        : ratio == 1
            ? 'Lu en entier'
            : 'Lu à ${(ratio * 100).ceil()} %';
    void open() => openPage(context, BookPage(scope, book));
    return Semantics(
        button: true,
        label: 'Livre : ${book.subject}, $state',
        excludeSemantics: true,
        onTap: open,
        child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: open,
            child: SizedBox(
                width: width,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BookCover(book, width: width),
                      const SizedBox(height: 17),
                      WholeWords(shortSubject(book.subject),
                          style: const TextStyle(
                              color: ink,
                              fontSize: 14.5,
                              height: 1.2,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 3),
                      Text(state,
                          style: const TextStyle(
                              color: bookMuted, fontSize: 13, height: 1.3)),
                      if (ratio > 0) ...[
                        const SizedBox(height: 5),
                        LinearProgressIndicator(value: ratio, minHeight: 5)
                      ]
                    ]))));
  }
}

class _Results extends StatelessWidget {
  const _Results(this.scope, this.query);
  final LibraryScope scope;
  final String query;
  static const _limit = 25;
  @override
  Widget build(BuildContext context) {
    final hits = searchBooks(scope.shelf, scope.series, query);
    final lessons = <(int, _Row)>[];
    for (final (i, r) in scope.rows.indexed) {
      final c = r['content'], title = plainText(c['title']);
      if (!hasWords(
          plainText('${c['title']} ${c['subject']} ${c['skill'] ?? ''}'),
          query)) continue;
      final rank = title == query
          ? 0
          : title.startsWith(query)
              ? 1
              : hasWords(title, query)
                  ? 2
                  : 3;
      lessons.add((rank * 100000 + i, r));
    }
    lessons.sort((a, b) => a.$1.compareTo(b.$1));
    if (hits.isEmpty && lessons.isEmpty) {
      return const _Message(
          Icons.travel_explore,
          'Rien ne correspond à ces mots. Essaie un seul mot, comme « énergie » ou « verbe ».',
          null);
    }
    String count(int n, String one, String many) => '$n ${n > 1 ? many : one}';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 16),
      Semantics(
          liveRegion: true,
          child: Text(
              '${count(hits.length, 'chapitre', 'chapitres')} · ${count(lessons.length, 'leçon', 'leçons')}',
              style: const TextStyle(
                  color: bookMuted, fontWeight: FontWeight.w700))),
      if (hits.isNotEmpty) ...[
        const SizedBox(height: 14),
        const BookHeading('Dans les livres', size: 19),
        for (final h in hits.take(_limit)) _Hit(h, scope)
      ],
      if (lessons.isNotEmpty) ...[
        const SizedBox(height: 22),
        const BookHeading('Leçons et ateliers', size: 19),
        for (final (_, r) in lessons.take(_limit))
          ListTile(
              minTileHeight: 56,
              contentPadding: const EdgeInsets.symmetric(horizontal: 6),
              leading: const Icon(Icons.menu_book_outlined),
              title: Text(r['content']['title']),
              subtitle: Text(r['content']['subject']),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: scope.onLesson == null ? null : () => scope.onLesson!(r)),
      ],
      if (hits.length > _limit || lessons.length > _limit)
        const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text('Précise ta recherche pour voir les autres résultats.',
                style: TextStyle(color: bookMuted)))
    ]);
  }
}

class _Hit extends StatelessWidget {
  const _Hit(this.hit, this.scope);
  final BookHit hit;
  final LibraryScope scope;
  @override
  Widget build(BuildContext context) => Semantics(
      button: true,
      child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => openPage(
              context,
              ChapterReader(
                  scope: scope,
                  book: hit.book,
                  chapter: hit.chapter,
                  page: hit.page)),
          child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              child: Row(children: [
                BookCover(hit.book, width: 42),
                const SizedBox(width: 14),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(hit.chapter.title,
                          style: const TextStyle(
                              color: ink,
                              fontSize: 16,
                              height: 1.25,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(
                          [
                            shortSubject(hit.book.subject),
                            if (hit.where != hit.chapter.title) hit.where
                          ].join(' · '),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style:
                              const TextStyle(color: bookMuted, height: 1.35))
                    ])),
                const Icon(Icons.chevron_right_rounded, color: bookMuted)
              ]))));
}

/// Présentoir de l’accueil.
class LibraryStrip extends StatelessWidget {
  const LibraryStrip(this.scope, {super.key, this.load});
  final LibraryScope scope;
  final Future<List<Book>> Function()? load;
  @override
  Widget build(BuildContext context) => LibraryLoader(
      load: load,
      builder: (context, books, failed, _) => ListenableBuilder(
          listenable: bookProgress,
          builder: (context, _) {
            final full = scope.withBooks(books ?? const []);
            final order = [for (final s in shelves.values) ...s];
            int rank(Book b) {
              final i = order.indexOf(b.subject);
              return i < 0 ? order.length : i;
            }

            final shelf = full.shelf
              ..sort((a, b) => rank(a).compareTo(rank(b)));
            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const BookHeading('Ma bibliothèque', size: 22),
                        TextButton(
                            onPressed: () => full.onOpen?.call('Bibliothèque'),
                            child: const Text('Ouvrir la bibliothèque'))
                      ]),
                  if (books == null && !failed)
                    // La place des couvertures évite un saut de l’accueil.
                    ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 230),
                        child: const Text('Ouverture des livres…',
                            style: TextStyle(color: bookMuted, fontSize: 15)))
                  else if (shelf.isEmpty)
                    const Text(
                        'Tes leçons sont rangées par matière dans la bibliothèque.',
                        style: TextStyle(
                            color: bookMuted, fontSize: 15, height: 1.4))
                  else ...[
                    _Resume(full),
                    const SizedBox(height: 14),
                    ScrollConfiguration(
                        behavior: ScrollConfiguration.of(context).copyWith(
                            dragDevices: PointerDeviceKind.values.toSet()),
                        child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            clipBehavior: Clip.none,
                            child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: 14,
                                children: [
                                  for (final b in shelf) _Volume(b, 108, full)
                                ])))
                  ]
                ]);
          }));
}
