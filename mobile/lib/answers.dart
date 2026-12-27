/// Correction commune des réponses saisies au clavier.
enum AnswerCheck { exact, accent, wrong }

const _languages = {
  'Français',
  'Anglais',
  'Espagnol',
  'Allemand',
};

const _accents = {
  'à': 'a', 'â': 'a', 'ä': 'a', 'á': 'a', 'ç': 'c', 'é': 'e', 'è': 'e', //
  'ê': 'e', 'ë': 'e', 'î': 'i', 'ï': 'i', 'í': 'i', 'ô': 'o', 'ö': 'o',
  'ó': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ú': 'u', 'ñ': 'n', 'œ': 'oe',
  'æ': 'ae', 'ß': 'ss',
};

String _clean(String value) => value
    .toLowerCase()
    .replaceAll(RegExp('[’‘ʼ`´]'), "'")
    .replaceAll(RegExp('[−–—‑]'), '-')
    .replaceAll(RegExp(r'[\s\u00a0\u202f\u2009]+'), ' ')
    .replaceAll(RegExp(r'(?<=\d) ?/ ?(?=\d)'), '/')
    .trim()
    .replaceFirst(RegExp(r'\s*[.!;,]$'), '')
    .trim();

const _number = r'[+-]? ?(?:(?:\d{1,3}(?: \d{3})+|\d+)(?:[.,]\d+)?|[.,]\d+)';
final _alone = RegExp('^$_number\$');

/// Un nombre seul, avec virgule ou point décimal et espaces de milliers.
num? readNumber(String value) {
  final text = _clean(value);
  if (!_alone.hasMatch(text)) return null;
  return num.tryParse(text.replaceAll(' ', '').replaceAll(',', '.'));
}

String stripAccents(String value) =>
    value.toLowerCase().split('').map((c) => _accents[c] ?? c).join();

/// Une faute d’accent reste une faute dans les matières de langue.
AnswerCheck checkAnswer(String? given, String expected) {
  if (given == null) return AnswerCheck.wrong;
  final own = _clean(given), target = _clean(expected);
  if (own.isEmpty) return AnswerCheck.wrong;
  if (own == target) return AnswerCheck.exact;
  final a = readNumber(own), b = readNumber(target);
  if (a != null && b != null) {
    return a == b ? AnswerCheck.exact : AnswerCheck.wrong;
  }
  return stripAccents(own) == stripAccents(target)
      ? AnswerCheck.accent
      : AnswerCheck.wrong;
}

/// Écritures d’une même unité, le symbole d’abord.
const _units = [
  ['%', 'pourcent', 'pour cent', 'pourcentage', 'percent', 'percentage'],
  ['F', 'francs', 'franc', 'FCFA', 'F CFA', 'CFA', 'francs CFA'],
  ['°', 'degrés', 'degré'],
  ['°C', '°', 'degrés', 'degrés Celsius'],
  ['km', 'kilomètres', 'kilomètre'],
  ['m', 'mètres', 'mètre', 'metres', 'metre'],
  ['cm', 'centimètres', 'centimètre'],
  ['mm', 'millimètres', 'millimètre'],
  ['nm', 'nanomètres', 'nanomètre'],
  ['m²', 'mètres carrés', 'mètre carré'],
  ['cm²', 'centimètres carrés', 'centimètre carré'],
  ['m³', 'mètres cubes', 'mètre cube'],
  ['cm³', 'centimètres cubes', 'centimètre cube'],
  ['t', 'tonnes', 'tonne'],
  ['kg', 'kilogrammes', 'kilogramme'],
  ['g', 'grammes', 'gramme'],
  ['mg', 'milligrammes', 'milligramme'],
  ['L', 'litres', 'litre'],
  ['mL', 'millilitres', 'millilitre'],
  ['h', 'heures', 'heure'],
  ['min', 'minutes', 'minute', 'mn'],
  ['s', 'secondes', 'seconde'],
  ['ms', 'millisecondes', 'milliseconde'],
  ['m/s', 'mètres par seconde', 'm.s-1'],
  ['m/s²', 'm.s-2'],
  ['L/min', 'litres par minute'],
  ['battements par minute', 'bpm', 'batt/min'],
  ['N', 'newtons', 'newton'],
  ['mN', 'millinewtons'],
  ['J', 'joules', 'joule'],
  ['mJ', 'millijoules'],
  ['kWh', 'kilowattheures'],
  ['W', 'watts', 'watt'],
  ['V', 'volts', 'volt'],
  ['A', 'ampères', 'ampère'],
  ['mA', 'milliampères'],
  ['Ω', 'ohms', 'ohm'],
  ['Hz', 'hertz'],
  ['T', 'teslas', 'tesla'],
  ['mT', 'millitesla', 'milliteslas'],
  ['µT', 'μT', 'microteslas'],
  ['Wb', 'webers', 'weber'],
  ['Bq', 'becquerels', 'becquerel'],
  ['δ', 'dioptries', 'dioptrie'],
  ['mol', 'moles', 'mole'],
  ['cM', 'centimorgans', 'centimorgan'],
];

