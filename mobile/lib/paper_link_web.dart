import 'dart:js_interop';

const canOpenPaper = true;

@JS('window.open')
external JSObject? _open(String url, String target, String features);

void openPaper(Uri link) {
  if (link.scheme != 'https') throw const FormatException();
  _open(link.toString(), '_blank', 'noopener,noreferrer');
}
