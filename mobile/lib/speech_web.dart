import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'speech.dart';

SpeechCapture createSpeechCapture() => _BrowserCapture();

extension type _Recognition(JSObject _) implements JSObject {
  external set lang(String value);
  external set continuous(bool value);
  external set interimResults(bool value);
  external set onresult(JSFunction? listener);
  external set onstart(JSFunction? listener);
  external set onend(JSFunction? listener);
  external set onerror(JSFunction? listener);
  external void start();
  external void abort();
}

extension type _Event(JSObject _) implements JSObject {
  external _Results get results;
  external String get error;
}
extension type _Results(JSObject _) implements JSObject {
  external int get length;
  external _Result item(int index);
}
extension type _Result(JSObject _) implements JSObject {
  external _Alternative item(int index);
}
extension type _Alternative(JSObject _) implements JSObject {
  external String get transcript;
}

class _BrowserCapture implements SpeechCapture {
  _Recognition? current;
  JSFunction? get constructor => (globalContext['SpeechRecognition'] ??
      globalContext['webkitSpeechRecognition']) as JSFunction?;

  @override
  String? get unavailable {
    if ((globalContext['isSecureContext'] as JSBoolean?)?.toDart != true) {
      return 'La dictée nécessite HTTPS ou localhost. La saisie au clavier reste disponible.';
    }
    if (constructor == null) {
      return 'Ce navigateur ne propose pas la reconnaissance vocale. Utilise le clavier.';
    }
    return null;
  }

  @override
  void start(
      {required void Function() ready,
      required void Function(String) transcript,
      required void Function(String?) finished}) {
    abort();
    final reason = unavailable;
    if (reason != null) {
      finished(reason);
      return;
    }
    try {
      final engine = constructor!.callAsConstructor<_Recognition>();
      current = engine;
      void end(String? message) {
        if (current != engine) return;
        abort();
        finished(message);
      }

      engine.lang = 'fr-FR';
      engine.continuous = true;
      engine.interimResults = true;
      engine.onstart = (() {
        if (current == engine) ready();
      }).toJS;
      engine.onresult = ((_Event event) {
        if (current != engine) return;
        try {
          final list = event.results;
          transcript([
            for (int i = 0; i < list.length; i++)
              list.item(i).item(0).transcript.trim()
          ].where((text) => text.isNotEmpty).join(' '));
        } catch (_) {
          end('Transcription illisible. Vérifie le texte ou réessaie.');
        }
      }).toJS;
      engine.onerror = ((_Event event) {
        end(switch (event.error) {
          'not-allowed' ||
          'service-not-allowed' =>
            'Accès au micro ou à la dictée refusé. Vérifie les autorisations du navigateur.',
          'no-speech' =>
            'Aucune parole détectée. Rapproche-toi du micro et réessaie.',
          'network' =>
            'Service vocal inaccessible. Vérifie la connexion ou utilise le clavier.',
          'audio-capture' =>
            'Micro indisponible. Vérifie le périphérique audio.',
          'language-not-supported' =>
            'Le français est indisponible pour ce service vocal.',
          _ =>
            'Dictée interrompue par le navigateur. Le texte reçu est conservé.',
        });
      }).toJS;
      engine.onend = (() {
        end(null);
      }).toJS;
      engine.start();
    } catch (_) {
      abort();
      finished(
          'Démarrage impossible. Vérifie les réglages du micro ou utilise le clavier.');
    }
  }

  @override
  void abort() {
    final engine = current;
    current = null;
    if (engine == null) return;
    engine.onresult = null;
    engine.onstart = null;
    engine.onend = null;
    engine.onerror = null;
    // Native abort discards pending recognition instead of modifying frozen text.
    try {
      engine.abort();
    } catch (_) {/* Already stopped by the browser. */}
  }
}
