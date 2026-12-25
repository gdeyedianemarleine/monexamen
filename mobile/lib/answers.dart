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
    .trim()
    .replaceFirst(RegExp(r'\s*[.!;,]$'), '')
    .trim();

/// Un nombre seul, avec virgule ou point décimal et espaces de milliers.
num? readNumber(String value) {
  final text = _clean(value);
  if (!RegExp(r'^[+-]? ?(\d+|\d{1,3}( \d{3})+)([.,]\d+)?$').hasMatch(text)) {
    return null;
  }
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

bool acceptsAnswer(String? given, String expected, {String? subject}) =>
    switch (checkAnswer(given, expected)) {
      AnswerCheck.exact => true,
      AnswerCheck.accent => subject != null && !_languages.contains(subject),
      AnswerCheck.wrong => false,
    };
