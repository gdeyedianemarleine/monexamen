import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/community.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  SharedPreferences.setMockInitialValues({});
  testWidgets(
      'E113 · garder la révision après sauvegarde, sans persister la clé',
      (tester) async {
    tester.view.physicalSize = const Size(640, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: communityScreen(113, (_) {})));
    await tester.pumpAndSettle();
    final auth = <bool>[];
    final writes = <Map<String, dynamic>>[];
    final secret = 'mock-key-${DateTime.now().microsecondsSinceEpoch}';
    await tester.enterText(find.byKey(const ValueKey('community-key')), secret);
    Future<void> press(String label) async {
      final button = tester.widget<ButtonStyleButton>(find
          .ancestor(
              of: find.text(label),
              matching: find.byWidgetPredicate((w) => w is ButtonStyleButton))
          .first);
      http.runWithClient(
          () => button.onPressed!(),
          () => MockClient((request) async {
                auth.add(request.headers.entries.any((e) =>
                    e.key.toLowerCase() == 'authorization' &&
                    e.value == 'Bearer $secret'));
                if (request.method == 'GET')
                  return http.Response(
                      jsonEncode({'role': 'author', 'lessons': []}), 200);
                final Map<String, dynamic> data =
                    jsonDecode(utf8.decode(request.bodyBytes));
                writes.add(data);
                return http.Response.bytes(
                    utf8.encode(jsonEncode({
                      'id': 'x',
                      'revision': writes.length,
                      'state': writes.length == 1 ? 'draft' : 'pending',
                      'content': data['content'],
                      'version': 1
                    })),
                    200);
              }));
      await tester.pumpAndSettle();
    }

    await press('Se connecter');
    await press('Enregistrer sur le serveur');
    await press('Soumettre pour relecture');
    expect(auth, [true, true, true]);
    expect(writes.length, 2);
    expect(writes.last['revision'], 1);
    expect(writes.last['id'], 'x');
    expect(writes.last['action'], 'submit');
    expect(writes.last['content']['blocks'].last['type'], 'choice');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('mission.community.v1'), isNot(contains(secret)));
  });
}
