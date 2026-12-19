import 'dart:async';
import 'package:flutter/material.dart';
import 'speech.dart';
import 'speech_stub.dart' if (dart.library.js_interop) 'speech_web.dart';

class SpeechField extends StatefulWidget {
  const SpeechField({super.key, required this.confirm, this.capture});
  final ValueChanged<String> confirm;
  final SpeechCapture? capture;
  @override
  State<SpeechField> createState() => _SpeechFieldState();
}

class _SpeechFieldState extends State<SpeechField> with WidgetsBindingObserver {
  late final capture = widget.capture ?? createSpeechCapture();
  final text = TextEditingController();
  Timer? limit;
  bool allowed = false;
  bool active = false;
  int generation = 0;
  String status = '';
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void halt(String message) {
    generation++;
    limit?.cancel();
    active = false;
    allowed = false;
    capture.abort();
    status = message;
  }

  void stop([String? message]) {
    if (active && mounted) {
      setState(() => halt(message ??
          'Dictée arrêtée. Relis et corrige le texte avant de confirmer.'));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ModalRoute.of(context)?.isCurrent == false && active)
      halt('Écoute interrompue à la sortie de cet écran.');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    halt('');
    text.dispose();
    super.dispose();
  }

  void start() {
    if (!allowed || active || capture.unavailable != null) return;
    final epoch = ++generation;
    final before = text.text.trim();
    bool live() => mounted && active && generation == epoch;
    setState(() {
      active = true;
      status = 'Autorise le micro dans ton navigateur pour commencer.';
    });
    limit = Timer(const Duration(seconds: 60),
        () => stop('Limite d’une minute atteinte. Relis la transcription.'));
    try {
      capture.start(
        ready: () {
          if (live())
            setState(() => status = 'Écoute en cours • parle en français.');
        },
        transcript: (words) {
          if (!live()) return;
          final next = '$before $words'.trim();
          text.value = TextEditingValue(
              text: next,
              selection: TextSelection.collapsed(offset: next.length));
        },
        finished: (message) {
          if (live()) stop(message);
        },
      );
    } catch (_) {
      stop('Impossible d’activer la dictée. Utilise le clavier.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = capture.unavailable;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (error != null)
        Text(error)
      else ...[
        const Text(
            'Ton navigateur peut transmettre ta voix à son fournisseur pour la transcrire. Ne dicte aucune donnée personnelle. Tu peux aussi écrire sans activer le micro.'),
        if (!active)
          CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: allowed,
              title: const Text(
                  'J’accepte le traitement de ma voix pour cette dictée.'),
              onChanged: (checked) =>
                  setState(() => allowed = checked ?? false)),
      ],
      const SizedBox(height: 8),
      FilledButton.icon(
        icon: Icon(active ? Icons.stop : Icons.mic_outlined),
        onPressed: active
            ? () => stop()
            : allowed && error == null
                ? start
                : null,
        label:
            Text(active ? 'Arrêter la dictée' : 'Dicter en français • 1 min'),
      ),
      if (status.isNotEmpty)
        Semantics(
            liveRegion: true,
            child: Padding(
                padding: const EdgeInsets.only(top: 12), child: Text(status))),
      const SizedBox(height: 16),
      TextField(
          controller: text,
          readOnly: active,
          minLines: 3,
          maxLines: 7,
          decoration: const InputDecoration(
              labelText: 'Transcription à vérifier',
              border: OutlineInputBorder())),
      const SizedBox(height: 12),
      ValueListenableBuilder<TextEditingValue>(
          valueListenable: text,
          builder: (_, value, child) {
            return FilledButton(
                onPressed: active || value.text.trim().isEmpty
                    ? null
                    : () => widget.confirm(text.text.trim()),
                child: const Text('Confirmer la transcription'));
          })
    ]);
  }
}
