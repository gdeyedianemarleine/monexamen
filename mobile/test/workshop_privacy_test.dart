import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/tools.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final remember in [false, true]) {
    testWidgets('E088 · mémorisation invité $remember', (t) async {
      const key = 'mission.tools.v2.guest.note';
      final initial = jsonEncode(
          {'folder': 'Sciences', 'text': 'Précédent', 'strokes': []});
      SharedPreferences.setMockInitialValues({
        key: initial,
        'student.v2.guest': jsonEncode({
          'flags': [if (remember) 'rememberGuest']
        })
      });
      clearWorkspace(null);
      await t.pumpWidget(MaterialApp(home: toolsScreen(88, (_) {})));
      await t.pumpAndSettle();
      final field = find.byKey(const ValueKey('note'));
      expect(t.widget<TextField>(field).controller!.text,
          remember ? 'Précédent' : '');
      await t.enterText(field, 'Nouvelle note');
      await t.pumpAndSettle();
      final data = (await SharedPreferences.getInstance()).getString(key)!;
      expect(
          jsonDecode(data)['text'], remember ? 'Nouvelle note' : 'Précédent');
    });
  }
}
