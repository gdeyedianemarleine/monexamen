import 'package:flutter/services.dart';
import 'api_config.dart' show booksHeld;
import 'asset_parse.dart';
import 'books_model.dart';

const _folder = 'assets/livres/', _levels = ['BEPC', 'BAC'];
final _library = <String, Future<List<Book>>>{};

/// Les livres embarqués d’un niveau (BEPC ou BAC), ou tous sans [level]. Lus
/// une seule fois, l’un après l’autre. Disponible hors connexion.
Future<List<Book>> loadLibrary([String? level]) async {
  if (level != null) return _library[level] ??= _read(level);
  return [for (final l in _levels) ...await loadLibrary(l)];
}

Future<List<Book>> _read(String level) async {
  if (booksHeld || !_levels.contains(level)) return const [];
  try {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    // Le nom d’un livre commence par son niveau : bac-svt.json.
    final prefix = '$_folder${level.toLowerCase()}-';
    final books = [
      for (final path in manifest.listAssets())
        if (path.startsWith(prefix) && path.endsWith('.json'))
          await parseAsset(path, Book.decode)
    ];
    return books..sort((a, b) => a.subject.compareTo(b.subject));
  } catch (_) {
    _library.remove(level);
    rethrow;
  }
}
