// Browser-only fixture. Invoke through test/speech_browser.py.
import '../lib/speech_web.dart';

void main() {
  final capture = createSpeechCapture();
  if (capture.unavailable != null) {
    print('Unavailable');
    return;
  }
  capture.start(
      ready: () => print('Ready'),
      transcript: (line) => print('Transcript $line'),
      finished: (message) => print(message ?? 'Ended'));
}
