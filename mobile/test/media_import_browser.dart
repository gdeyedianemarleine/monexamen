import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import '../lib/media_import_web.dart';

void main() {
  void selectPhoto() async {
    try {
      final image = await pickPhoto();
      if (image == null) {
        print('cancel');
        return;
      }
      final bytes = image.render(1, 0, .5, 1, 1);
      if (bytes.isEmpty) throw StateError('empty');
      print(canDetect ? await image.detect() : 'manual');
    } on FormatException {
      print('invalid');
    }
  }

  void selectText() async {
    try {
      print(await pickText());
    } on FormatException {
      print('invalid');
    }
  }

  globalContext['selectPhoto'] = selectPhoto.toJS;
  globalContext['selectText'] = selectText.toJS;
}
