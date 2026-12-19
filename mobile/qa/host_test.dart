import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'journey.dart';

void main() {
  testWidgets(name, (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await labJourney(tester);
  });
}
