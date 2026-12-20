import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/api_config.dart';
import 'package:mission_reader/bank.dart';
import 'package:mission_reader/bank_sync.dart';
import 'package:mission_reader/offline_catalog.dart';
import 'package:mission_reader/study.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Banque Android · ajout, retrait, fusion et rejet atomique', () async {
    SharedPreferences.setMockInitialValues({});
    await study.select('BEPC', '');
    final initial = await bankSources();
    final original = initial.first;
    final local = await bankText(original);
    final oldLessons = await offlineRows();
    final extension = {
      ...original,
      'id': 'f11111111111111111111111',
      'origin': original['id'],
      'count': 1,
      'questions': 1,
      'sections': [
        ['', 'Activité supplémentaire']
      ],
      'quiz': [
        [
          0,
          'Quel mot ?',
          ['Un', 'Deux', 'Trois'],
          0,
          'Bravo'
        ]
      ]
    };
    final data = {
      'version': 1,
      'removed': [initial.last['id']],
      'sources': [extension],
      'lessons':
          jsonDecode(File('assets/offline.json').readAsStringSync())['lessons'],
      'workshops': jsonDecode(File('assets/workshops.json').readAsStringSync()),
    };
    data['lessons'][0]['content']['title'] = 'Titre actualisé';
    var raw = jsonEncode(data);
    parseBankPack(raw);
    const channel = MethodChannel('mission/bank');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var refreshed = 0;
    messenger.setMockMethodCallHandler(channel, (m) async {
      if (m.method == 'read') return raw;
      if (m.method == 'refresh') refreshed++;
      return null;
    });
    await startBankSync();
    expect(refreshed, 1);
    expect(bankRevision.value, 1);
    final rows = await bankSources();
    expect(rows.length, initial.length - 1);
    expect(rows.where((r) => r['id'] == initial.last['id']), isEmpty);
    expect(bankVisible(original), isFalse);
    final merged = rows.singleWhere((r) => r['id'] == extension['id']);
    final result = await bankText(merged);
    expect(result['sections'].first, local['sections'].first);
    expect(result['sections'].last.last, 'Activité supplémentaire');
    expect(result['quiz'].last.first, original['count']);
    expect((await offlineRows()).first['content']['title'], 'Titre actualisé');
    expect(await offlineRows(), hasLength(oldLessons.length));
    await study.select('BAC', 'F1');
    await expectLater(bankText(merged), throwsFormatException);
    extension['series'] = ['F1'];
    raw = jsonEncode(data);
    await messenger.handlePlatformMessage(channel.name,
        channel.codec.encodeMethodCall(const MethodCall('changed')), null);
    expect(bankRevision.value, 1);
    final manifest = File('../offline/bank-feed.json');
    if (manifest.existsSync()) {
      final sha = jsonDecode(manifest.readAsStringSync())['sha256'];
      raw = File('../offline/$sha.json').readAsStringSync();
      final pack = parseBankPack(raw);
      await messenger.handlePlatformMessage(channel.name,
          channel.codec.encodeMethodCall(const MethodCall('changed')), null);
      expect(bankRevision.value, 2);
      final bank = await bankSources();
      expect(bank.map((r) => r['id']),
          containsAll(pack.sources.map((r) => r['id'])));
      for (final r in bank) {
        await study.select(
            r['level'], r['level'] == 'BAC' ? r['series'].first : '');
        final contents = await bankText(r);
        expect(contents['sections'], hasLength(r['count']));
        expect(contents['quiz'], hasLength(r['questions']));
      }
    }
  }, skip: !offline || !File('assets/bank/index.json').existsSync());
}
