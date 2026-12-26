part of 'games.dart';

/// Jeux chronométrés nourris par les livres.
class BookGames extends StatefulWidget {
  const BookGames(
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
  State<BookGames> createState() => _BookGamesState();
}

typedef _BookEntry = ({
  _Art art,
  String name,
  String goal,
  int have,
  int need,
  String what,
  Widget Function(BookPack) open
});

class _BookGamesState extends State<BookGames> with _Session<BookGames> {
  late final books = booksFor(widget.books, widget.level, widget.series);
  Book? book;
  Chapter? chapter;
  List<Map<String, dynamic>> rows = const [];
  BookPack? _pack, _whole;

  @override
  void initState() {
    super.initState();
    book = books.where((b) => b.subject == widget.subject).firstOrNull ??
        books
            .where((b) => b.chapters.any((c) => c.id == widget.chapter))
            .firstOrNull ??
        books.firstOrNull;
    chapter = book
        ?.chaptersFor(widget.series)
        .where((c) => c.id == widget.chapter)
        .firstOrNull;
    _loadWorkshops();
  }

  Future<void> _loadWorkshops() async {
    try {
      final all = await workshopRows();
      if (!mounted) return;
      setState(() {
        rows = [
          for (final r in all)
            if (inClass(r, widget.level, widget.series)) r
        ];
        _pack = _whole = null;
      });
    } catch (_) {
      // Les livres suffisent pour jouer.
    }
  }

  BookPack get whole => _whole ??= BookPack(book!, widget.series, null, rows);
  BookPack get pack => _pack ??=
      chapter == null ? whole : BookPack(book!, widget.series, chapter, rows);

  void choose(Book? b, Chapter? c) => setState(() {
        if (!identical(b, book)) _whole = null;
        book = b;
        chapter = c;
        _pack = null;
      });

  List<_BookEntry> entries(BookPack p) => [
        (
          art: _Art.race,
          name: 'Course contre la montre',
          goal:
              '90 secondes de questions à choix. Les séries font grimper tes points.',
          have: p.choices.length,
          need: sprintLeast,
          what: 'question à choix',
          open: (p) => SprintGame(pack: p)
        ),
        (
          art: _Art.glossary,
          name: 'Le bon mot',
          goal: 'Associe le vocabulaire du cours à ses définitions.',
          have: p.terms.length,
          need: termLeast,
          what: 'mot',
          open: (p) => TermGame(pack: p)
        ),
        (
          art: _Art.method,
          name: 'La méthode en ordre',
          goal: 'Remets dans l’ordre les étapes d’une méthode ou d’un exemple.',
          have: p.recipes.length,
          need: recipeLeast,
          what: 'méthode',
          open: (p) => MethodGame(pack: p)
        ),
        (
          art: _Art.steps,
          name: 'Le Grand Quiz',
          goal:
              '${quizLength(p.asks.length)} questions, 3 paliers et 3 jokers, 30 secondes par question.',
          have: p.asks.length,
          need: quizLeast,
          what: 'question corrigée',
          open: (p) => GrandQuiz(pack: p)
        ),
        (
          art: _Art.duel,
          name: 'Duel',
          goal: 'À deux sur le même appareil, chacun son tour.',
          have: p.choices.length,
          need: duelLeast,
          what: 'question à choix',
          open: (p) => DuelGame(pack: p)
        ),
      ];

  static String count(int n, String what) => n < 2
      ? '$n $what'
      : '$n ${what.replaceFirstMapped(RegExp(r'^\p{L}+', unicode: true), (m) => '${m[0]}s')}${what.endsWith('corrigée') ? 's' : ''}';

  Widget tile(_BookEntry e, _BookEntry inBook) {
    final open = e.have >= e.need;
    final wider = !open && chapter != null && inBook.have >= e.need;
    return _gameTile(
        e.art,
        Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(e.name, style: _title.copyWith(fontSize: 18)),
              const SizedBox(height: 4),
              Text(
                  open
                      ? e.goal
                      : 'Il faut ${count(e.need, e.what)}. ${chapter == null ? 'Ce livre' : 'Ce chapitre'} en a ${e.have}.',
                  style: _text),
              if (open) ...[
                const SizedBox(height: 4),
                Text(
                    '${count(e.have, e.what)} disponible${e.have < 2 ? '' : 's'}',
                    style: _strong.copyWith(fontSize: 14, color: jade))
              ],
              if (wider)
                TextButton(
                    style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: EdgeInsets.zero,
                        alignment: Alignment.centerLeft),
                    onPressed: () => choose(book, null),
                    child: const Text('Choisir tout le livre'))
            ]),
        !open || ended
            ? null
            : () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => e.open(pack))));
  }

  Widget _select<V>(String label, V value, List<(V, String)> items,
          ValueChanged<V?> onChanged) =>
      Padding(
          padding: const EdgeInsets.only(top: 14),
          child: DropdownButtonFormField<V>(
              key: ValueKey((label, book?.subject)),
              initialValue: value,
              isExpanded: true,
              itemHeight: null,
              decoration: InputDecoration(labelText: label),
              selectedItemBuilder: (_) => [
                    for (final (_, text) in items)
                      Align(
                          alignment: Alignment.centerLeft,
                          child: Text(text,
                              maxLines: 1, overflow: TextOverflow.ellipsis))
                  ],
              items: [
                for (final (v, text) in items)
                  DropdownMenuItem(
                      value: v,
                      child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(text)))
              ],
              onChanged: onChanged));

  Widget _body(bool wide) {
    final b = book;
    if (b == null) {
      return _panel([
        const Text('Aucun livre pour ce parcours', style: _title),
        const SizedBox(height: 6),
        const Text('Les autres jeux restent ouverts dans la salle de jeux.',
            style: _text)
      ]);
    }
    final chapters = b.chaptersFor(widget.series);
    final here = entries(pack), all = entries(whole);
    final order = [
      for (int i = 0; i < here.length; i++)
        if (here[i].have >= here[i].need) i,
      for (int i = 0; i < here.length; i++)
        if (here[i].have < here[i].need) i
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (books.length == 1)
        Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(b.title, style: _title))
      else
        _select<Book>('Matière', b, [for (final x in books) (x, x.subject)],
            (x) => choose(x, null)),
      // Le menu suit aussi « Choisir tout le livre ».
      KeyedSubtree(
          key: ValueKey(chapter?.id),
          child: _select<String>(
              'Chapitre',
              chapter?.id ?? '',
              [
                ('', 'Tout le livre · ${_some(chapters.length, 'chapitre')}'),
                for (final c in chapters) (c.id, c.title)
              ],
              (id) =>
                  choose(b, chapters.where((c) => c.id == id).firstOrNull))),
      const SizedBox(height: 16),
      ..._tileRows([for (final i in order) tile(here[i], all[i])], wide),
      const Text(
          'Chaque jeu peut se jouer sans chronomètre : coupe « Jouer contre la montre » avant de commencer.',
          style: _text)
    ]);
  }

  @override
  Widget build(BuildContext context) => Theme(
      data: _light,
      child: Scaffold(
          appBar: AppBar(title: const Text('Jouer avec les livres')),
          body: SafeArea(
              child: LayoutBuilder(
                  builder: (context, box) => Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 920),
                          child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                              child: ended
                                  ? sessionOver()
                                  : _body(box.maxWidth >= 720))))))));
}
