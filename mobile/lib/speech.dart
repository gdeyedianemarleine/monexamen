/// The engine reports the complete current hypothesis, including interim words.
/// abort() must detach all event handlers and release the microphone.
abstract interface class SpeechCapture {
  String? get unavailable;
  void start({
    required void Function() ready,
    required void Function(String) transcript,
    required void Function(String?) finished,
  });
  void abort();
}
