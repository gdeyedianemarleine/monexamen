import 'dart:js_interop';
import 'package:flutter/material.dart';
import 'api_config.dart' show offline;
import 'learning_live_media_local.dart' show localMedia;

extension type _Media(JSObject _) implements JSObject {
  external set src(String value);
  external set controls(bool value);
  external set preload(String value);
  external void setAttribute(String name, String value);
}

Widget mediaPlayer(Uri source, bool video) => offline
    ? localMedia(source, video)
    : SizedBox(
        height: video ? 250 : 70,
        child: HtmlElementView.fromTagName(
            key: ValueKey(source),
            tagName: video ? 'video' : 'audio',
            onElementCreated: (element) {
              _Media(element as JSObject)
                ..setAttribute(
                    'style', 'width:100%;height:100%;object-fit:contain')
                ..controls = true
                ..preload = 'none'
                ..src = source.toString();
            }));

@JS('window.speechSynthesis')
external _Synth? get _synth;
extension type _Synth(JSObject _) implements JSObject {
  external JSArray<_Voice> getVoices();
  external void speak(_Utterance text);
  external void cancel();
}
extension type _Voice(JSObject _) implements JSObject {
  external bool get localService;
  external String get lang;
}
@JS('SpeechSynthesisUtterance')
extension type _Utterance._(JSObject _) implements JSObject {
  external _Utterance(String text);
  external set voice(_Voice value);
  external set lang(String value);
}
Widget spokenSummary(String text) => _Summary(text, key: ValueKey(text));

class _Summary extends StatefulWidget {
  final String text;
  const _Summary(this.text, {super.key});
  @override
  State<_Summary> createState() => _SummaryState();
}

class _SummaryState extends State<_Summary> {
  bool started = false;
  @override
  void initState() {
    super.initState();
    _synth?.getVoices();
  }

  void play() {
    final engine = _synth;
    final voice = engine
        ?.getVoices()
        .toDart
        .where((v) => v.localService && v.lang.toLowerCase().startsWith('fr'))
        .firstOrNull;
    if (engine == null || voice == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Aucune voix française locale détectée dans le navigateur.')));
      return;
    }
    if (started) engine.cancel();
    started = true;
    engine.speak(_Utterance(widget.text)
      ..voice = voice
      ..lang = voice.lang);
  }

  void stop() {
    if (started) _synth?.cancel();
    started = false;
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        SelectableText(widget.text),
        Wrap(children: [
          TextButton.icon(
              onPressed: play,
              icon: const Icon(Icons.volume_up),
              label: const Text('Écouter localement')),
          TextButton(onPressed: stop, child: const Text('Arrêter'))
        ]),
      ]);
}
