/// Print the activities available to each profile using the same filters as the app.
/// Run with the JSON response from /api/lessons saved as the first argument.
import 'dart:convert';
import 'dart:io';
import '../mobile/lib/series.dart';

void main(List<String> arguments) {
  if (arguments.length != 1) {
    throw ArgumentError('Indiquez le fichier JSON des leçons.');
  }
  final response = jsonDecode(File(arguments.single).readAsStringSync());
  final rows = (response['lessons'] as List).cast<Map<String, dynamic>>();
  final result = <String, List<int>>{};
  for (final series in ['', ...bacSeries]) {
    final exam = series.isEmpty ? 'BEPC' : 'BAC';
    result[series.isEmpty ? '3e' : series] = [
      for (final row in rows)
        if (matchesSeries(row, exam, series)) row['order'] as int
    ];
  }
  stdout.writeln(jsonEncode(result));
}
