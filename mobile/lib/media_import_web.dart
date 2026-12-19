import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;
import 'dart:typed_data';
import 'media_import_model.dart';

@JS('document.createElement')
external _Element _create(String name);
extension type _Element(JSObject _) implements JSObject {
  external set type(String v);
  external set accept(String v);
  external set onchange(JSFunction v);
  external set oncancel(JSFunction v);
  external JSObject get files;
  external void click();
  external set width(int v);
  external set height(int v);
  external _Context getContext(String type);
  external String toDataURL(String format, double quality);
}
extension type _Context(JSObject _) implements JSObject {
  external set fillStyle(String value);
  external void fillRect(int x, int y, int width, int height);
  external void translate(double x, double y);
  external void rotate(double angle);
  external void drawImage(
      JSObject source, num dx, num dy, num width, num height);
}
extension type _File(JSObject _) implements JSObject {
  external int get size;
  external String get name;
  external JSPromise<JSArrayBuffer> arrayBuffer();
}
@JS('createImageBitmap')
external JSPromise<_Bitmap> _decode(_File file);
extension type _Bitmap(JSObject _) implements JSObject {
  external int get width;
  external int get height;
  external void close();
}
extension type _Detector(JSObject _) implements JSObject {
  external JSPromise<JSArray<JSObject>> detect(_Element image);
}
const canPick = true;
bool get canDetect =>
    globalContext['TextDetector'].typeofEquals('function') &&
    (globalContext['isSecureContext'] as JSBoolean?)?.toDart == true;

Future<_File?> _pick(String accept) {
  final input = _create('input')
    ..type = 'file'
    ..accept = accept;
  final result = Completer<_File?>();
  input.onchange = (() {
    if (!result.isCompleted) result.complete(input.files['0'] as _File?);
  }).toJS;
  input.oncancel = (() {
    if (!result.isCompleted) result.complete(null);
  }).toJS;
  input.click();
  return result.future
      .timeout(const Duration(minutes: 2), onTimeout: () => null);
}

Future<String?> pickText() async {
  final file = await _pick('.txt,text/plain');
  if (file == null) return null;
  if (!file.name.toLowerCase().endsWith('.txt'))
    throw const FormatException('Choisis un fichier .txt.');
  if (file.size > 65536)
    throw const FormatException('Le fichier dépasse 64 Kio.');
  return textFromBytes((await file.arrayBuffer().toDart).toDart.asUint8List());
}

Future<LocalPhoto?> pickPhoto() async {
  final file = await _pick('image/jpeg,image/png,image/webp');
  if (file == null) return null;
  if (file.size > 8 * 1024 * 1024)
    throw const FormatException('La photo dépasse 8 Mio.');
  final b = (await file.arrayBuffer().toDart).toDart.asUint8List();
  if (b.length < 12 ||
      !(b[0] == 255 && b[1] == 216 && b[2] == 255 ||
          b[0] == 137 && String.fromCharCodes(b, 1, 4) == 'PNG' ||
          String.fromCharCodes(b, 0, 4) == 'RIFF' &&
              String.fromCharCodes(b, 8, 12) == 'WEBP'))
    throw const FormatException('Choisis une image JPEG, PNG ou WebP.');
  final image = await _decode(file).toDart;
  try {
    final ratio = math.min(1.0, 1600 / math.max(image.width, image.height));
    final w = math.max(1, (image.width * ratio).round()),
        h = math.max(1, (image.height * ratio).round());
    final base = _create('canvas')
      ..width = w
      ..height = h;
    base.getContext('2d')
      ..fillStyle = '#ffffff'
      ..fillRect(0, 0, w, h)
      ..drawImage(image, 0, 0, w, h);
    return _Photo(base, w, h);
  } finally {
    image.close();
  }
}

class _Photo implements LocalPhoto {
  _Photo(this.base, this.width, this.height);
  final _Element base;
  final int width, height;
  late _Element preview;
  @override
  Uint8List render(
      int turns, double left, double top, double right, double bottom) {
    final w = turns.isOdd ? height : width, h = turns.isOdd ? width : height;
    final canvas = _create('canvas')
      ..width = math.max(1, ((right - left) * w).round())
      ..height = math.max(1, ((bottom - top) * h).round());
    canvas.getContext('2d')
      ..translate((.5 - left) * w, (.5 - top) * h)
      ..rotate(turns * math.pi / 2)
      ..drawImage(base, -width / 2, -height / 2, width, height);
    preview = canvas;
    return base64Decode(canvas.toDataURL('image/jpeg', .9).split(',').last);
  }

  @override
  Future<String> detect() async {
    if (!canDetect) throw UnsupportedError('TextDetector');
    final reader = (globalContext['TextDetector'] as JSFunction)
        .callAsConstructor<_Detector>();
    final results = await reader
        .detect(preview)
        .toDart
        .timeout(const Duration(seconds: 20));
    return results.toDart
        .map((r) => (r['rawValue'] as JSString).toDart.trim())
        .where((s) => s.isNotEmpty)
        .join('\n');
  }
}
