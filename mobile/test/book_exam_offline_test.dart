import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/api_config.dart' show offline;
import 'package:mission_reader/book_exam.dart';
import 'package:mission_reader/book_exam_engine.dart';
import 'package:mission_reader/book_exam_formats.dart';
import 'package:mission_reader/books_model.dart';
import 'package:mission_reader/design.dart';
import 'package:mission_reader/practice.dart';
import 'package:mission_reader/study.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'book_exam_support.dart';

/// Passe dans les deux variantes : avec compte simulé, puis hors ligne.
const consent = {'student.v2.guest': '{"flags":["rememberGuest"]}'};
const draftKey = 'mission.book-exam.v1.BEPC.';

void main() {
  late DateTime clock;
  late List<Map<String, dynamic>> posted;
  late http.Client previous;
  setUp(() {
    clock = DateTime.utc(2026, 5, 4, 8);
    SharedPreferences.setMockInitialValues({});
    study.clear();
    posted = [];
    previous = account.client;
    account.client = MockClient((req) async {
      http.Response json(Object data) =>
          http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
      if (req.url.path == '/api/accounts') {
        return json({'id': 'profil', 'alias': 'pseudonyme', 'token': 'jeton'});
      }
      posted.add(jsonDecode(utf8.decode(req.bodyBytes)));
      return json({'exam': 'BEPC', 'series': '', 'results': posted});
    });
  });
  tearDown(() {
    study.clear();
    account.client = previous;
  });

  /// Résultats réellement transmis au parcours.
  List<Map<String, dynamic>> results() => offline ? study.results : posted;
  Future<void> enter() async {
    if (offline) {
      await study.select('BEPC', '');
    } else {
      await account.login('pseudonyme', 'synthétique');
    }
  }

  Future<void> open(WidgetTester t,
      {List<Book>? books,
      String level = 'BEPC',
      String series = '',
      String? subject,
      String? chapter,
      Size size = const Size(375, 812),
      double scale = 1}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        theme: missionTheme(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale), disableAnimations: true),
            child: child!),
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => BookExamDesk(
                                books: books ?? [sampleBook()],
                                level: level,
                                series: series,
                                subject: subject,
                                chapter: chapter,
                                workshops: const [],
                                random: Random(3),
                                now: () => clock))),
                    child: const Text('Ouvrir'))))));
    await t.tap(find.text('Ouvrir'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  Future<void> tap(WidgetTester t, String text) async {
    final f = find.textContaining(text).last;
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull, reason: text);
  }

  Future<void> start(WidgetTester t, [String format = 'Interrogation']) async {
    await tap(t, format);
    await tap(t, 'Composer mon épreuve');
    await tap(t, 'Commencer l’épreuve');
  }

  Future<void> later(WidgetTester t, Duration d) async {
    clock = clock.add(d);
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    if (account.id != null) await account.logout();
  }

  testWidgets('En-tête, épreuve sans correction, remise unique et note',
      (t) async {
    await enter();
    await open(t);
    await tap(t, 'Composer mon épreuve');
    for (final s in [
      'Entraînement MISSION',
      'Ce sujet n’est pas un sujet officiel.',
      'Durée :',
      '15 min',
      '20 points'
    ]) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    await tap(t, 'Commencer l’épreuve');
    expect(find.textContaining('Question 1 sur 10'), findsOneWidget);
    await tap(t, 'Marquer à revoir');
    final handle = t.ensureSemantics();
    await tap(t, 'Voir le plan');
    expect(find.text('0 réponse · 10 vides · 1 à revoir'), findsOneWidget);
    expect(find.bySemanticsLabel('Question 1, vide, à revoir'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Question 4, vide'));
    await t.pumpAndSettle();
    expect(find.textContaining('Question 4 sur 10'), findsOneWidget);
    handle.dispose();
    for (var i = 4; i < 10; i++) {
      expect(find.textContaining('Explication'), findsNothing);
      expect(find.textContaining('Réponse attendue'), findsNothing);
      await tap(t, 'Passer à la suivante');
    }
    await tap(t, 'Relire ma copie');
    await tap(t, 'Remettre ma copie');
    expect(find.textContaining('10 questions sans réponse'), findsOneWidget);
    await tap(t, 'Continuer l’épreuve');
    expect(results(), isEmpty);
    await tap(t, 'Remettre ma copie');
    final button = find.descendant(
        of: find.byType(AlertDialog), matching: find.byType(FilledButton));
    await t.tap(button);
    await t.tap(button, warnIfMissed: false);
    await t.pumpAndSettle();
    expect(find.text('Copie remise'), findsOneWidget);
    expect(find.text('0 / 20'), findsOneWidget);
    expect(find.text('Résultat enregistré dans ton parcours.'), findsOneWidget);
    expect(find.text('À relire en premier'), findsOneWidget);
    await later(t, const Duration(hours: 1));
    expect(results(), hasLength(1));
    expect(results().single, containsPair('kind', 'Interrogations'));
    expect(results().single, containsPair('subject', 'Mathématiques'));
    expect(results().single, containsPair('score', 0));
    expect(results().single, containsPair('total', 80));
    await tap(t, 'Refaire mes erreurs (10)');
    expect(find.byType(Practice), findsOneWidget);
    await close(t);
  });

  testWidgets('L’échéance passée en arrière-plan remet la copie une fois',
      (t) async {
    await enter();
    await open(t);
    await start(t);
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    clock = clock.add(const Duration(minutes: 40));
    for (final state in const [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    await t.pumpAndSettle();
    expect(find.text('Temps écoulé, copie remise'), findsOneWidget);
    await later(t, const Duration(minutes: 1));
    expect(results(), hasLength(1));
    await close(t);
  });

  testWidgets('Une réponse donnée après l’échéance ne compte pas', (t) async {
    await enter();
    await open(t);
    await start(t);
    final pick = find.byIcon(Icons.radio_button_unchecked);
    while (pick.evaluate().isEmpty) {
      await tap(t, 'Passer à la suivante');
    }
    clock = clock.add(const Duration(minutes: 15));
    await t.tap(pick.first);
    await t.pumpAndSettle();
    expect(find.text('Temps écoulé, copie remise'), findsOneWidget);
    expect(find.textContaining('Sans réponse'), findsNWidgets(10));
    expect(results().single['score'], 0);
    await close(t);
  });

  testWidgets('Le temps écoulé ferme la confirmation de remise', (t) async {
    await enter();
    await open(t);
    await start(t);
    await tap(t, 'Voir le plan');
    await tap(t, 'Remettre ma copie');
    expect(find.byType(AlertDialog), findsOneWidget);
    await later(t, const Duration(minutes: 20));
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Temps écoulé, copie remise'), findsOneWidget);
    expect(results(), hasLength(1));
    await close(t);
  });

  testWidgets('Les alertes sont annoncées dans une zone vivante', (t) async {
    final handle = t.ensureSemantics();
    await open(t);
    await start(t);
    void live(String text) => expect(
        t.getSemantics(find.text(text)).flagsCollection.isLiveRegion, isTrue);
    live('Épreuve en cours');
    expect(find.bySemanticsLabel('Temps restant : 15 min'), findsOneWidget);
    await later(t, const Duration(minutes: 7, seconds: 30));
    live('Mi-temps passée');
    await later(t, const Duration(minutes: 2, seconds: 30));
    live('Moins de 5 minutes');
    await later(t, const Duration(minutes: 4));
    live('Dernière minute');
    expect(find.text('01:00'), findsOneWidget);
    handle.dispose();
    await close(t);
  });

  testWidgets('La partie rédigée est notée par l’élève et le reste affiché',
      (t) async {
    await enter();
    await open(t);
    await start(t, 'Devoir');
    await tap(t, 'Voir le plan');
    final tiles = find.byIcon(Icons.edit_note_rounded);
    await t.ensureVisible(tiles.first);
    await t.tap(tiles.first);
    await t.pumpAndSettle();
    expect(find.text('Situation'), findsOneWidget);
    await tap(t, 'J’ai rédigé sur ma feuille');
    await tap(t, 'Passer à la suivante');
    await t.enterText(find.byType(TextField), 'Ma démonstration');
    await tap(t, 'Voir le plan');
    expect(find.textContaining('2 réponses ·'), findsOneWidget);
    await tap(t, 'Remettre ma copie');
    await tap(t, 'Remettre ma copie');
    expect(
        find.textContaining('Il te reste 2 réponses à noter'), findsOneWidget);
    expect(find.text('Ta réponse : Ma démonstration'), findsOneWidget);
    expect(find.text('Ta réponse est sur ta feuille.'), findsOneWidget);
    expect(results().single['kind'], 'Devoirs');
    expect(results().single['score'], 0);
    final waiting = find.textContaining('Combien de points te donnes-tu');
    expect(waiting, findsNWidgets(2));
    for (var n = 0; n < 2; n++) {
      final box =
          find.ancestor(of: waiting.first, matching: find.byType(Column)).first;
      final pick = find.descendant(of: box, matching: find.byType(InkWell));
      await t.ensureVisible(pick.last);
      await t.pump();
      await t.tap(pick.last);
      await t.pumpAndSettle();
    }
    expect(find.textContaining('pour la partie rédigée, auto-évaluée'),
        findsOneWidget);
    expect(find.textContaining('La partie auto-évaluée n’y figure pas'),
        findsOneWidget);
    expect(results(), hasLength(1));
    await close(t);
  });

  testWidgets('Quitter demande confirmation, sans rien enregistrer', (t) async {
    await enter();
    await open(t);
    await start(t);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.textContaining('tes réponses seront perdues'), findsOneWidget);
    await tap(t, 'Continuer l’épreuve');
    expect(find.textContaining('Question 1 sur'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await tap(t, 'Quitter sans terminer');
    expect(find.text('Ouvrir'), findsOneWidget);
    expect(results(), isEmpty);
    await close(t);
  });

  testWidgets('Sans accord, aucune copie n’est écrite', (t) async {
    await open(t);
    await start(t);
    await tap(t, 'Marquer à revoir');
    await later(t, const Duration(seconds: 5));
    await close(t);
    final store = await SharedPreferences.getInstance();
    expect(store.getKeys().where((k) => k.contains('book-exam')), isEmpty);
  });

  testWidgets('Une copie sans accord est effacée à l’ouverture', (t) async {
    SharedPreferences.setMockInitialValues({draftKey: '{}'});
    await open(t);
    final store = await SharedPreferences.getInstance();
    expect(store.containsKey(draftKey), isFalse);
    await close(t);
  });

  testWidgets('Avec l’accord, l’épreuve reprend et le temps a couru',
      (t) async {
    SharedPreferences.setMockInitialValues(consent);
    await open(t);
    await start(t);
    await tap(t, 'Marquer à revoir');
    await tap(t, 'Passer à la suivante');
    await close(t);
    clock = clock.add(const Duration(minutes: 5));
    await open(t);
    expect(find.text('Une épreuve est en cours'), findsOneWidget);
    expect(find.text('Composer mon épreuve'), findsNothing);
    expect(find.textContaining('Temps restant : 10 min'), findsOneWidget);
    await tap(t, 'Reprendre l’épreuve');
    expect(find.textContaining('Question 2 sur 10'), findsOneWidget);
    expect(find.text('10:00'), findsOneWidget);
    await close(t);
    await open(t);
    await tap(t, 'Abandonner l’épreuve');
    await tap(t, 'Abandonner l’épreuve');
    expect(find.text('Composer mon épreuve'), findsOneWidget);
    final store = await SharedPreferences.getInstance();
    expect(store.containsKey(draftKey), isFalse);
    await close(t);
  });

  testWidgets('Une copie abîmée est écartée avec un message', (t) async {
    SharedPreferences.setMockInitialValues(
        {...consent, draftKey: '{"schema":1}'});
    await open(t);
    expect(find.textContaining('illisible'), findsOneWidget);
    expect(find.text('Composer mon épreuve'), findsOneWidget);
    await close(t);
  });

  testWidgets('Une reprise après l’échéance n’enregistre qu’un résultat',
      (t) async {
    SharedPreferences.setMockInitialValues(consent);
    await study.select('BEPC', '');
    await open(t);
    await start(t);
    await close(t);
    clock = clock.add(const Duration(days: 1));
    await open(t);
    await tap(t, 'Corriger ma copie');
    expect(find.text('Temps écoulé, copie remise'), findsOneWidget);
    expect(study.results, hasLength(1));
    await close(t);
    await open(t);
    expect(find.text('Une épreuve est en cours'), findsNothing);
    expect(study.results, hasLength(1));
    await close(t);
  }, skip: !offline);

  testWidgets('Un autre parcours actif n’est pas crédité', (t) async {
    await enter();
    await study.select('BEPC', '');
    posted.clear();
    await open(t, level: 'BAC', series: 'C', books: [sampleBook(level: 'BAC')]);
    await start(t);
    await later(t, const Duration(minutes: 15));
    expect(find.textContaining('ton parcours actuel est BEPC'), findsOneWidget);
    expect(results(), isEmpty);
    await close(t);
  });

  testWidgets('Une session fermée efface la copie', (t) async {
    await enter();
    await open(t);
    await start(t);
    await account.logout();
    await t.pumpAndSettle();
    expect(find.text('Session terminée'), findsOneWidget);
    expect(results(), isEmpty);
    await close(t);
  }, skip: offline);

  testWidgets('Bibliothèque vide, série absente, matière sans livre',
      (t) async {
    await open(t, books: []);
    expect(find.text('Aucun livre pour le moment'), findsOneWidget);
    await close(t);
    await open(t, level: 'BAC', books: [sampleBook(level: 'BAC')]);
    expect(find.text('Choisis ta série'), findsOneWidget);
    await close(t);
    await open(t,
        level: 'BAC', series: 'G2', books: [sampleBook(level: 'BAC')]);
    expect(find.text('Aucun chapitre pour la série G2'), findsOneWidget);
    expect(find.text('Composer mon épreuve'), findsNothing);
    await close(t);
    await open(t, subject: 'Anglais');
    expect(find.textContaining('Aucun livre d’Anglais'), findsOneWidget);
    await tap(t, 'Composer mon épreuve');
    expect(find.text('Choisis d’abord une matière.'), findsOneWidget);
    await close(t);
  });

  testWidgets('Un chapitre présélectionné et un sujet trop court', (t) async {
    await open(t, subject: 'Mathématiques', chapter: 'chapitre-1');
    await tap(t, 'Examen blanc');
    await tap(t, 'Composer mon épreuve');
    expect(find.text('Sujet plus court que prévu'), findsOneWidget);
    expect(find.text('Chapitre numéro 1 avec un titre assez long'),
        findsOneWidget);
    await tap(t, 'Modifier la composition');
    await tap(t, 'Chapitre numéro 1');
    await tap(t, 'Composer mon épreuve');
    expect(find.text('Coche au moins un chapitre.'), findsOneWidget);
    await close(t);
  });

  Book realBook(PublishedFormat f) => Directory('assets/livres')
      .listSync()
      .whereType<File>()
      .where((file) => file.path.endsWith('.json'))
      .map((file) => Book.parse(file.readAsStringSync()))
      .firstWhere((b) => b.level == f.level && b.subject == f.subject);

  for (final f in publishedFormats) {
    testWidgets(
        'Format ${f.level} ${f.series} ${f.subject} : structure lisible, 320 x1,6',
        (t) async {
      await open(t,
          size: const Size(320, 568),
          scale: 1.6,
          level: f.level,
          series: f.series,
          subject: f.subject,
          books: [realBook(f)]);
      expect(find.text('Examen blanc · ${formatMinutes(f.minutes)}'),
          findsOneWidget);
      await tap(t, 'Examen blanc');
      await tap(t, 'Composer mon épreuve');
      expect(
          find.text(
              'Inspiré du format publié par la DPFC. Ce sujet n’est pas un sujet officiel.'),
          findsOneWidget);
      expect(find.text(formatMinutes(f.minutes)), findsNWidgets(2));
      expect(
          find.text(f.coefficient == null ? 'non précisé' : '${f.coefficient}'),
          findsOneWidget);
      for (final part in f.parts) {
        expect(find.text('${part.nature}, ${part.points} points'), findsWidgets,
            reason: part.name);
      }
      expect(find.textContaining('Ton sujet suit ces exercices'),
          f.followable ? findsOneWidget : findsNothing);
      if (f.missing.isNotEmpty) expect(find.text(f.missing), findsOneWidget);
      await tap(t, 'Commencer l’épreuve');
      if (f.followable) {
        expect(find.text(f.parts.first.tasks.first.label), findsOneWidget);
      }
      await tap(t, 'Voir le plan');
      for (final task in [for (final p in f.parts) ...p.tasks]) {
        expect(find.text(task.label), findsOneWidget);
      }
      await tap(t, 'Remettre ma copie');
      await tap(t, 'Remettre ma copie');
      expect(find.text('Copie remise'), findsOneWidget);
      await close(t);
    });
  }

  testWidgets('La durée suit la matière, une autre durée quitte la structure',
      (t) async {
    final svt =
        publishedFormat('BEPC', '', 'Sciences de la Vie et de la Terre')!;
    await open(t,
        books: [sampleBook(), realBook(svt), sampleBook(subject: 'EPS')]);
    await tap(t, 'Examen blanc');
    expect(find.text('Examen blanc · 2 h'), findsOneWidget);
    await tap(t, svt.subject);
    expect(find.text('Examen blanc · 1 h 30'), findsOneWidget);
    await tap(t, '3 h');
    await tap(t, 'Composer mon épreuve');
    expect(find.textContaining('ne permettent pas de suivre cette structure'),
        findsOneWidget);
    await tap(t, 'Modifier la composition');
    // Aucun format trouvé : durée et page d’avant.
    await tap(t, 'EPS');
    expect(find.text('Examen blanc · 2 h'), findsOneWidget);
    await tap(t, 'Composer mon épreuve');
    expect(find.text('Structure de l’épreuve'), findsNothing);
    expect(find.text('Ce sujet n’est pas un sujet officiel.'), findsOneWidget);
    await tap(t, 'Modifier la composition');
    await tap(t, 'Devoir');
    await tap(t, svt.subject);
    await tap(t, 'Composer mon épreuve');
    expect(find.text('Structure de l’épreuve'), findsNothing);
    await close(t);
  });

  for (final old in [true, false]) {
    testWidgets(
        old
            ? 'Une copie d’avant les formats reprend et se corrige'
            : 'Une copie au format publié reprend et se corrige', (t) async {
      final f = publishedFormat('BEPC', '', 'Mathématiques')!;
      final book = realBook(f);
      final paper =
          ExamPool(book: book, series: '', chapters: book.chapters, all: true)
              .compose(
                  book: book,
                  series: '',
                  scope: 'Tout le livre',
                  format: ExamFormat.mock,
                  random: Random(2));
      final data = jsonDecode(jsonEncode(ExamCopy(paper, clock).toJson()));
      for (final q in data['paper']['questions']) {
        if (old) (q as Map).remove('part');
      }
      SharedPreferences.setMockInitialValues(
          {...consent, draftKey: jsonEncode(data)});
      clock = clock.add(const Duration(minutes: 30));
      await open(t, books: [book]);
      expect(find.textContaining('Temps restant : 1 h 30'), findsOneWidget);
      await tap(t, 'Reprendre l’épreuve');
      expect(find.text('Exercice 1 · Test objectif'),
          old ? findsNothing : findsOneWidget);
      await tap(t, 'Voir le plan');
      await tap(t, 'Remettre ma copie');
      await tap(t, 'Remettre ma copie');
      expect(find.text('Copie remise'), findsOneWidget);
      await close(t);
    });
  }

  for (final (size, scale) in const [
    (Size(320, 568), 1.6),
    (Size(375, 812), 1.0),
    (Size(1280, 800), 1.0)
  ]) {
    testWidgets('Aucun débordement en ${size.width.toInt()} x$scale',
        (t) async {
      await open(t,
          size: size,
          scale: scale,
          level: 'BAC',
          series: 'C',
          books: [
            sampleBook(level: 'BAC'),
            sampleBook(
                level: 'BAC', subject: 'Sciences de la Vie et de la Terre')
          ]);
      await tap(t, 'Choisir mes chapitres');
      await tap(t, 'Tout le livre');
      await start(t, 'Examen blanc');
      final label = t.widget<Text>(find.textContaining('Question 1 sur')).data!;
      final total =
          int.parse(RegExp(r'sur (\d+)').firstMatch(label)!.group(1)!);
      for (var i = 1; i < total; i++) {
        await tap(t, 'Passer à la suivante');
      }
      await tap(t, 'Relire ma copie');
      final inside = find
          .descendant(
              of: find.bySubtype<ButtonStyleButton>(),
              matching: find.byType(InkWell))
          .evaluate()
          .toSet();
      for (final e in [
        ...find.bySubtype<ButtonStyleButton>().evaluate(),
        ...find.byType(InkWell).evaluate().where((e) => !inside.contains(e))
      ]) {
        final box = e.renderObject! as RenderBox;
        expect(box.size.shortestSide, greaterThanOrEqualTo(48));
      }
      await tap(t, 'Remettre ma copie');
      await tap(t, 'Remettre ma copie');
      expect(find.text('Copie remise'), findsOneWidget);
      expect(t.takeException(), isNull);
      await close(t);
    });
  }
}
