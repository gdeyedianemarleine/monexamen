import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/books_data.dart';
import 'package:mission_reader/offline_catalog.dart';
import 'package:mission_reader/workshops.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ce que l’application lit au démarrage : rien de trop, rien deux fois.
void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  final reads = <String>[];
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    reads.clear();
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final path = Uri.decodeFull(
          const StringCodec().decodeMessage(message)!.replaceAll('+', '%2B'));
      reads.add(path);
      final file = File('${Platform.environment['UNIT_TEST_ASSETS']}/$path');
      return ByteData.sublistView(file.readAsBytesSync());
    });
  });

  test('seuls les livres du niveau demandé sont lus, une seule fois', () async {
    final both = await Future.wait([loadLibrary('BAC'), loadLibrary('BAC')]);
    final books = [...reads.where((p) => p.startsWith('assets/livres/'))];
    expect(books, isNotEmpty);
    expect(books, everyElement(startsWith('assets/livres/bac-')));
    expect(books.toSet(), hasLength(books.length));
    expect(both.first, same(both.last));
    expect(both.first, hasLength(books.length));
    expect(both.first.map((b) => b.level).toSet(), {'BAC'});

    final all = await loadLibrary();
    expect(reads.where((p) => p.startsWith('assets/livres/bac-')),
        hasLength(books.length));
    final files = Directory('assets/livres')
        .listSync()
        .where((f) => f.path.endsWith('.json'));
    expect(all, hasLength(files.length));
    expect(all.where((b) => b.level == 'BEPC'), await loadLibrary('BEPC'));
    expect(await loadLibrary(''), isEmpty);
  });

  test('le catalogue et les ateliers partagent une seule lecture', () async {
    final results = await Future.wait(
        [offlineRows(), workshopRows(), workshopRows(), offlineRows()]);
    expect(reads.where((p) => p == 'assets/offline.json'), hasLength(1));
    expect(reads.where((p) => p == 'assets/workshops.json'), hasLength(1));
    expect(results[1], same(results[2]));
    expect(results[0], containsAll(results[1]));
  });
}
