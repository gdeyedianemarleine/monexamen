import "api_config.dart" show offline;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

export 'paper_uri.dart' show isPaperUri;

const _channel = MethodChannel('ci.missionbepcbac/documents');

bool get canOpenPaper =>
    !offline &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

bool isMissionFilm(Uri link) => const {
      'https://monexamen.vercel.app/media/tir.mp4',
      'https://monexamen.vercel.app/media/tangente.mp4',
      'https://monexamen.vercel.app/media/proportion.mp4',
    }.contains(link.toString());

Future<bool> openPaper(Uri link) async {
  if (!canOpenPaper || !isMissionFilm(link)) return false;
  try {
    return await _channel.invokeMethod<bool>('open', link.toString()) ?? false;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}

Never openWebCheckout(Uri link) =>
    throw UnsupportedError('Paiement indisponible sur cet appareil.');
