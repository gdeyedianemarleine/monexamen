import 'dart:js_interop';

export 'paper_uri.dart' show isPaperUri;

@JS('window.open')
external JSObject? _open(String url, String target, String features);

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
