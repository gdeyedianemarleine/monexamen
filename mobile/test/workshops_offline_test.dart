import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/workshops.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Les mises à jour restent locales après une panne ou un lot invalide',
      () async {
    SharedPreferences.setMockInitialValues({});
    final raw = await rootBundle.loadString('assets/workshops.json');
    final data = jsonDecode(raw);
    final first = data['lessons'][0];
    first['content']['title'] = 'Atelier actualisé';
    MockClient response(String body) => MockClient((req) async {
          expect(req.url.host, 'raw.githubusercontent.com');
          expect(req.headers.containsKey('authorization'), false);
          return http.Response.bytes(utf8.encode(body), 200);
        });
    await updateWorkshops(response(jsonEncode(data)));
    first['series'] = ['D'];
    await expectLater(
        updateWorkshops(response(jsonEncode(data))), throwsFormatException);
    await expectLater(updateWorkshops(response('')), throwsFormatException);
    expect(
        (await workshopRows()).first['content']['title'], 'Atelier actualisé');
    final rows = parseWorkshops(raw);
    for (final row in rows) {
      expect(inClass(row, '', ''), false);
      expect(inClass(row, 'BAC', ''), false);
      expect(inClass(row, 'BEPC', ''), row['content']['level'] == 'BEPC');
      expect(inClass(row, 'BAC', 'D'),
          row['content']['level'] == 'BAC' && row['series'].contains('D'));
    }
  });
}
