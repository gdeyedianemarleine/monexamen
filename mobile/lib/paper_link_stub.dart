import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'paper_uri.dart';

export 'paper_uri.dart' show isPaperUri;

const _channel = MethodChannel('ci.missionbepcbac/documents');

bool get canOpenPaper =>
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS;

Future<bool> openPaper(Uri link) async {
  if (!canOpenPaper || !isPaperUri(link)) return false;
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
