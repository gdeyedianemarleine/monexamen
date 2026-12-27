import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/answers.dart';
import 'package:mission_reader/books_model.dart';

/// Les variantes sont tirées des vraies questions à compléter des livres.
/// ANSWERS_LOG=chemin écrit le détail, variante par variante.
void main() {
  const languages = {'Français', 'Anglais', 'Espagnol', 'Allemand'};
  final gaps = [
    for (final f in Directory('assets/livres').listSync().whereType<File>())
      if (f.path.endsWith('.json'))
        for (final b in [Book.parse(f.readAsStringSync())])
          for (final c in b.chapters)
            for (final e in c.exercises)
              if (e.kind == 'gap')
                (book: b.level, subject: b.subject, chapter: c.id, e: e)
  ];
  String bare(String s) => s
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[àâä]'), 'a')
      .replaceAll(RegExp('[îï]'), 'i')
      .replaceAll(RegExp('[ôö]'), 'o')
      .replaceAll(RegExp('[ùûü]'), 'u')
      .replaceAll('ç', 'c');

  /// L’unité que demande la dernière question, telle qu’elle est écrite.
  String? unitOf(String text) {
    final parts = text.replaceAll('\u00a0', ' ').split('?');
    final asked = parts[parts.length > 1 ? parts.length - 2 : 0]
        .split(RegExp(r'[.!:] (?=\p{Lu})', unicode: true))
        .last;
    final found = [
      for (final m in RegExp(
              r'(?:\ben (?=(?:battements par minute|F CFA|[\p{L}Ω%°δμ/²³·]+)(?: *$|,))'
              r'(?!air|ligne|x |y )'
              r'|\b[Cc]ombien (?:de |d’)(?=[\p{L}%°/²³]+ (?!par min|et)))'
              r'(battements par minute|F CFA|[\p{L}%°Ωδμ/²³·]+)',
              unicode: true)
          .allMatches(asked))
        m[1]!
    ];
    return found.lastOrNull;
  }

  test('Les variantes légitimes des 24 livres sont acceptées', () {
    expect(gaps.length, greaterThan(1100));
    final counts = <String, (int, int)>{};
    final refused = <String>[], log = <Map<String, Object>>[];
    void check(String name, String own, dynamic g, bool wanted) {
      final ok = acceptsAnswer(own, g.e.answer,
          subject: g.subject, question: g.e.text);
      final old = counts[name] ?? (0, 0);
      counts[name] = (old.$1 + (ok ? 1 : 0), old.$2 + 1);
      log.add({
        'variante': name,
        'saisie': own,
        'attendu': g.e.answer,
        'ok': ok,
        'chapitre': g.chapter,
        'exercice': g.e.id,
        'matiere': g.subject,
        'texte': g.e.text
      });
      if (ok != wanted) {
        refused.add('$name · ${g.chapter} ${g.e.id} · « $own » pour '
            '« ${g.e.answer} » · ${g.e.text}');
      }
    }

    for (final g in gaps) {
      final a = g.e.answer, n = readNumber(a);
      check('identique', a, g, true);
      check('espaces et point final', '  $a . ', g, true);
      if (n != null) {
        final plain = '$n'.replaceAll('.', ',').replaceFirst('-', '−');
        check('nombre sans espace', plain, g, true);
        check('point décimal', plain.replaceAll(',', '.'), g, true);
        check('zéros inutiles', plain.contains(',') ? '${plain}0' : '$plain,0',
            g, true);
        if (n < 0) check('tiret du clavier', '$n', g, true);
        if (n > 0) check('signe plus', '+$plain', g, true);
        if (n.abs() >= 1000) {
          final spaced = '$n'.replaceAllMapped(
              RegExp(r'(?<=\d)(?=(\d{3})+$)'), (_) => '\u202f');
          check('espace de milliers', spaced, g, true);
        }
        final unit = unitOf(g.e.text);
        if (unit != null) {
          check('unité demandée', '$plain $unit', g, true);
          check('unité demandée, collée', '$plain$unit', g, true);
        }
        // Fausses réponses.
        check('valeur voisine', '${n + 1}'.replaceAll('.', ','), g, false);
        check('signe opposé', n == 0 ? '1' : '${-n}', g, false);
        check('autre unité', '$plain lieues', g, false);
        check('dix fois trop', '${n * 10}', g, false);
        if (unit != null) check('unité seule', unit, g, false);
      } else {
        check('majuscules', a.toUpperCase(), g, true);
        check(
            'majuscule initiale', a[0].toUpperCase() + a.substring(1), g, true);
        if (a.contains('’')) {
          check('apostrophe droite', a.replaceAll('’', "'"), g, true);
        }
        if (a.contains(' ')) {
          check('espaces doublés', a.replaceAll(' ', '  '), g, true);
        }
        if (a.contains('/')) {
          check('fraction espacée', a.replaceAll('/', ' / '), g, true);
        }
        final language = languages.contains(g.subject);
        if (bare(a) != a) {
          check('sans accent${language ? ' (langue)' : ''}', bare(a), g,
              !language);
        }
        if (!language && RegExp(r'^[a-zà-ÿ-]{3,}$').hasMatch(a)) {
          final vowel = RegExp('^[aeiouyéèêàâîïôœh]').hasMatch(a);
          check('article défini', vowel ? 'l’$a' : 'la $a', g, true);
          if (a.contains('-')) {
            check('sans trait d’union', a.replaceAll('-', ' '), g, true);
          }
        }
        if (g.subject == 'Français' &&
            RegExp('nomme-t-on|appelle-t-on|Quel mot désigne')
                .hasMatch(g.e.text)) {
          check('article défini (français)', 'la $a', g, true);
        }
        check('mot tronqué', a.length > 1 ? a.substring(1) : 'zz', g, false);
        check('négation', 'pas $a', g, false);
      }
      check('vide', ' ', g, false);
    }
    // ignore: avoid_print
    counts.forEach((k, v) => print('$k : ${v.$1} acceptées sur ${v.$2}'));
    final path = Platform.environment['ANSWERS_LOG'];
    if (path != null) File(path).writeAsStringSync(jsonEncode(log));
    expect(refused, isEmpty, reason: refused.take(40).join('\n'));
  });

  test('Une unité n’est admise que si l’énoncé la demande', () {
    bool ok(String own, String answer, String question) =>
        acceptsAnswer(own, answer,
            subject: 'Mathématiques', question: question);
    const cm = 'Un côté mesure 3 m. Combien mesure MN en cm ?';
    for (final own in ['18 cm', '18cm', '18 centimètres', '18 centimetres']) {
      expect(ok(own, '18', cm), isTrue, reason: own);
    }
    for (final own in ['18 m', '18 mm', '18 cm²', '18 cM', '18 kg', '1,8 cm']) {
      expect(ok(own, '18', cm), isFalse, reason: own);
    }
    const speed = 'x = 3t en mètres, t en secondes. Quelle est la norme de sa '
        'vitesse, en m/s ?';
    expect(ok('5 m/s', '5', speed), isTrue);
    expect(ok('5 mètres par seconde', '5', speed), isTrue);
    expect(ok('5 m', '5', speed), isFalse);
    expect(ok('5 s', '5', speed), isFalse);
    expect(ok('5 km/h', '5', speed), isFalse);
    const energy = 'Quelle énergie magnétique contient-elle, en mJ ?';
    expect(ok('76 mj', '76', energy), isTrue);
    expect(ok('76 MJ', '76', energy), isFalse);
    expect(ok('76 J', '76', energy), isFalse);
    const points = 'De combien de points de pourcentage augmente-t-elle ?';
    expect(ok('9 points', '9', points), isTrue);
    expect(ok('9 %', '9', points), isFalse);
    const drop = 'By how many percentage points did it fall?';
    expect(ok('3 %', '3', drop), isFalse);
    expect(ok('6 N', '6', 'Nach wie vielen Monaten kann sie es bezahlen?'),
        isFalse);
    expect(
        ok('6 Monaten', '6', 'Nach wie vielen Monaten kann sie es bezahlen?'),
        isTrue);
    expect(ok('25 %', '25', 'Quelle est la baisse en pourcentage ?'), isTrue);
    expect(ok('12 000 FCFA', '12000', 'Combien de francs reçoit-il ?'), isTrue);
    expect(
        ok('72 L', '72', 'Combien de litres perd-il en 24 heures ?'), isTrue);
    expect(
        ok('72 h', '72', 'Combien de litres perd-il en 24 heures ?'), isFalse);
    expect(ok('18 cm', '18', 'Combien vaut a ?'), isFalse);
    expect(acceptsAnswer('18 cm', '18'), isFalse);
  });

  test('L’article ne passe pas dans un exercice de grammaire', () {
    expect(
        acceptsAnswer('l’a', 'a',
            subject: 'Français', question: 'Complète avec a ou l’a.'),
        isFalse);
    expect(
        acceptsAnswer('le meilleur', 'meilleur',
            subject: 'Français', question: 'Complète avec le comparatif.'),
        isFalse);
    expect(
        acceptsAnswer('l’oxymore', 'oxymore',
            subject: 'Français', question: 'Comment nomme-t-on cette figure ?'),
        isTrue);
    expect(acceptsAnswer('the to', 'to', subject: 'Anglais'), isFalse);
    expect(acceptsAnswer('l’ellipse', 'ellipse', subject: 'Arts plastiques'),
        isTrue);
    expect(acceptsAnswer('l’éclipse', 'ellipse', subject: 'Arts plastiques'),
        isFalse);
    expect(
        acceptsAnswer('Ki Zerbo', 'Ki-Zerbo', subject: 'Philosophie'), isTrue);
    expect(acceptsAnswer('7 / 8', '7/8', subject: 'Mathématiques'), isTrue);
    expect(acceptsAnswer('7 8', '7/8', subject: 'Mathématiques'), isFalse);
    expect(acceptsAnswer(',65', '0,65', subject: 'Mathématiques'), isTrue);
  });
}
