import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Lit et analyse un gros fichier embarqué hors de l’isolat principal, sans
/// garder son texte en mémoire. Sur le web, `compute` s’exécute sur place.
Future<T> parseAsset<T>(String path, T Function(Uint8List) parse) async {
  final data = await rootBundle.load(path);
  return compute(parse, Uint8List.sublistView(data), debugLabel: path);
}
