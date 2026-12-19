import 'dart:convert';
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
          'kind': 'Extrait pédagogique',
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
    SharedPreferences.setMockInitialValues({});
    await restartStudentSession();
  });
  Future<void> open(WidgetTester t) async {
    int current = 41;
    t.view.physicalSize = const Size(420, 1800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        home: StatefulBuilder(
            builder: (ctx, update) =>
                studentScreen(current, (id) => update(() => current = id)))));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String title) async {
    final button = find.text(title).first;
    await t.ensureVisible(button);
    await t.tap(button);
    await t.pumpAndSettle();
  }

  testWidgets('Séries distinctes, absence explicite et lien paginé', (t) async {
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
      'F4',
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
    await tap(t, 'Copier le lien PDF');
    expect(copied, 'https://example.org/source.pdf#page=12');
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
    expect(find.textContaining('Pagination indicative'), findsOneWidget);
    expect(find.textContaining('hors annales'), findsOneWidget);
    expect(find.text('Copier le lien Word'), findsOneWidget);
    expect(find.byType(SelectableText), findsOneWidget);
    expect(t.widget<SelectableText>(find.byType(SelectableText)).data,
        'https://example.org/b.docx');
  });
}
