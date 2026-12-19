import 'package:mission_reader/student.dart' show preloadStudentLessons;
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mission_reader/catalog.dart';
import 'package:mission_reader/directory.dart' show screenFor;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const output = String.fromEnvironment('MISSION_GALLERY');
  setUpAll(() async {
    await preloadStudentLessons();
    final roboto = FontLoader('Roboto')
      ..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    final symbols = FontLoader('DejaVu')
      ..addFont(rootBundle.load('assets/fonts/DejaVuSans.ttf'));
    await Future.wait([roboto.load(), icons.load(), symbols.load()]);
    if (output.isNotEmpty) Directory(output).createSync(recursive: true);
  });
  test('Quinze parcours, 150 écrans', () {
    expect(groups, hasLength(15));
    expect(titles.toSet(), hasLength(150));
  });
  for (int id = 1; id <= 150; id++) {
    testWidgets('E$id • ${titles[id - 1]}', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final boundary = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
          key: boundary,
          child: MaterialApp(
              theme: ThemeData(
                  fontFamily: 'Roboto',
                  fontFamilyFallback: const ['DejaVu'],
                  colorSchemeSeed: const Color(0xFF4338CA)),
              debugShowCheckedModeBanner: false,
              home: screenFor(id, (_) {}))));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(Scaffold), findsWidgets);
      expect(tester.takeException(), isNull);
      if (output.isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 500));
        final renderer = boundary.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await renderer.toImage(pixelRatio: 1.5);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          File('$output/E${id.toString().padLeft(3, "0")}.png')
              .writeAsBytesSync(png!.buffer.asUint8List());
        });
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
