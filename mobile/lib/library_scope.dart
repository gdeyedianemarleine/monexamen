import 'package:flutter/material.dart';
import 'books_model.dart';
import 'series.dart' show bacSeries;

/// Ce que la bibliothèque reçoit du campus : profil, leçons et navigation.
class LibraryScope {
  const LibraryScope(
      {required this.books,
      required this.exam,
      this.series = '',
      String? pupil,
      this.rows = const [],
      this.onLesson,
      this.onSubject,
      this.onOpen,
      this.onChange})
      : pupil = pupil ?? series;
  final List<Book> books;
  final String exam;

  /// Série des chapitres montrés, et série de l’élève. Elles diffèrent quand
  /// il révise avec le livre d’une autre série.
  final String series, pupil;
  bool get borrowed => series != pupil;

  /// Leçons et ateliers déjà filtrés pour ce profil.
  final List<Map<String, dynamic>> rows;
  final ValueChanged<Map<String, dynamic>>? onLesson;

  /// Leçons d’une matière ; rubrique du campus (Cours, Annales…) ; profil.
  final ValueChanged<String>? onSubject, onOpen;
  final VoidCallback? onChange;

  LibraryScope withBooks(List<Book> books) => _copy(books, series);
  LibraryScope withSeries(String series) => _copy(books, series);
  LibraryScope _copy(List<Book> books, String series) => LibraryScope(
      books: books,
      exam: exam,
      series: series,
      pupil: pupil,
      rows: rows,
      onLesson: onLesson,
      onSubject: onSubject,
      onOpen: onOpen,
      onChange: onChange);

  /// Livres qui ont au moins un chapitre pour ce niveau et cette série.
  List<Book> get shelf => [
        for (final b in books)
          if (b.level == exam && b.chaptersFor(series).isNotEmpty) b
      ];

  Book? bookOf(String subject) {
    for (final b in shelf) {
      if (b.subject == subject) return b;
    }
    return null;
  }

  /// Livres du niveau qui n’ont aucun chapitre pour la série de l’élève.
  List<Book> get elsewhere => [
        for (final b in books)
          if (b.level == exam && b.chaptersFor(series).isEmpty) b
      ];

  Map<String, int> get lessonsBySubject {
    final counts = <String, int>{};
    for (final r in rows) {
      final subject = r['content']['subject'] as String;
      counts[subject] = (counts[subject] ?? 0) + 1;
    }
    return counts;
  }
}

/// Séries réunies quand elles lisent les mêmes chapitres.
List<({List<String> series, int chapters})> seriesOf(Book book) {
  final groups = <String, ({List<String> series, int chapters})>{};
  for (final s in bacSeries) {
    final chapters = book.chaptersFor(s);
    if (chapters.isEmpty) continue;
    final key = chapters.map((c) => c.id).join(' ');
    // « A » réunit A1 et A2 : ce n’est pas une série de plus à proposer.
    if (s == 'A' && book.chapters.every((c) => !c.series.contains('A')))
      continue;
    groups
        .putIfAbsent(key, () => (series: [], chapters: chapters.length))
        .series
        .add(s);
  }
  return groups.values.toList();
}

String seriesNames(List<String> s) => s.length == 1
    ? 'la série ${s.single}'
    : 'les séries ${s.take(s.length - 1).join(', ')} et ${s.last}';

void openPage(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
