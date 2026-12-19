import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'api_config.dart' show offline;
import 'learning_live_media_local.dart' show localMedia;
import 'package:flutter/services.dart';

import 'paper_link_stub.dart';

Widget mediaPlayer(Uri source, bool video) => offline
    ? localMedia(source, video)
    : Column(children: [
        if (video && canOpenPaper && isMissionFilm(source))
          Builder(
              builder: (context) => TextButton.icon(
                    label: const Text('Ouvrir le film'),
                    icon: const Icon(Icons.open_in_new),
                    onPressed: () async {
                      final opened = await openPaper(source);
                      if (context.mounted && !opened) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text(
                                    'Film indisponible sur cet appareil.')));
                      }
                    },
                  ))
        else
          const Text('Lecture multimédia indisponible sur cet appareil.'),
      ]);

/// E025 only supplies a published, unrestricted lesson's summary here.
/// Do not pass account information, notes or user-authored messages.
Widget spokenSummary(String text) => _Summary(text, key: ValueKey(text));

class _Summary extends StatefulWidget {
  final String text;
  const _Summary(this.text, {super.key});

  @override
  State<_Summary> createState() => _SummaryState();
}

class _SummaryState extends State<_Summary> with WidgetsBindingObserver {
  static const _channel = MethodChannel('ci.missionbepcbac/summary');
  static _SummaryState? _active;
  int _generation = 0;

  bool get _reading => identical(_active, this);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _stop();
  }

  Future<bool> _invoke(String method, [String? text]) async {
    try {
      return await _channel.invokeMethod<bool>(method, text) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> _play() async {
    _active?._stop();
    final generation = ++_generation;
    setState(() => _active = this);
    // The platform completes this call when speech ends, fails or is stopped.
    final ok = await _invoke('speak', widget.text.trim());
    if (!mounted || !_reading || generation != _generation) return;
    setState(() => _active = null);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Lecture indisponible. Vérifie qu’une voix française est installée sur cet appareil.')));
    }
  }

  void _stop({bool disposing = false}) {
    if (!_reading) return;
    _generation++;
    _active = null;
    if (!disposing) setState(() {});
    unawaited(_invoke('stop'));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop(disposing: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        SelectableText(widget.text),
        if ((defaultTargetPlatform == TargetPlatform.android ||
                defaultTargetPlatform == TargetPlatform.iOS) &&
            widget.text.trim().isNotEmpty)
          TextButton.icon(
              onPressed: _reading ? () => _stop() : _play,
              icon: Icon(_reading ? Icons.stop : Icons.volume_up),
              label: Text(_reading ? 'Arrêter' : 'Écouter localement')),
      ]);
}
