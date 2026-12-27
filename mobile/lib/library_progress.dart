import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'account.dart';
import 'answers.dart';
import 'api_config.dart' show endpoint, offline;
import 'books_model.dart';
import 'design.dart' show missionToast;
import 'main.dart' show remembersLessons;
import 'student.dart' show enableOfflineProgress;
import 'study.dart';

/// Les pages d’un chapitre, dans l’ordre de lecture.
class BookPageRef {
  const BookPageRef(this.id, this.title, [this.section]);
  final String id, title;
  final int? section;
}

List<BookPageRef> pagesOf(Chapter c) => [
      const BookPageRef('ouverture', 'Ouverture du chapitre'),
      for (final (i, s) in c.sections.indexed)
        BookPageRef('section-$i', s.title, i),
      const BookPageRef('retenir', 'À retenir'),
      const BookPageRef('exercices', 'Exercices'),
      const BookPageRef('evaluation', 'Situation d’évaluation'),
      const BookPageRef('suite', 'Pour aller plus loin'),
    ];

bool isRight(Exercise e, String? given, String subject) => e.kind == 'gap'
    ? acceptsAnswer(given, e.answer, subject: subject, question: e.text)
    : given == e.answer;

/// Ce que l’élève a fait dans un chapitre.
class ChapterMark {
  String page = '';
  int touched = 0;
  bool recorded = false, corrected = false;
  final read = <String>{};
  final given = <String, String>{};
  final marks = <int, int>{};

  Map<String, dynamic> get json => {
        'page': page,
        'touched': touched,
        'recorded': recorded,
        'corrected': corrected,
        'read': read.toList(),
        'given': given,
        'marks': {for (final e in marks.entries) '${e.key}': e.value},
      };

  static ChapterMark parse(Map d) {
    final m = ChapterMark()
      ..page = d['page'] as String
      ..touched = d['touched'] as int
      ..recorded = d['recorded'] as bool
      ..corrected = d['corrected'] as bool;
    m.read.addAll((d['read'] as List).cast<String>());
    m.given.addAll((d['given'] as Map).cast<String, String>());
    for (final e in (d['marks'] as Map).entries) {
      m.marks[int.parse(e.key)] = e.value as int;
    }
    return m;
  }
}

enum ChapterStep { fresh, started, done }

typedef ChapterState = ({ChapterStep step, int read, int pages});

final bookProgress = BookProgress();

/// Progression des livres : gardée pour la séance, écrite sur l’appareil
/// seulement si l’élève a accepté la mémorisation.
class BookProgress extends ChangeNotifier {
  BookProgress() {
    study.addListener(() {
      if (study.exam.isEmpty) forget();
    });
  }

  static const sizes = [.9, 1.0, 1.15, 1.35];
  static const sizeNames = ['Petit', 'Normal', 'Grand', 'Très grand'];
  final _marks = <String, ChapterMark>{};
  SharedPreferences? _store;
  String? _loaded;
  int size = 1;

  /// Sous le préfixe effacé par « Effacer mes données élève locales ».
  String get _key => '${account.id ?? endpoint}/livres';

  bool get remembered =>
      account.id != null || _store != null && remembersLessons(_store!);

  void forget() {
    if (_marks.isEmpty && _loaded == null) return;
    _marks.clear();
    _loaded = null;
    size = 1;
    notifyListeners();
  }

  Future<void> load() async {
    try {
      final store = _store = await SharedPreferences.getInstance();
      final key = _key;
      if (_loaded != null && _loaded != key) forget();
      if (_loaded == key) return;
      _loaded = key;
      final raw = remembered ? store.getString(key) : null;
      if (raw != null) {
        final d = jsonDecode(raw) as Map;
        final chapters = {
          for (final e in (d['chapters'] as Map).entries)
            e.key as String: ChapterMark.parse(e.value as Map)
        };
        for (final e in chapters.entries) {
          _marks.putIfAbsent(e.key, () => e.value);
        }
        size = (d['size'] as int).clamp(0, sizes.length - 1);
      }
      notifyListeners();
    } catch (_) {
      // Une progression illisible n’empêche jamais de lire.
    }
  }

  Future<void> _save() async {
    try {
      final store = _store ??= await SharedPreferences.getInstance();
      if (!remembered) return;
      await store.setString(
          _key,
          jsonEncode({
            'schema': 1,
            'size': size,
            'chapters': {for (final e in _marks.entries) e.key: e.value.json}
          }));
    } catch (_) {
      // La séance continue en mémoire.
    }
  }

  ChapterMark? of(String chapter) => _marks[chapter];

  void change(String chapter, void Function(ChapterMark) edit) {
    if (_loaded != null && _loaded != _key) forget();
    _loaded ??= _key;
    final mark = _marks.putIfAbsent(chapter, ChapterMark.new);
    edit(mark);
    mark.touched = DateTime.now().millisecondsSinceEpoch;
    notifyListeners();
    _save();
  }

  void resize(int value) {
    size = value.clamp(0, sizes.length - 1);
    notifyListeners();
    _save();
  }

  void open(Chapter c, String page) => change(
      c.id,
      (m) => m
        ..page = page
        ..read.add(page));

  ChapterState stateOf(Chapter c) {
    final pages = pagesOf(c), mark = _marks[c.id];
    final read =
        mark == null ? 0 : pages.where((p) => mark.read.contains(p.id)).length;
    final answered = mark != null &&
        c.exercises
            .where((e) => e.automatic)
            .every((e) => mark.given.containsKey(e.id));
    return (
      step: read == 0
          ? ChapterStep.fresh
          : read == pages.length && answered
              ? ChapterStep.done
              : ChapterStep.started,
      read: read,
      pages: pages.length
    );
  }

  /// Part des pages ouvertes, entre 0 et 1.
  double ratio(List<Chapter> chapters) {
    var read = 0, pages = 0;
    for (final c in chapters) {
      final s = stateOf(c);
      read += s.read;
      pages += s.pages;
    }
    return pages == 0 ? 0 : read / pages;
  }

  Chapter? latest(Iterable<Chapter> chapters) {
    Chapter? best;
    for (final c in chapters) {
      final mark = _marks[c.id];
      if (mark == null) continue;
      if (best == null || mark.touched > _marks[best.id]!.touched) best = c;
    }
    return best;
  }

  Future<void> enable(BuildContext context) async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                scrollable: true,
                title: const Text('Reprendre plus tard ?'),
                content: const Text(
                    'Mémoriser mes pages, mes réponses, mes étapes et mes notes sur ce téléphone. Ces données locales ne sont pas chiffrées. Tu peux désactiver la mémorisation dans les préférences du profil.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Annuler')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Activer'))
                ]));
    if (yes != true) return;
    final ok = await enableOfflineProgress();
    if (ok) {
      _store ??= await SharedPreferences.getInstance();
      await _save();
      notifyListeners();
    }
    if (context.mounted) {
      missionToast(context,
          ok ? 'Tu reprendras ta lecture ici.' : 'Sauvegarde indisponible');
    }
  }
}

/// Proposé tant que rien n’est mémorisé, seulement dans la version locale.
class SaveReadingButton extends StatelessWidget {
  const SaveReadingButton({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: bookProgress,
      builder: (context, _) => !offline || bookProgress.remembered
          ? const SizedBox.shrink()
          : TextButton.icon(
              onPressed: () => bookProgress.enable(context),
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const Text('Activer la reprise de lecture')));
}