String _unit(String value) => value
    .replaceAll('²', '2')
    .replaceAll('³', '3')
    .replaceAll('⁻¹', '-1')
    .replaceAll('⁻²', '-2')
    .replaceAll(RegExp('[·×]'), '.')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Les symboles gardent leurs majuscules, car mJ n’est pas MJ. Un symbole tout
/// en minuscules (hz, ml) reste lisible, sauf s’il change le préfixe.
bool _sameUnit(String own, String target) {
  if (own == target) return true;
  if (stripAccents(own) != stripAccents(target)) return false;
  if (target.length > 3) return true;
  return own == own.toLowerCase() && !target.startsWith('M') && target != 'cM';
}

final _wanted = RegExp(
    r'(?:(?:\ben|\bin|combien de|how many|wie vielen?|cu[aá]nt[oa]s) |combien d’)'
    r'(?=[\p{L}°%])',
    caseSensitive: false,
    unicode: true);
final _percent = RegExp(
    r'(?<!points de )pourcentage|(?<!points? of |points de )percentage(?! points)',
    caseSensitive: false);

/// L’unité écrite est celle que l’énoncé demande : « 18 cm » pour « en cm ? »,
/// jamais « 18 m ». Seule la dernière question de l’énoncé fait foi.
bool _asksUnit(String unit, String raw) {
  final question = raw.replaceAll(RegExp(r'\s+'), ' ');
  final ends = question.lastIndexOf('?');
  final text = ends < 0 ? question : question.substring(0, ends);
  final start = ends < 0
      ? 0
      : [
            for (final m in RegExp(r'[.!?:] (?=[\p{Lu}¿])', unicode: true)
                .allMatches(text))
              m.end
          ].lastOrNull ??
          0;
  final asked = _unit(text.substring(start).replaceAll("'", '’'));
  final own = _unit(unit);
  if (own == '%' && _percent.hasMatch(asked)) return true;
  final names = {
    own,
    for (final u in _units)
      if (u.any((n) => _sameUnit(own, _unit(n)))) ...u.map(_unit)
  };
  if (names.length == 1 && own.length < 2) return false;
  // « mL par minute » n’est pas « mL », mais « messages par mois » se compte
  // en messages.
  final after = RegExp(
      names.length > 1
          ? r'^(?:[\p{L}\d/%°]|\.[\p{L}\d]| par | points)'
          : r'^(?:[\p{L}\d/%°]|\.[\p{L}\d])',
      unicode: true);
  // « x en mètres, t en secondes… en m/s ? » : la dernière unité l’emporte.
  for (final m in _wanted.allMatches(asked).toList().reversed) {
    final rest = asked.substring(m.end);
    for (final n in names) {
      if (rest.length < n.length ||
          !_sameUnit(rest.substring(0, n.length), n)) {
        continue;
      }
      final next = rest.substring(n.length);
      if (!after.hasMatch(next)) {
        return true;
      }
    }
    final known = _units.expand((u) => u).map(_unit).any((n) =>
        rest.startsWith(n) &&
        !RegExp(r'^[\p{L}\d]', unicode: true)
            .hasMatch(rest.substring(n.length)));
    if (known) return false;
  }
  return false;
}

final _article =
    RegExp(r"^(?:l'|(?:le|la|les|un|une) )(?=\p{L})", unicode: true);
final _naming = RegExp(
    r'\b(?:nomme|appelle|quel (?:mot|nom) désigne|quelle figure)\b',
    caseSensitive: false);

/// Un article devant le nom et l’oubli d’un trait d’union ne changent pas la
/// connaissance évaluée.
String _core(String value) => stripAccents(_clean(value))
    .replaceFirst(_article, '')
    .replaceAll(RegExp(r'(?<=\p{L}{2})-(?=\p{L}{2})', unicode: true), ' ');

/// [question] : l’énoncé, pour admettre l’unité qu’il demande.
bool acceptsAnswer(String? given, String expected,
    {String? subject, String question = ''}) {
  final check = checkAnswer(given, expected);
  if (check == AnswerCheck.exact) return true;
  if (given == null) return false;
  if (readNumber(expected) != null) {
    final parts =
        RegExp('^($_number) ?([^\\d\\s.,/+-].*)\$').firstMatch(_spaced(given));
    return parts != null &&
        checkAnswer(parts[1], expected) == AnswerCheck.exact &&
        _asksUnit(parts[2]!, question);
  }
  if (subject == null) return false;
  if (!_languages.contains(subject)) {
    return check == AnswerCheck.accent || _core(given) == _core(expected);
  }
  // En français, l’article compte dans les exercices de grammaire.
  return subject == 'Français' &&
      _naming.hasMatch(question) &&
      checkAnswer(_clean(given).replaceFirst(_article, ''), expected) ==
          AnswerCheck.exact;
}

/// La saisie nettoyée, avec ses majuscules : elles comptent dans une unité.
String _spaced(String value) => value
    .replaceAll(RegExp('[−–—‑]'), '-')
    .replaceAll(RegExp(r'[\s\u00a0\u202f\u2009]+'), ' ')
    .trim()
    .replaceFirst(RegExp(r'\s*[.!;,]$'), '')
    .trim();
