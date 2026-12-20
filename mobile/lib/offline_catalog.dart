import 'package:flutter/services.dart';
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

Future<List<_Row>> _read() async {
  try {
    final rows =
        decodeLibrary(await rootBundle.loadString('assets/offline.json'));
    if (rows.isEmpty || rows.any((r) => r['reserved'] == true)) {
      throw const FormatException('Catalogue local invalide.');
    }
    return _cached =
        List<_Row>.unmodifiable([...rows, ...await workshopRows()]);
  } catch (_) {
    _bundle = null;
    rethrow;
  }
}

Future<List<_Row>> offlineDocuments() async => [
      for (final row in await offlineRows())
        if (inClass(row, study.exam, study.series)) row['content'] as _Row,
    ];
