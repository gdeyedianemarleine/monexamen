import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/answers.dart';

void main() {
  test('Les écritures équivalentes d’un nombre sont acceptées', () {
    for (final own in ['8400', '8 400', '8\u202f400', ' 8400,0 ', '8400.']) {
      expect(acceptsAnswer(own, '8400'), isTrue, reason: own);
    }
    expect(acceptsAnswer('-5', '−5'), isTrue);
    expect(acceptsAnswer('2,5', '2.5'), isTrue);
    for (final own in ['84', '84 00', '8401', '-8400', '', '  ']) {
      expect(acceptsAnswer(own, '8400'), isFalse, reason: own);
    }
    expect(acceptsAnswer(null, '1'), isFalse);
  });
  test('La typographie ne compte pas, l’accent compte en langue', () {
    expect(acceptsAnswer("l'aorte", 'L’aorte'), isTrue);
    expect(checkAnswer('equite', 'équité'), AnswerCheck.accent);
    expect(acceptsAnswer('equite', 'équité', subject: 'EDHC'), isTrue);
    expect(acceptsAnswer('these', 'thèse', subject: 'Français'), isFalse);
    expect(acceptsAnswer('these', 'thèse'), isFalse);
    expect(acceptsAnswer('ou', 'où', subject: 'Philosophie'), isTrue);
    expect(acceptsAnswer('aorte', 'veine', subject: 'EDHC'), isFalse);
  });
}
