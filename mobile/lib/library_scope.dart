import 'package:flutter/material.dart';
import 'books_model.dart';

/// Ce que la bibliothèque reçoit du campus : profil, leçons et navigation.
class LibraryScope {
  const LibraryScope(
      {required this.books,
      required this.exam,
      this.series = '',
      this.rows = const [],
      this.onLesson,
      this.onSubject,
      this.onOpen,
      this.onChange});
  final List<Book> books;
  final String exam, series;

  /// Leçons et ateliers déjà filtrés pour ce profil.
  final List<Map<String, dynamic>> rows;
  final ValueChanged<Map<String, dynamic>>? onLesson;

  /// Leçons d’une matière ; rubrique du campus (Cours, Annales…) ; profil.
  final ValueChanged<String>? onSubject, onOpen;
  final VoidCallback? onChange;

  LibraryScope withBooks(List<Book> books) => LibraryScope(
      books: books,
      exam: exam,
      series: series,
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

  Map<String, int> get lessonsBySubject {
    final counts = <String, int>{};
    for (final r in rows) {
      final subject = r['content']['subject'] as String;
      counts[subject] = (counts[subject] ?? 0) + 1;
    }
    return counts;
  }
}

void openPage(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
