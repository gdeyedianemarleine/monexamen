import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/books_model.dart';
import 'package:mission_reader/capsules.dart' show capsules;

/// Contrôle de tous les livres embarqués. Un fichier par matière et niveau.
void main() {
  final files = Directory('assets/livres')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  final progression = {
    for (final p in jsonDecode(
        File('assets/curriculum.json').readAsStringSync())['progression'])
      p['id'] as String: p as Map
  };
  final lessons = {
    for (final r in jsonDecode(
        File('assets/offline.json').readAsStringSync())['lessons'])
      (r['content']['level'], r['content']['subject'], r['content']['title'])
  };
  final seen = <String>{};
  for (final file in files) {
    test('Livre ${file.uri.pathSegments.last}', () {
      final book = Book.parse(file.readAsStringSync());
      // loadLibrary choisit les livres d’un niveau d’après leur nom de fichier.
      expect(file.uri.pathSegments.last,
          startsWith('${book.level.toLowerCase()}-'));
      for (final c in book.chapters) {
        expect(seen.add(c.id), isTrue, reason: c.id);
        expect(c.refs, isNotEmpty, reason: '${c.id} : programme');
        for (final id in c.refs) {
          expect(progression[id]?['subject'], book.subject,
              reason: '${c.id} : $id');
          expect(progression[id]?['level'], book.level,
              reason: '${c.id} : $id');
        }
        for (final title in c.lessons) {
          expect(lessons, contains((book.level, book.subject, title)),
              reason: c.id);
        }
        if (c.capsule != null) {
          expect(capsules.map((e) => e.id), contains(c.capsule), reason: c.id);
        }
        expect(c.sections.length, greaterThanOrEqualTo(2), reason: c.id);
        expect(c.exercises.where((e) => e.automatic).length,
            greaterThanOrEqualTo(8),
            reason: '${c.id} : exercices corrigés automatiquement');
        for (final level in [1, 2, 3]) {
          expect(c.exercises.any((e) => e.level == level), isTrue,
              reason: '${c.id} : niveau $level');
        }
        expect(c.evaluation.total, 20, reason: '${c.id} : barème');
      }
    });
  }
}
