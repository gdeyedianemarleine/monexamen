import 'answers.dart' show stripAccents;
import 'books_model.dart';

String plainText(String value) => stripAccents(value)
    .replaceAll(RegExp('[’‘ʼ`´]'), "'")
    .replaceAll(RegExp('[−–—‑-]'), ' ')
    .replaceAll(RegExp(r'[\s\u00a0\u202f]+'), ' ')
    .trim();

bool hasWords(String text, String query) =>
    query.split(' ').every(text.contains);

class BookHit {
  const BookHit(this.book, this.chapter, this.page, this.where, this.score);
  final Book book;
  final Chapter chapter;

  /// Page à ouvrir et passage trouvé.
  final String page, where;
  final int score;
}

typedef _Passage = ({
  int weight,
  String page,
  String label,
  String text,
  String? more
});

/// Le texte normalisé est gardé : le refaire pour chaque lettre tapée ralentit
/// la saisie sur un téléphone modeste.
final _passages = Expando<List<_Passage>>();

List<_Passage> _passagesOf(Book book, Chapter c) => _passages[c] ??= [
      for (final (weight, page, label, more) in [
        (100, 'ouverture', c.title, ''),
        for (final (i, s) in c.sections.indexed) ...[
          (80, 'section-$i', s.title, ''),
          for (final b in s.blocks)
            if (b.title.isNotEmpty) (60, 'section-$i', b.title, ''),
        ],
        for (final g in c.glossary)
          (70, 'retenir', 'Glossaire : ${g.word}', g.meaning),
        for (final h in c.skills)
          (50, 'ouverture', '${h.verb} ${h.content}', ''),
        (40, 'ouverture', c.theme, ''),
        for (final k in c.keep) (20, 'retenir', k, ''),
        (10, 'ouverture', book.subject, ''),
      ])
        (
          weight: weight,
          page: page,
          label: label,
          text: plainText(label),
          more: more.isEmpty ? null : plainText('$label $more')
        )
    ];

/// Chapitres dont les titres, les notions ou le glossaire contiennent tous
/// les mots, sans tenir compte des accents. Le meilleur passage est cité.
List<BookHit> searchBooks(Iterable<Book> books, String series, String raw) {
  final query = plainText(raw);
  if (query.isEmpty) return const [];
  final hits = <BookHit>[];
  for (final book in books) {
    for (final c in book.chaptersFor(series)) {
      final passages = _passagesOf(book, c);
      BookHit? best;
      for (final p in passages) {
        final score = hasWords(p.text, query)
            ? p.weight + (p.text.startsWith(query) ? 5 : 0)
            : p.more != null && hasWords(p.more!, query)
                ? 15
                : 0;
        if (score > (best?.score ?? 0)) {
          best = BookHit(book, c, p.page, p.label, score);
        }
      }
      // Les mots peuvent aussi être répartis dans plusieurs titres.
      best ??= hasWords(passages.map((p) => p.more ?? p.text).join(' '), query)
          ? BookHit(book, c, 'ouverture', c.theme, 1)
          : null;
      if (best != null) hits.add(best);
    }
  }
  if (hits.isEmpty && query.length > 2)
    return _searchText(books, series, query);
  // Tri stable : à score égal, l’ordre du programme est gardé.
  final order = {for (final (i, h) in hits.indexed) h: i};
  return hits
    ..sort((a, b) => a.score == b.score
        ? order[a]!.compareTo(order[b]!)
        : b.score.compareTo(a.score));
}

const _variants = {
  'a': '[aàâäá]', 'c': '[cç]', 'e': '[eéèêë]', 'i': '[iîïí]', //
  'o': '[oôöó]', 'u': '[uùûüú]', 'n': '[nñ]', "'": "['’]", 'oe': '(?:oe|œ)',
};

/// Aucun titre ne convient : le mot est cherché dans le texte du cours. Un
/// motif tolérant aux accents évite de normaliser des livres entiers.
List<BookHit> _searchText(Iterable<Book> books, String series, String query) {
  final words = [
    for (final word in query.split(' '))
      RegExp(
          word.replaceAllMapped(RegExp(r"oe|.", dotAll: true),
              (m) => _variants[m[0]] ?? RegExp.escape(m[0]!)),
          caseSensitive: false)
  ];
  bool inBlock(RegExp word, BookBlock b) =>
      word.hasMatch(b.text) ||
      word.hasMatch(b.title) ||
      b.items.any(word.hasMatch) ||
      b.rows.any((r) => r.any(word.hasMatch));
  return [
    for (final book in books)
      for (final c in book.chaptersFor(series))
        if (c.sections.indexWhere(
                (s) => words.every((w) => s.blocks.any((b) => inBlock(w, b))))
            case final i when i >= 0)
          BookHit(book, c, 'section-$i', c.sections[i].title, 1)
  ];
}
