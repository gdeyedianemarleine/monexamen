import 'speech.dart';

SpeechCapture createSpeechCapture() => _Unavailable();

class _Unavailable implements SpeechCapture {
  @override
  String get unavailable =>
      'La dictée nécessite un navigateur compatible. Tu peux saisir le texte au clavier.';
  @override
  void start(
          {required void Function() ready,
          required void Function(String) transcript,
          required void Function(String?) finished}) =>
      finished(unavailable);
  @override
  void abort() {}
}
