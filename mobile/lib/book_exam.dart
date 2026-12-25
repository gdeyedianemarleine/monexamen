import 'package:flutter/material.dart';
import 'books_model.dart';

/// Examens blancs chronométrés composés avec les livres.
class BookExams extends StatelessWidget {
  const BookExams(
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
  Widget build(BuildContext context) => const Scaffold();
}
