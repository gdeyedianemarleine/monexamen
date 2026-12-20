import 'dart:convert';
import 'dart:io';
import '../mobile/lib/series.dart';

void main(List<String> args) {
  final index = jsonDecode(File('offline/bank-feed.json').readAsStringSync());
  final pack = jsonDecode(
    File('offline/${index["sha256"]}.json').readAsStringSync(),
  );
  final result = {};
  for (final r in [...pack['lessons'], ...pack['workshops']['lessons']]) {
    final list = [
      for (final s in bacSeries)
        if (matchesSeries(r, 'BAC', s)) s,
    ];
    if (matchesSeries(r, 'BEPC', '')) list.add('3e');
    result[r['id']] = list;
  }
  File(args.single).writeAsStringSync(jsonEncode(result));
}
