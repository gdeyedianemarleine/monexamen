import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/media_import.dart';
import 'package:mission_reader/media_import_model.dart';

void main() {
  test('Import UTF-8 strict et limites de taille', () {
    expect(textFromBytes(utf8.encode('physique\n\nélectricité')),
        'physique\n\nélectricité');
    for (final bytes in [
      Uint8List(65537),
      Uint8List.fromList([255]),
      utf8.encode('  '),
      utf8.encode('A\u0000B')
    ]) {
      expect(() => textFromBytes(bytes), throwsFormatException);
    }
  });
  testWidgets('Hors Web • saisie manuelle sans lecture silencieuse', (t) async {
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Column(children: [
      MediaImport(photo: PhotoDraft(), accept: (_) => fail('photo')),
      MediaImport(accept: (_) => fail('texte'))
    ]))));
    expect(find.textContaining('disponible sur le Web'), findsNWidgets(2));
    expect(find.textContaining('Choisir une photo'), findsNothing);
  }, skip: const bool.fromEnvironment('dart.library.js_interop'));
}
