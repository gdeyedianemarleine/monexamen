import 'bank_sync.dart';
import 'dart:convert';
import 'dart:typed_data' show Uint8List;
import 'asset_parse.dart';
import 'main.dart' show decodeLibrary;
import 'workshops.dart' show workshopRows, inClass;
import 'study.dart' show study;

typedef _Row = Map<String, dynamic>;
Future<List<_Row>>? _bundle;
List<_Row>? _cached;

int catalogueGeneration = 0;
void invalidateCatalogue() {
  catalogueGeneration++;
  _bundle = null;
  _cached = null;
}

/// The local catalogue never depends on account, cache, or API availability.
Future<List<_Row>> offlineRows() =>
    _cached == null ? (_bundle ??= _read()) : Future.value(_cached!);

List<_Row> _decode(Uint8List bytes) => decodeLibrary(utf8.decode(bytes));

Future<List<_Row>> _read() async {
  final generation = catalogueGeneration;
  try {
    final rows = bankPack?.lessons ??
        await parseAsset<List<_Row>>('assets/offline.json', _decode);
    if (rows.isEmpty || rows.any((r) => r['reserved'] == true)) {
      throw const FormatException('Catalogue local invalide.');
    }
    final workshops = await workshopRows();
    if (generation != catalogueGeneration) return offlineRows();
    return _cached = List<_Row>.unmodifiable([...rows, ...workshops]);
  } catch (_) {
    if (generation == catalogueGeneration) _bundle = null;
    rethrow;
  }
}

Future<List<_Row>> offlineDocuments() async => [
      for (final row in await offlineRows())
        if (inClass(row, study.exam, study.series)) row['content'] as _Row,
    ];
