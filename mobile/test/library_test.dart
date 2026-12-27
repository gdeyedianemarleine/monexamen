import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/api_config.dart';
import 'package:mission_reader/book_exam.dart';
import 'package:mission_reader/book_games.dart';
import 'package:mission_reader/book_reader.dart';
import 'package:mission_reader/books_model.dart';
import 'package:mission_reader/design.dart';
import 'package:mission_reader/library.dart';
import 'package:mission_reader/library_covers.dart';
import 'package:mission_reader/library_progress.dart';
import 'package:mission_reader/library_scope.dart' show seriesNames, seriesOf;
import 'package:mission_reader/series.dart' show bacSeries;
import 'package:mission_reader/library_search.dart';
import 'package:shared_preferences/shared_preferences.dart';

Book read(String path) => Book.parse(File(path).readAsStringSync());
Map<String, dynamic> row(String id, String title, String subject) => {
      'id': id,
      'content': {
        'title': title,
        'subject': subject,
        'level': 'BAC',
        'skill': ''
      }
    };

void main() {
  final essai = read('test/fixtures/livre-essai.json');
  final maths = read('assets/livres/bepc-mathematiques.json');
  final calls = <String>[];
  LibraryScope scope([String exam = 'BAC', String series = 'C']) =>
      LibraryScope(
          books: const [],
          exam: exam,
          series: series,
          rows: [
            row('a', 'Bilan comptable', 'Comptabilité'),
            row('b', 'Énergie d’un pendule', 'Physique-Chimie')
          ],
          onLesson: (r) => calls.add('leçon ${r['id']}'),
          onSubject: (s) => calls.add('matière $s'),
          onOpen: (s) => calls.add(s),
          onChange: () => calls.add('profil'));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    bookProgress.forget();
    calls.clear();
  });

  Future<void> show(WidgetTester t, Widget child,
      {Size size = const Size(375, 812), double scale = 1}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        theme: missionTheme(),
        builder: (context, page) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale), disableAnimations: true),
            child: page!),
        home: child));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Widget page(LibraryScope s, [List<Book>? books]) =>
      Scaffold(body: LibraryPage(s, load: () async => books ?? [maths, essai]));

  test('Recherche sans accents dans titres, notions et glossaire', () {
    List<BookHit> look(String q, [String series = 'C']) =>
        searchBooks([essai], series, q);
    expect(look('MOUVEMENTS forces').single.chapter.id, 'test-2');
    expect(look('photosynthese').single.page, 'section-0');
    final energy = look('energie').first;
    expect(energy.chapter.id, 'test-1');
    expect(look('unite vivante').first.where, 'Glossaire : cellule');
    expect(look('introuvable'), isEmpty);
    expect(look('  '), isEmpty);
    expect(look('numéro 4'), hasLength(1));
    expect(look('numéro 4', 'D'), isEmpty);
  });

  test('Un mot absent des titres se trouve dans le texte du cours', () {
    final svt = [read('assets/livres/bac-svt.json')];
    for (final word in ['mitose', 'MITOSE', 'mitose chromosomes']) {
      final hit = searchBooks(svt, 'D', word).first;
      expect((hit.chapter.id, hit.page), ('bac-svt-gametes', 'section-0'),
          reason: word);
    }
    expect(searchBooks(svt, 'C', 'mitose'), isEmpty);
    // Un accent oublié ne gêne pas.
    expect(searchBooks([essai], 'C', 'evolution'), isNotEmpty);
    expect(searchBooks([essai], 'C', '(.*'), isEmpty);
  });

  test('Chaque matière du programme a son rayon et sa couleur', () {
    final groups = jsonDecode(
        File('assets/curriculum.json').readAsStringSync())['progression'];
    final placed = [for (final s in shelves.values) ...s];
    final subjects = {for (final g in groups as List) g['subject'] as String};
    expect(placed, containsAll(subjects));
    expect({for (final s in placed) subjectColor(s)}, hasLength(placed.length));
  });

  testWidgets('Rayons filtrés, raccourcis et matières sans livre', (t) async {
    await show(t, page(scope()));
    expect(find.byType(BookCover), findsOneWidget);
    expect(find.text('10 chapitres'), findsOneWidget);
    for (final (label, action) in [
      ('Toutes les leçons', 'Cours'),
      ('Ateliers', 'Ateliers'),
      ('Annales', 'Annales'),
      ('Banque', 'Banque pédagogique')
    ]) {
      await tap(t, find.text(label));
      expect(calls.last, action);
    }
    expect(find.text('Matières sans livre'), findsOneWidget);
    await tap(t, find.text('Comptabilité'));
    expect(calls.last, 'matière Comptabilité');
    await show(t, page(scope('BAC', 'F4')));
    expect(find.byType(BookCover), findsOneWidget, reason: 'autres séries');
    expect(find.textContaining('Aucun livre n’a encore'), findsOneWidget);
  });

  testWidgets('Série sans chapitre : leçons, ou livre d’une autre série',
      (t) async {
    expect(seriesOf(essai).map((g) => (seriesNames(g.series), g.chapters)),
        [('la série C', 10), ('la série D', 9)]);
    await show(t, page(scope('BAC', 'E')),
        size: const Size(320, 568), scale: 1.6);
    await tap(t, find.widgetWithText(ListTile, 'Physique-Chimie').first);
    expect(t.takeException(), isNull);
    expect(find.textContaining('pas encore de chapitre écrit pour la série E'),
        findsOneWidget);
    await tap(t, find.text('Voir ma leçon'));
    expect(calls.last, 'matière Physique-Chimie');
    await tap(t, find.widgetWithText(ListTile, 'Physique-Chimie').first);
    await tap(t, find.text('Réviser avec la série D'));
    expect(t.takeException(), isNull);
    final book = t.widget<BookPage>(find.byType(BookPage));
    expect((book.scope.series, book.scope.pupil), ('D', 'E'));
    expect(
        find.textContaining(
            'ne suivent pas forcément le programme de la série E'),
        findsOneWidget);
  });

  testWidgets('Tous les livres : rayons et sommaires sans débordement',
      (t) async {
    final books = [
      for (final f in Directory('assets/livres').listSync())
        if (f.path.endsWith('.json')) read(f.path)
    ];
    for (final (size, scale) in [
      (const Size(320, 568), 1.6),
      (const Size(375, 812), 1.0),
      (const Size(1280, 800), 1.0),
    ]) {
      for (final (exam, series) in [
        ('BEPC', ''),
        for (final s in bacSeries) ('BAC', s),
      ]) {
        final s = scope(exam, series).withBooks(books);
        await show(t, page(s, books), size: size, scale: scale);
        expect(t.takeException(), isNull, reason: '$exam $series $size');
        await t.drag(find.byType(Scrollable).first, const Offset(0, -9000));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '$exam $series $size, bas');
        for (final b in s.shelf) {
          await show(t, BookPage(s, b), size: size, scale: scale);
          expect(t.takeException(), isNull,
              reason: '${b.subject} $exam $series $size');
        }
      }
    }
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('Une lecture impossible des livres laisse les leçons', (t) async {
    var broken = true;
    await show(
        t,
        Scaffold(
            body: LibraryPage(scope(), load: () async {
          if (broken) throw const FormatException();
          return [essai];
        })));
    expect(find.text('Réessayer'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'pendule');
    await t.pumpAndSettle();
    await tap(t, find.widgetWithText(ListTile, 'Énergie d’un pendule'));
    expect(calls.last, 'leçon b');
    await t.tap(find.byTooltip('Effacer la recherche'));
    broken = false;
    await t.pumpAndSettle();
    await tap(t, find.text('Réessayer'));
    expect(find.byType(BookCover), findsOneWidget);
  });

  testWidgets('La recherche reste en haut quand rien ne correspond', (t) async {
    // Le campus place la page dans un fondu, qui la centrerait.
    await show(
        t,
        Scaffold(
            body: AnimatedSwitcher(
                duration: Duration.zero,
                child: (page(scope()) as Scaffold).body!)));
    final before = t.getTopLeft(find.byType(TextField));
    await t.enterText(find.byType(TextField), 'zzzz');
    await t.pumpAndSettle();
    expect(find.textContaining('Rien ne correspond'), findsOneWidget);
    expect(t.getTopLeft(find.byType(TextField)), before);
  });

  testWidgets('Un résultat ouvre la page qui contient le mot', (t) async {
    await show(t, page(scope()));
    await t.enterText(find.byType(TextField), 'unité vivante');
    await t.pumpAndSettle();
    await tap(t, find.textContaining('Glossaire : cellule').first);
    expect(find.byType(ChapterReader), findsOneWidget);
    expect(find.text('4 / 7'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Page de livre : ordre, thèmes, série, états et reprise',
      (t) async {
    final s = scope('BAC', 'D').withBooks([essai]);
    await show(t, BookPage(s, essai), size: const Size(375, 2600));
    expect(find.text('Énergie et matière'), findsOneWidget);
    expect(find.text('Chapitre d’essai numéro 4'), findsNothing);
    double y(String text) => t.getTopLeft(find.text(text)).dy;
    expect(y('Mouvements et forces'),
        lessThan(y('Le vivant et son environnement au quotidien')));
    expect(y('Chapitre d’essai numéro 7'), lessThan(y('Communication')));
    expect(find.text('À lire'), findsNWidgets(9));
    await tap(t, find.text('Composer un examen'));
    final exam = t.widget<BookExams>(find.byType(BookExams));
    expect((exam.level, exam.series, exam.subject),
        ('BAC', 'D', 'Physique-Chimie'));
    Navigator.of(t.element(find.byType(BookExams))).pop();
    await t.pumpAndSettle();
    await tap(t, find.text('Jouer'));
    expect(find.byType(BookGames), findsOneWidget);
    Navigator.of(t.element(find.byType(BookGames))).pop();
    await t.pumpAndSettle();
    await tap(t, find.text('Mouvements et forces'));
    await tap(t, find.text('Continuer'));
    expect(find.text('2 / 6'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('En cours · 2 pages lues sur 6'), findsOneWidget);
    await tap(t, find.text('Reprendre la lecture'));
    expect(find.text('2 / 6'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Rien n’est écrit sans accord, tout l’est ensuite', (t) async {
    final store = await SharedPreferences.getInstance();
    final c = essai.chapters.first;
    await bookProgress.load();
    bookProgress.open(c, 'section-1');
    await t.pumpAndSettle();
    expect(store.getKeys().where((k) => k.contains('livres')), isEmpty);
    expect(bookProgress.of(c.id)!.page, 'section-1');

    final flags = jsonEncode({
      'flags': ['rememberGuest']
    });
    await store.setString('student.v2.guest', flags);
    bookProgress.change(c.id, (m) => m.given['t1-1'] = '56');
    await t.pumpAndSettle();
    expect(store.getString('$endpoint/livres'), contains('section-1'));
    bookProgress.forget();
    expect(bookProgress.of(c.id), isNull);
    await bookProgress.load();
    expect(bookProgress.of(c.id)!.given['t1-1'], '56');

    await store.setString('$endpoint/livres', 'illisible');
    bookProgress.forget();
    await bookProgress.load();
    expect(bookProgress.of(c.id), isNull);
  });

  for (final (size, scale) in [
    (const Size(320, 568), 1.6),
    (const Size(375, 812), 1.0),
    (const Size(1280, 800), 1.0)
  ]) {
    testWidgets('Bibliothèque sans débordement à $size × $scale', (t) async {
      bookProgress.open(essai.chapters.first, 'section-0');
      final long = Book('BAC', 'Sciences de la Vie et de la Terre',
          essai.title * 3, essai.chapters);
      await show(t, page(scope(), [essai, long]), size: size, scale: scale);
      expect(t.takeException(), isNull);
      await t.enterText(find.byType(TextField), 'essai');
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await show(
          t,
          Scaffold(
              body: SingleChildScrollView(
                  child: LibraryStrip(scope(), load: () async => [essai]))),
          size: size,
          scale: scale);
      expect(t.takeException(), isNull);
      await tap(t, find.text('Ouvrir la bibliothèque'));
      expect(calls.last, 'Bibliothèque');
      final s = scope().withBooks([essai, long]);
      await show(t, BookPage(s, long), size: size, scale: scale);
      for (var i = 0; i < 8; i++) {
        await t.drag(find.byType(CustomScrollView), const Offset(0, -400));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }
    });
  }
}
