import 'dart:js_interop';
import 'paper_uri.dart';

export 'paper_uri.dart' show isPaperUri;

const canOpenPaper = true;

@JS('window.open')
external JSObject? _open(String url, String target, String features);

Future<bool> openPaper(Uri link) async {
  if (!isPaperUri(link)) return false;
  try {
    // With noopener a successful open may also return null.
    _open(link.toString(), '_blank', 'noopener,noreferrer');
    return true;
  } catch (_) {
    return false;
  }
}

// Separate from the document channel. The caller validates the checkout
// against the user's pending order before opening it.
void openWebCheckout(Uri link) {
  if (link.scheme != 'https' ||
      link.authority != 'pay.geniuspay.ci' ||
      link.hasFragment) {
    throw const FormatException();
  }
  _open(link.toString(), '_blank', 'noopener,noreferrer');
}
