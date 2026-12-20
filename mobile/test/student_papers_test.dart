import 'dart:convert';
import 'package:mission_reader/paper_feed.dart';
import 'package:mission_reader/study.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mission_reader/student.dart';

class _Fixture extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    expect(key, 'assets/epreuves.json');
    final rows = [
      for (final series in [
        '3e',
        'F',
        'F1',
        'F2',
        'F4',
        'GC2',
        'A1',
        'A2',
        'Non précisée',
        'X'
      ])
        {
          'exam': series == '3e' ? 'BEPC' : 'BAC',
          'series': series,
          'subject': 'Électricité',
          'title': 'Document $series',
          if (series == 'F2')
            'proposal': {
              'id': 'bac-48',
              'text':
                  '## Démarche\nMesurer le courant.\n## Résultat\nUn milliampère.',
              'limit': 'Une annexe manque.'
            },
          'kind': ['F1', 'F2', 'GC2'].contains(series) ? 'annale' : 'exemple',
          if (series == 'F1')
            'warning': 'Contrôle la formule avant utilisation.',
          if (series == 'F4') 'warning': 'Attention au graphique.',
          if (series == 'F1' ||
              series == 'F2' ||
              series == 'GC2' ||
              series == 'A2')
            'corrections': [
              if (series == 'F1' || series == 'A2')
                {
                  'kind': 'corrigé',
                  'url': 'https://example.org/solution.pdf',
                  'page': 13,
                  'end': 18,
                  'note': 'Solutions détaillées.',
                  'evidence': 'Session identique sur les deux feuilles.'
                },
              if (series == 'F2')
                {
                  'kind': 'corrigé partiel',
                  'url': 'https://example.org/partiel.pdf',
                  'page': 5,
                  'end': 7,
                  'note': 'Partie 1.'
                },
              {
                'kind': 'barème',
                'url': 'https://example.org/points.docx',
                'page': 10,
                'end': 10,
                'note': 'Répartition sur 20.'
              },
            ],
          'year': '2023',
          'page': 12,
          'url': series == 'X'
              ? 'javascript:test'
              : 'https://example.org/source.pdf#page=3'
        },
      {
        'exam': 'BAC',
        'series': 'F1',
        'subject': 'Histoire',
        'title': 'Histoire 2024',
        'kind': 'format',
        'year': '2024',
        'page': 7,
        'url': 'https://example.org/b.docx'
      },
    ];
    return ByteData.sublistView(utf8.encode(jsonEncode(rows)));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await preloadStudentPapers(bundle: _Fixture());
  });
  setUp(() async {
    study.clear();
    SharedPreferences.setMockInitialValues({});
    await restartStudentSession();
  });
  Future<void> open(WidgetTester t,
      {Future<List<dynamic>> Function() feed = loadPaperFeed}) async {
    int current = 41;
    t.view.physicalSize = const Size(420, 1800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        home: StatefulBuilder(
            builder: (ctx, update) => studentScreen(
                current, (id) => update(() => current = id),
                paperFeed: feed))));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String title) async {
    final button = find.text(title).first;
    await t.ensureVisible(button);
    await t.tap(button);
    await t.pumpAndSettle();
  }

  testWidgets(
      'Un changement de parcours invalide le sujet et les filtres mémorisés',
      (t) async {
    study.exam = 'BEPC';
    await open(t);
    expect(find.text('Document 3e'), findsOneWidget);
    expect(find.text('Document F2'), findsNothing);
    expect(find.text('BAC'), findsNothing);
    await tap(t, 'Document 3e');
    expect(find.text('Ateliers · Électricité'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
    study.exam = 'BAC';
    study.series = 'F2';
    await open(t);
    expect(find.text('Document 3e'), findsNothing);
    expect(find.text('Document F2'), findsOneWidget);
    expect(find.text('Document F1'), findsNothing);
    expect(find.text('BEPC'), findsNothing);
    expect(find.text('Séries'), findsNothing);
    await tap(t, 'Document F2');
    await t.pumpWidget(const SizedBox.shrink());
    study.series = 'F1';
    await open(t);
    expect(find.text('Document F1'), findsOneWidget);
    expect(find.text('Document F2'), findsNothing);
  });
  testWidgets('Corrigé MISSION hors ligne et références distinctes', (t) async {
    await open(t);
    await tap(t, 'BAC');
    await tap(t, 'Solutions MISSION');
    expect(find.text('Document F1'), findsNothing);
    await tap(t, 'Document F2');
    await tap(t, 'Lire la solution MISSION');
    expect(find.text('Une annexe manque.'), findsOneWidget);
    expect(find.text('Démarche'), findsOneWidget);
    await tap(t, 'Résultat');
    expect(find.text('Un milliampère.'), findsNothing);
    await tap(t, 'Comparer avec la solution');
    expect(find.text('Un milliampère.'), findsOneWidget);
    expect(find.text('Corrigé complet'), findsNothing);
  });

  testWidgets('Séries distinctes et ateliers sans lecteur', (t) async {
    String? copied;
    t.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (message) async {
      if (message.method == 'Clipboard.setData')
        copied = message.arguments['text'];
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await open(t);
    expect(find.text('Document 3e'), findsOneWidget);
    await tap(t, 'BAC');
    for (final series in [
      'A',
      'A1',
      'A2',
      'B',
      'C',
      'D',
      'E',
      'F',
      'F1',
      'F2',
      'F3',
      'F4',
      'G1',
      'G2',
      'GC2',
      'Non précisée'
    ]) {
      expect(find.text(series), findsOneWidget);
    }
    await tap(t, 'E');
    expect(find.text('Aucun sujet référencé'), findsOneWidget);
    await tap(t, 'F');
    expect(find.text('Document F1'), findsNothing);
    await tap(t, 'Document F');
    expect(find.text('Ateliers · Électricité'), findsOneWidget);
    expect(find.textContaining('Document indisponible'), findsNothing);
    expect(find.textContaining('https:'), findsNothing);
    expect(copied, isNull);
    await tap(t, 'Exercices locaux');
    expect(find.text('Composer librement'), findsOneWidget);
    expect(find.text('Copier le lien PDF'), findsNothing);
  });
  testWidgets('Année, série, discipline et recherche', (t) async {
    await open(t);
    await tap(t, 'BAC');
    await tap(t, 'Années');
    await tap(t, '2024');
    await tap(t, 'Séries');
    await tap(t, 'F1');
    await tap(t, 'Matières');
    await tap(t, 'Histoire');
    expect(find.text('Histoire 2024'), findsOneWidget);
    expect(find.text('Document F1'), findsNothing);
    await t.enterText(find.byType(TextFormField), 'inconnu');
    await t.pumpAndSettle();
    expect(find.text('Aucun sujet référencé'), findsOneWidget);
    expect(find.text('Document X'), findsNothing);
    await t.enterText(find.byType(TextFormField), 'Histoire');
    await t.pumpAndSettle();
    await tap(t, 'Histoire 2024');
    expect(find.textContaining('Pagination indicative'), findsNothing);
    expect(find.textContaining('hors annales'), findsOneWidget);
    expect(find.text('Copier le lien Word'), findsNothing);
    expect(find.byType(SelectableText), findsNothing);
    expect(find.textContaining('Document indisponible'), findsNothing);
  });

  testWidgets('Sessions avec corrigé complet, avertissement et barème séparés',
      (t) async {
    await open(t);
    await tap(t, 'BAC');
    await tap(t, 'Sujets de session');
    expect(find.text('Document F1'), findsOneWidget);
    expect(find.text('Document F2'), findsOneWidget);
    expect(find.text('Document GC2'), findsOneWidget);
    expect(find.text('Document A2'), findsNothing);
    await tap(t, 'Avec corrigé complet');
    expect(find.text('Document F2'), findsNothing);
    expect(find.text('Document GC2'), findsNothing);
    await tap(t, 'F1');
    await tap(t, 'Document F1');
    expect(find.text('Contrôle la formule avant utilisation.'), findsOneWidget);
    await tap(t, 'Consulter les références de correction');
    expect(find.text('Solutions détaillées.'), findsOneWidget);
    expect(
        find.text('Session identique sur les deux feuilles.'), findsOneWidget);
    expect(find.text('Ateliers · Électricité'), findsOneWidget);
    expect(find.byType(SelectableText), findsNothing);
    expect(find.textContaining('Document indisponible'), findsNothing);
    await tap(t, '2 · Barème');
    expect(find.textContaining('Répartition sur 20.'), findsOneWidget);
    expect(find.byType(SelectableText), findsNothing);
    expect(find.textContaining('Pagination indicative'), findsNothing);
    await tap(t, 'Revoir le sujet');
    expect(find.text('Document F1'), findsOneWidget);
    expect(find.text('Composer librement'), findsNothing);
    await tap(t, 'Exercices locaux');
    await tap(t, 'Corrigé d’annale');
    expect(find.text('Corrigé proposé · v1'), findsOneWidget);
  });
  testWidgets('Avertissement sans corrigé et corrigé partiel', (t) async {
    await open(t);
    await tap(t, 'BAC');
    await tap(t, 'F4');
    await tap(t, 'Document F4');
    expect(find.text('Attention au graphique.'), findsOneWidget);
    await tap(t, 'Consulter les références de correction');
    expect(find.text('Aucun corrigé ni barème référencé'), findsOneWidget);
    expect(find.byType(SelectableText), findsNothing);
    await tap(t, 'Retour au catalogue');
    await tap(t, 'F2');
    await tap(t, 'Document F2');
    await tap(t, 'Consulter les références de correction');
    expect(find.textContaining('Partie 1.'), findsOneWidget);
    expect(find.text('Corrigé partiel'), findsOneWidget);
  });
  testWidgets('Actualisation sur demande et conservation après erreur',
      (t) async {
    int count = 0;
    await open(t, feed: () async {
      count++;
      if (count == 1) throw const FormatException();
      return [
        {
          'exam': 'BEPC',
          'series': '3e',
          'subject': 'SVT',
          'title': 'Nouveau document',
          'url': 'https://example.org/x.pdf',
          'page': 3,
          'kind': 'exemple',
          'year': 'Non précisée'
        }
      ];
    });
    expect(count, 0);
    await tap(t, 'Actualiser les références');
    expect(count, 1);
    expect(find.text('Document 3e'), findsOneWidget);
    await tap(t, 'Actualiser les références');
    expect(count, 2);
    expect(find.text('Nouveau document'), findsOneWidget);
    expect(find.text('Document 3e'), findsNothing);
    await preloadStudentPapers(bundle: _Fixture());
  });
}
