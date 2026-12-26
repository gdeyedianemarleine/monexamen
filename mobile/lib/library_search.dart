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

/// Chapitres dont les titres, les notions ou le glossaire contiennent tous
/// les mots, sans tenir compte des accents. Le meilleur passage est cité.
List<BookHit> searchBooks(Iterable<Book> books, String series, String raw) {
  final query = plainText(raw);
  if (query.isEmpty) return const [];
  final hits = <BookHit>[];
  for (final book in books) {
    for (final c in book.chaptersFor(series)) {
      final passages = <(int, String, String, String)>[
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
      ];
      BookHit? best;
      for (final (weight, page, label, more) in passages) {
        final text = plainText(label);
        final score = hasWords(text, query)
            ? weight + (text.startsWith(query) ? 5 : 0)
            : more.isNotEmpty && hasWords(plainText('$label $more'), query)
                ? 15
                : 0;
        if (score > (best?.score ?? 0)) {
          best = BookHit(book, c, page, label, score);
        }
      }
      // Les mots peuvent aussi être répartis dans plusieurs titres.
      best ??= hasWords(
              plainText([
                for (final p in passages) '${p.$3} ${p.$4}',
              ].join(' ')),
              query)
          ? BookHit(book, c, 'ouverture', c.theme, 1)
          : null;
      if (best != null) hits.add(best);
    }
  }
  // Tri stable : à score égal, l’ordre du programme est gardé.
  final order = {for (final (i, h) in hits.indexed) h: i};
  return hits
    ..sort((a, b) => a.score == b.score
        ? order[a]!.compareTo(order[b]!)
        : b.score.compareTo(a.score));
}
