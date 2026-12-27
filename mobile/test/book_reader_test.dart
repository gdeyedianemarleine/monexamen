import 'dart:io';
import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/api_config.dart';
import 'package:mission_reader/book_exam.dart';
import 'package:mission_reader/book_figures.dart';
import 'package:mission_reader/book_reader.dart';
import 'package:mission_reader/book_reader_blocks.dart';
import 'package:mission_reader/book_reader_work.dart';
import 'package:mission_reader/books_model.dart';
import 'package:mission_reader/capsules.dart' show CapsuleView;
import 'package:mission_reader/design.dart';
import 'package:mission_reader/library_progress.dart';
import 'package:mission_reader/library_scope.dart';
import 'package:mission_reader/study.dart';
import 'package:mission_reader/workshops.dart' show workshopRows;
import 'package:shared_preferences/shared_preferences.dart';

Book read(String path) => Book.parse(File(path).readAsStringSync());

void main() {
  final essai = read('test/fixtures/livre-essai.json');
  final maths = read('assets/livres/bepc-mathematiques.json');
  final opened = <String>[];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    study.clear();
    bookProgress.forget();
    opened.clear();
  });

  Future<void> show(WidgetTester t, Book book,
      {Size size = const Size(375, 812),
      double scale = 1,
      String? page,
      Chapter? chapter,
      List<Map<String, dynamic>> rows = const []}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    // Les gros fichiers passent par un vrai calcul en arrière-plan.
    await t.runAsync(() async {
      await curriculumGroups();
      await workshopRows();
    });
    await t.pumpWidget(MaterialApp(
        theme: missionTheme(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale), disableAnimations: true),
            child: child!),
        home: ChapterReader(
            key: UniqueKey(),
            scope: LibraryScope(
                books: [book],
                exam: book.level,
                series: chapter?.series.firstOrNull ??
                    (book.level == 'BAC' ? 'C' : ''),
                rows: rows,
                onLesson: (r) => opened.add(r['id'])),
            book: book,
            chapter: chapter ?? book.chapters.first,
            page: page)));
    // Les réponses déjà prêtes arrivent hors du temps simulé.
    await t.runAsync(() async {});
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  for (final (size, scale) in [
    (const Size(320, 568), 1.6),
    (const Size(375, 812), 1.0),
    (const Size(1280, 800), 1.0)
  ]) {
    for (final book in [essai, maths]) {
      testWidgets('${book.title} : toutes les pages à $size × $scale',
          (t) async {
        await show(t, book, size: size, scale: scale);
        final pages = pagesOf(book.chapters.first);
        for (var i = 0; i < pages.length; i++) {
          expect(find.text('${i + 1} / ${pages.length}'), findsOneWidget);
          expect(t.takeException(), isNull, reason: pages[i].id);
          if (i + 1 < pages.length) {
            await t.tap(find.text('Continuer'));
            await t.pumpAndSettle();
          }
        }
        expect(find.text('Terminer'), findsOneWidget);
        expect(bookProgress.stateOf(book.chapters.first).read, pages.length);
        // Très grand texte choisi par l’élève, en plus du réglage du système.
        bookProgress.resize(3);
        for (final p in pages) {
          await show(t, book, size: size, scale: scale, page: p.id);
          expect(t.takeException(), isNull, reason: '${p.id}, très grand');
        }
      });
    }
  }

  testWidgets('Tous les blocs sont rendus, chacun avec son libellé', (t) async {
    await show(t, essai, page: 'section-0', size: const Size(375, 6000));
    for (final label in [
      'Définition  Photosynthèse',
      'Propriété  Conservation',
      'Énergie électrique',
      'Méthode  Lire un graphique',
      'Exemple résolu  Énergie d’une lampe',
      'Attention',
      'À prévoir',
      'Comparaison'
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.byType(BookTable), findsNWidgets(2));
    expect(find.byType(CapsuleView), findsOneWidget);
    await show(t, essai, page: 'section-1', size: const Size(375, 6000));
    expect(find.byType(BookFigureView), findsNWidgets(8));
  });

  testWidgets('Un mot du glossaire ouvre sa définition', (t) async {
    await show(t, essai, page: 'section-0');
    final links = <TextSpan>[];
    for (final w in t.widgetList<RichText>(find.byType(RichText))) {
      w.text.visitChildren((s) {
        if (s is TextSpan && s.recognizer is TapGestureRecognizer) links.add(s);
        return true;
      });
    }
    expect(links.map((s) => s.text), ['énergie', 'cellule']);
    (links.first.recognizer! as TapGestureRecognizer).onTap!();
    await t.pumpAndSettle();
    expect(find.textContaining('Grandeur qui permet'), findsOneWidget);
  });

  test('Mots entiers, pluriels et accents du glossaire', () {
    List<String> found(String word, String text) {
      final f = TermFinder([(word: word, meaning: '-')]);
      return [for (final (a, b, _) in f.find(text)) text.substring(a, b)];
    }

    expect(found('cellule', 'Deux cellules.'), ['cellules']);
    expect(found('cellule', 'Un organe multicellulaire'), isEmpty);
    expect(found('état', 'l’état initial'), ['état']);
    expect(found('état', 'étatique'), isEmpty);
    expect(found('A (aire)', 'Ici A (aire) vaut 2'), ['A (aire)']);
  });

  testWidgets('Clavier, sommaire et taille du texte', (t) async {
    await show(t, essai);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.pumpAndSettle();
    expect(find.text('2 / 7'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Sommaire du chapitre'));
    await tap(t, find.widgetWithText(ListTile, 'À retenir'));
    expect(find.text('4 / 7'), findsOneWidget);
    await tap(t, find.byTooltip('Régler la taille du texte'));
    final before =
        t.getSize(find.text('Une courbe montre une évolution.')).height;
    await tap(t, find.text('Très grand'));
    expect(t.getSize(find.text('Une courbe montre une évolution.')).height,
        greaterThan(before));
  });

  testWidgets('Exercices : correction, indice, corrigé, score et reprise',
      (t) async {
    if (offline) await study.select('BAC', 'C');
    await show(t, essai, page: 'exercices');
    await tap(t, find.text('54'));
    expect(find.text('À revoir · Réponse attendue : 56'), findsOneWidget);
    await tap(t, find.text('56'));
    expect(bookProgress.of('test-1')!.given['t1-1'], '54');
    await tap(t, find.text('Vrai'));
    expect(find.text('Réponse juste'), findsOneWidget);
    await tap(t, find.text('Vérifier ma réponse'));
    expect(find.text('Écris une réponse avant de vérifier.'), findsOneWidget);
    await tap(t, find.text('Voir un indice').first);
    expect(find.text('Sa formule est CO₂.'), findsOneWidget);
    await tap(t, find.text('Comparer avec le corrigé'));
    expect(
        find.text('Sans lumière, la photosynthèse s’arrête.'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Dioxyde de carbone');
    await tap(t, find.text('Vérifier ma réponse'));
    expect(find.text('Réponse juste'), findsNWidgets(2));
    expect(find.text('Ton résultat : 3 sur 4'), findsOneWidget);
    if (offline) {
      expect(find.text('Score ajouté à ta progression.'), findsOneWidget);
      final saved = study.results.single;
      expect((saved['kind'], saved['subject'], saved['score'], saved['total']),
          ('Exercices', 'Physique-Chimie', 3, 4));
    } else {
      // Sans compte ouvert, l’échec est dit et peut être repris.
      expect(account.id, isNull);
      expect(find.text('Réessayer l’enregistrement'), findsOneWidget);
    }
    await tap(t, find.text('Recommencer les exercices'));
    expect(find.text('0 sur 3 questions corrigées · 0 sur 4 points'),
        findsOneWidget);
    expect(find.text('Dioxyde de carbone'), findsNothing);
  });

  testWidgets('Évaluation : chronomètre et auto-évaluation', (t) async {
    await show(t, essai, page: 'evaluation');
    expect(find.text('Le total est de 30 sacs.'), findsNothing);
    await tap(t, find.text('Lancer 30 min'));
    expect(find.text('Mettre en pause'), findsOneWidget);
    await tap(t, find.text('Voir le corrigé et me noter'));
    expect(find.byIcon(Icons.timer_outlined), findsNothing);
    expect(find.text('Le total est de 30 sacs.'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tap(t, find.byTooltip('Ajouter un point à la question 1'));
    }
    await tap(t, find.byTooltip('Retirer un point à la question 1'));
    await tap(t, find.byTooltip('Retirer un point à la question 2'));
    expect(find.text('Ton auto-évaluation : 2 sur 20'), findsOneWidget);
    expect(study.results, isEmpty);
    await tap(t, find.text('Refaire l’évaluation'));
    expect(find.text('Lancer 30 min'), findsOneWidget);
  });

  testWidgets('Le retour prévient quand le chronomètre tourne', (t) async {
    await show(t, essai, page: 'evaluation');
    await tap(t, find.text('Lancer 30 min'));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Quitter cette évaluation ?'), findsOneWidget);
    await tap(t, find.text('Continuer l’évaluation'));
    expect(find.text('Mettre en pause'), findsOneWidget);
    // Le corrigé ouvert, l’élève a fini : plus rien à perdre.
    await tap(t, find.text('Voir le corrigé et me noter'));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Quitter cette évaluation ?'), findsNothing);
  });

  testWidgets('Un titre agrandi ne coupe aucun mot', (t) async {
    const titles = [
      'Induction électromagnétique',
      'Les institutions juridictionnelles',
      'Histoire-Géographie'
    ];
    await t.pumpWidget(MaterialApp(
        home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Center(
                child: SizedBox(
                    width: 280,
                    child: Column(children: [
                      for (final title in titles) BookHeading(title, size: 26)
                    ]))))));
    for (final title in titles) {
      final text = t.renderObject<RenderParagraph>(find.descendant(
          of: find.text(title), matching: find.byType(RichText)));
      for (final word in RegExp(r'[^ -]+').allMatches(title)) {
        final lines = text.getBoxesForSelection(
            TextSelection(baseOffset: word.start, extentOffset: word.end));
        expect(lines, hasLength(1), reason: word[0]);
      }
    }
  });

  test('Le chronomètre s’arrête à zéro', () {
    final clock = EvaluationClock(30);
    expect(clock.label, '30:00');
    clock.left = Duration.zero;
    expect(clock.over, isTrue);
    clock.reset();
    expect(clock.started, isFalse);
    clock.dispose();
  });

  testWidgets('Pour aller plus loin : leçons, programme, chapitre suivant',
      (t) async {
    final c = maths.chapters.first;
    await show(t, maths, page: 'suite', rows: [
      {
        'id': 'thales',
        'content': {
          'title': c.lessons.first,
          'subject': 'Mathématiques',
          'level': 'BEPC'
        }
      }
    ]);
    await t.runAsync(() async {});
    await t.pumpAndSettle();
    await tap(t, find.text(c.lessons.first));
    expect(opened, ['thales']);
    expect(find.text('Progression DPFC 2026-2027, 3e, page 5'), findsWidgets);
    await tap(t, find.text('Composer un examen'));
    expect(t.widget<BookExams>(find.byType(BookExams)).chapter, c.id);
    Navigator.of(t.element(find.byType(BookExams))).pop();
    await t.pumpAndSettle();

    await show(t, essai, page: 'suite');
    expect(find.text('Ateliers'), findsNothing, reason: 'identifiant absent');
    await tap(t, find.text('Mouvements et forces'));
    expect(find.text('Chapitre 2'), findsOneWidget);
    expect(find.text('1 / 6'), findsOneWidget);
  });

  // Tous les livres embarqués, toutes les pages, au plus étroit et au plus grand.
  for (final file in Directory('assets/livres')
      .listSync()
      .map((f) => f.path)
      .where((p) => p.endsWith('.json'))
      .toList()
    ..sort()) {
    testWidgets('Aucun débordement dans $file', (t) async {
      final book = read(file);
      for (final (size, scale, grow) in [
        (const Size(320, 568), 1.6, 3),
        (const Size(320, 568), 1.0, 1),
        (const Size(1280, 800), 1.0, 1),
      ]) {
        for (final c in book.chapters) {
          for (final p in pagesOf(c)) {
            bookProgress.resize(grow);
            await show(t, book,
                size: size, scale: scale, chapter: c, page: p.id);
            expect(t.takeException(), isNull, reason: '${c.id} ${p.id} $size');
          }
        }
      }
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
