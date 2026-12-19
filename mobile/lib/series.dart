/// Series labels as printed in the catalogue. No prefix matching.
const List<String> bacSeries = [
  'A',
  'A1',
  'A2',
  'B',
  'C',
  'D',
  'E',
  'F',
  'F1',
  'F2',
  'F3',
  'F4',
  'G1',
  'G2',
  'GC2',
];

const _a = {'A', 'A1', 'A2'};
const _a12 = {'A1', 'A2'};
const _cd = {'C', 'D'};
const _cde = {'C', 'D', 'E'};
const _common = {'*'};

// DPFC 2026–2027. Keys are PDF page numbers, including the cover.
// A common page is available for practice, not a curriculum equivalence.
const _base = 'https://dpfc-ci.net/dpfc/2027/progressions/';
const _pages = <String, Map<int, Set<String>>>{
  // D01. Pages 9 and 13 revisit earlier school years.
  'ALLEMAND_PROGRESSIONS%20NATIONALES_DPFC_2026-2027.pdf': {
    9: _common,
    13: _common,
    15: _common,
    16: _common,
    17: _common,
  },
  // D03
  'ANGLAIS_2nd%20Cycle_PROGRESSIONS%202nd%20cycle_DPFC_2026_2027.pdf': {
    7: _a,
    8: _a,
    9: _cd,
    10: _cd,
  },
  // D04
  'Arts%20Plastiques_PE%20Nouveaux_6%C3%A8-Tle_DPFC_2026_2027.pdf': {
    20: _common,
    21: _common,
    22: _common,
  },
  // D06
  'Education%20Musicale_%20progression_DPFC_2026_2027.pdf': {
    9: _common,
    10: _common,
  },
  // D09
  'EPS_2nd%20Cycle_PROGRESSION%202nd%20CYCLE_DPFC_2026_2027.pdf': {
    2: _common,
    3: _common,
    4: _common,
    5: _common,
    6: _common,
    7: _common,
    8: _common,
  },
  // D10
  'ESPAGNOL-PROGRESSIONS_DPFC_2026_2027.pdf': {10: _common, 11: _common},
  // D14
  'FRANCAIS_2nd%20Cycle_2627_PROGRESSIONS_A%20USAGE%20PEDAGOGIQUE_DPFC_2026_2027.pdf':
      {
    11: _a,
    12: _a,
    13: _a,
    14: _cd,
    15: _cd,
    16: _cd,
  },
  // D15
  'HG_PROGRESSIONS_DPFC_2026_2027.pdf': {14: _common, 15: _common},
  // D16
  'MATHEMATIQUES%20-%20Progressions%20annuelles_DPFC_2026_2027.pdf': {
    13: {'A1'},
    14: {'A2'},
    15: {'C'},
    16: {'C'},
    17: {'D'},
  },
  // D17
  'PHILOSOPHIE_PROGRESSIONS%20ANNUELLES_DPFC_2026_2027.pdf': {
    5: _a12,
    6: _a12,
    7: _cde,
    8: _cde,
  },
  // D18
  'PHYSIQUE-CHIMIE_PROGRESSIONS%202026-2027_DPFC_2026_2027.pdf': {
    10: {'C'},
    11: {'D'},
  },
  // D19
  'SVT%20Progressions%20annuelles_DPFC_2026_2027.pdf': {
    12: _a,
    13: {'C'},
    14: {'D'},
  },
};

bool _matchesPage(Object? url, String series) {
  if (url is! String || !url.startsWith(_base)) return false;
  const marker = '#page=';
  final split = url.indexOf(marker, _base.length);
  if (split < 0) return false;
  final pages = _pages[url.substring(_base.length, split)];
  final page = int.tryParse(url.substring(split + marker.length), radix: 10);
  final scope = pages?[page];
  return scope != null && (scope.contains('*') || scope.contains(series));
}

bool _exam(Object? level, String exam, String series) {
  if (level != 'BAC' && level != 'BEPC') return false;
  if (exam.isEmpty) return series.isEmpty || level == 'BAC';
  return level == exam;
}

/// Empty filters select all. BEPC has no series. In the BAC view, rely on the
/// activity's linked pages, never its title, display position or subject alone.
bool matchesSeries(Map<String, dynamic> row, String exam, String series) {
  final content = row['content'];
  if (content is! Map || !_exam(content['level'], exam, series)) return false;
  if (series.isEmpty || content['level'] == 'BEPC') return true;
  if (!bacSeries.contains(series)) return false;
  final scope = row['series'];
  if (scope is List) return scope.contains(series);
  final ref = row['ref'];
  if (ref is! Map || ref['status'] == 'non_repere') return false;
  final urls = ref['urls'];
  return urls is List && urls.any((url) => _matchesPage(url, series));
}

/// Paper series are literal. A shared paper has a row for each documented
/// series. Filtering by kind (annale, exemple, format) remains independent.
bool matchesPaper(Map<String, dynamic> paper, String exam, String series) {
  if (!_exam(paper['exam'], exam, series)) return false;
  if (series.isEmpty || paper['exam'] == 'BEPC') return true;
  return (bacSeries.contains(series) || series == 'Non précisée') &&
      paper['series'] == series;
}
