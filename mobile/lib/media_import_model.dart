import 'dart:convert';
import 'dart:typed_data';

abstract interface class LocalPhoto {
  Uint8List render(
      int turns, double left, double top, double right, double bottom);
  Future<String> detect();
}

String textFromBytes(Uint8List bytes) {
  if (bytes.length > 65536)
    throw const FormatException('Le fichier dépasse 64 Kio.');
  String value;
  try {
    value = utf8.decode(bytes).trim();
  } on FormatException {
    throw const FormatException('Choisis un texte enregistré en UTF-8.');
  }
  if (value.isEmpty || value.contains(RegExp(r'[\x00-\x08\x0b\x0c\x0e-\x1f]')))
    throw const FormatException('Texte vide ou illisible.');
  return value;
}
