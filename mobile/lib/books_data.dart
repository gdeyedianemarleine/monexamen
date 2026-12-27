import 'package:flutter/services.dart';
import 'api_config.dart' show booksHeld;
import 'books_model.dart';

Future<List<Book>>? _library;

/// Les livres embarqués, lus une seule fois. Disponible hors connexion.
Future<List<Book>> loadLibrary() => _library ??= _read();

Future<List<Book>> _read() async {
  if (booksHeld) return const [];
  try {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final books = [
      for (final path in manifest.listAssets())
        if (path.startsWith('assets/livres/') && path.endsWith('.json'))
          Book.parse(await rootBundle.loadString(path, cache: false))
    ];
    return books
      ..sort((a, b) => a.level == b.level
          ? a.subject.compareTo(b.subject)
          : b.level.compareTo(a.level));
  } catch (_) {
    _library = null;
    rethrow;
  }
}
