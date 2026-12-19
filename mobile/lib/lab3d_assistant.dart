import 'dart:math' as math;
import 'lab3d_model.dart';

enum LabIntent {
  projectile,
  pendulum,
  orbit,
  speed,
  length,
  altitude,
  angle,
  inclination,
  play,
  stop,
  reset,
  explain,
  hint,
  slow,
  unknown
}

/// Local nearest-example classifier. TF-IDF weights are fitted on this small
/// French corpus once. Character trigrams tolerate minor spelling mistakes.
class LabAssistant {
  static const _examples = {
    LabIntent.projectile: [
      'projectile',
      'tir',
      'lancer une balle',
      'trajectoire du ballon'
    ],
    LabIntent.pendulum: ['pendule', 'oscillation', 'balancier'],
    LabIntent.orbit: [
      'orbite',
      'satellite',
      'planète',
      'révolution autour de la terre'
    ],
    LabIntent.speed: ['vitesse', 'vitesse initiale', 'vitesse du tir', 'm/s'],
    LabIntent.length: ['longueur', 'fil du pendule', 'longueur du pendule'],
    LabIntent.altitude: [
      'altitude',
      'altitude du satellite',
      'orbite km',
      'km'
    ],
    LabIntent.angle: [
      'angle',
      'angle de tir',
      'amplitude',
      'angle du pendule',
      'angle du projectile'
    ],
    LabIntent.inclination: ['inclinaison', 'inclinaison de l’orbite'],
    LabIntent.play: [
      'démarre',
      'lance',
      'joue',
      'lecture',
      'reprends',
      'anime',
      'démarrer',
      'en marche'
    ],
    LabIntent.stop: ['arrête', 'stop', 'pause', 'suspends', 'en pause'],
    LabIntent.reset: [
      'réinitialise',
      'au début',
      'recommence',
      'remets à zéro'
    ],
    LabIntent.explain: [
      'explique',
      'pourquoi',
      'formule',
      'comment ça marche',
      'explique la formule'
    ],
    LabIntent.hint: ['aide', 'indice', 'défi', 'donne un indice', 'solution'],
    LabIntent.slow: ['ralentis', 'ralenti', 'moins vite', 'plus lentement'],
  };
  static final instance = LabAssistant._();
  final _idf = <String, double>{};
  final _corpus = <(LabIntent, Map<String, double>)>[];
  LabAssistant._() {
    final docs = [
      for (final e in _examples.entries)
        for (final phrase in e.value) (e.key, _features(phrase))
    ];
    for (final (_, terms) in docs) {
      for (final t in terms.keys) {
        _idf[t] = (_idf[t] ?? 0) + 1;
      }
    }
    _idf.updateAll((t, n) => 1 + math.log((1 + docs.length) / (1 + n)));
    for (final (kind, terms) in docs) {
      _corpus.add((kind, _vector(terms)));
    }
  }

  Map<String, double> _features(String text) {
    var s = text
        .toLowerCase()
        .replaceAll(RegExp('[éèêë]'), 'e')
        .replaceAll(RegExp('[àâ]'), 'a')
        .replaceAll('ç', 'c')
        .replaceAll('î', 'i')
        .replaceAll('ô', 'o');
    final tokens = RegExp('[a-z]+(?:/s)?').allMatches(s);
    final terms = <String, double>{};
    for (final m in tokens) {
      final w = m[0]!;
      if (const {
        'a',
        'un',
        'une',
        'le',
        'la',
        'les',
        'de',
        'du',
        'des',
        'mon',
        'ma',
        'mets',
        'regle',
        'sur',
        'avec',
        'moi',
        's',
        'il',
        'te',
        'plait',
        'montre',
        'passe',
        'en',
        'pour',
        'degres',
        'degre',
        'metres',
        'metre',
        'm'
      }.contains(w)) continue;
      terms['w:$w'] = 2;
      final p = '^$w~';
      for (var i = 0; i + 3 <= p.length; i++) {
        terms[p.substring(i, i + 3)] = 1;
      }
    }
    return terms;
  }

  Map<String, double> _vector(Map<String, double> raw) {
    final v = raw.map((t, n) => MapEntry(t, n * (_idf[t] ?? 4)));
    final norm = math.sqrt(v.values.fold<double>(0, (s, n) => s + n * n));
    return v.map((k, n) => MapEntry(k, n / norm));
  }

  LabIntent classify(String query) {
    if (query.length > 100 ||
        RegExp(r'[;<>{}=+*/\\]').hasMatch(query.replaceAll('m/s', '')))
      return LabIntent.unknown;
    final input = _vector(_features(query));
    var best = 0.41;
    var intent = LabIntent.unknown;
    for (final (candidate, v) in _corpus) {
      final similarity = v.entries
          .fold<double>(0, (s, e) => s + e.value * (input[e.key] ?? 0));
      if (similarity > best) {
        best = similarity;
        intent = candidate;
      }
    }
    return intent;
  }

  // Only one bounded physical quantity is accepted. No executable input.
  (LabPhysics?, String) adjust(LabIntent intent, String query, LabPhysics p) {
    final scene = switch (intent) {
      LabIntent.speed => LabScene.projectile,
      LabIntent.length => LabScene.pendulum,
      LabIntent.altitude || LabIntent.inclination => LabScene.orbit,
      LabIntent.angle => query.toLowerCase().contains('pendul')
          ? LabScene.pendulum
          : query.toLowerCase().contains('tir') ||
                  query.toLowerCase().contains('projectile')
              ? LabScene.projectile
              : p.scene,
      _ => null,
    };
    if (scene == null)
      return (
        null,
        'Précise la grandeur à régler, par exemple « vitesse 18 m/s ».'
      );
    final current = scene == p.scene ? p : LabPhysics(scene);
    final first = const {LabIntent.speed, LabIntent.length, LabIntent.altitude}
        .contains(intent);
    final dial = first ? scene.first : scene.second;
    final nums =
        RegExp(r'[-−]?[0-9]+(?:[.,][0-9]+)?').allMatches(query).toList();
    final value = nums.length == 1
        ? double.tryParse(
            nums.single[0]!.replaceAll(',', '.').replaceAll('−', '-'))
        : null;
    if (value == null || value < dial.min || value > dial.max) {
      return (
        null,
        '${dial.label} entre ${dial.display(dial.min)} et ${dial.display(dial.max)}.'
      );
    }
    final unit = query.substring(nums.single.end).trim().toLowerCase();
    if (unit.isNotEmpty &&
        unit != dial.unit &&
        !(dial.unit == '°' && const {'degré', 'degrés'}.contains(unit)) &&
        !(dial.unit == 'm' && const {'mètre', 'mètres'}.contains(unit))) {
      return (
        null,
        'Utilise cette unité pour ${dial.label.toLowerCase()} : ${dial.unit}.'
      );
    }
    final x = dial.quantize(value);
    return (
      LabPhysics(scene, first ? x : current.a, first ? current.b : x),
      '${dial.label} • ${dial.display(x)}'
    );
  }
}
