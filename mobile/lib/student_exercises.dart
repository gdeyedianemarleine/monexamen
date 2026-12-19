part of 'student.dart';

const _bank = [
  (
    topic: 'Multiples',
    level: 'Découverte',
    minutes: 3,
    text: 'Quels nombres sont des multiples de 3 ?',
    options: ['12', '13', '15', '17'],
    answers: {0, 2},
    steps: [
      'Un multiple de 3 est le produit de 3 par un entier.',
      'Cherche les nombres dont la somme des chiffres est divisible par 3.',
      '12 = 3 × 4 et 15 = 3 × 5.'
    ]
  ),
  (
    topic: 'Équations',
    level: 'Intermédiaire',
    minutes: 5,
    text: 'Quelles équations ont pour solution x = 2 ?',
    options: ['2x = 8', '3x + 1 = 7', '5x = 10', 'x − 2 = 1'],
    answers: {1, 2},
    steps: [
      'Remplace chaque x par 2.',
      'Compare la partie gauche au membre de droite.',
      '3 × 2 + 1 = 7 et 5 × 2 = 10. Les autres égalités sont fausses.'
    ]
  ),
  (
    topic: 'Identités',
    level: 'Avancé',
    minutes: 8,
    text: 'Quelles expressions valent x² − 9 pour tout réel x ?',
    options: ['(x − 3)²', '(x + 3)(x − 3)', 'x(x + 3) − 3(x + 3)', 'x² + 9'],
    answers: {1, 2},
    steps: [
      'Reconnais une différence de deux carrés.',
      'Utilise la distributivité pour développer chaque proposition.',
      '(x + 3)(x − 3) = x² − 9. La troisième expression factorisée donne le même produit.'
    ]
  ),
];

class _Attempt {
  final int item, seconds;
  final bool correct, help;
  final DateTime date = DateTime.now();
  final Set<int> picks;
  _Attempt(this.item, this.correct, this.help, this.seconds, this.picks);
  String get summary =>
      '${_bank[item].topic} · ${correct ? 1 : 0}/1 · $seconds s · ${help ? 'Avec indice' : 'Autonome'}';
}

extension _Exercise on _StudentState {
  void launch(int index) {
    s.exercise = index;
    s.picks.clear();
    s.hints = 0;
    s.started = DateTime.now();
    go(34);
  }

  void solution(int i) {
    s.focus = i;
    go(37);
  }

  List<Widget> exercises() {
    final ex = _bank[s.exercise];
    final list = _bank.asMap().entries.where((e) {
      final b = e.value;
      return matches('searchEx', b.topic) &&
          (s.value('level', 'Tous') == 'Tous' || b.level == s.value('level')) &&
          (s.value('skill', 'Toutes') == 'Toutes' ||
              s.value('skill') == b.topic) &&
          b.minutes <= int.parse(s.value('duration', '10')) &&
          (!s.flags.contains('unseen') ||
              !s.attempts.any((a) => a.item == e.key));
    }).toList();
    switch (id) {
      case 31:
        return [
          field('searchEx', 'Rechercher une notion', live: true),
          Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [link(32), link(33), link(39), link(40)]),
          if (list.isEmpty)
            panel('Aucun choix disponible',
                'Change le niveau ou élargis les critères.'),
          for (final e in list)
            tile(
                e.value.topic,
                '${e.value.level} · ${e.value.minutes} min · Choix multiples',
                () => launch(e.key)),
          tile('Justifier un calcul', 'Rédaction libre · 10 min', () => go(35)),
        ];
      case 32:
        return [
          choices('skill', ['Toutes', for (final b in _bank) b.topic],
              label: 'Compétence'),
          choices('duration', ['10', '5', '3'],
              label: 'Durée maximale des QCM en minutes'),
          check('unseen', 'Uniquement les questions inédites'),
          action('Appliquer · ${list.length} QCM', () => go(31)),
          action('Tout réinitialiser', () {
            for (final k in ['skill', 'duration', 'level', 'searchEx']) {
              s.values.remove(k);
            }
            s.flags.remove('unseen');
            go(31);
          }, secondary: true),
        ];
      case 33:
        return [
          panel('Choisis ton niveau',
              'Commence par les multiples avant de travailler les équations.'),
          choices('level', ['Tous', for (final b in _bank) b.level]),
          for (final b in _bank)
            if (b.level == s.value('level')) panel(b.topic, b.text),
          link(31, 'Appliquer le niveau'),
        ];
      case 34:
        return [
          panel(ex.topic, ex.text),
          const Text('Sélectionne toutes les réponses correctes.'),
          for (final option in ex.options.asMap().entries)
            CheckboxListTile(
                title: Text(option.value),
                value: s.picks.contains(option.key),
                onChanged: (v) {
                  if (v == true) {
                    s.picks.add(option.key);
                  } else {
                    s.picks.remove(option.key);
                  }
                  refresh();
                }),
          action(
              'Vérifier',
              s.picks.isEmpty || s.started == null
                  ? null
                  : () {
                      final start = s.started;
                      if (start == null) return;
                      final correct = s.picks.length == ex.answers.length &&
                          s.picks.containsAll(ex.answers);
                      s.attempts.add(_Attempt(
                          s.exercise,
                          correct,
                          s.hints > 0,
                          DateTime.now().difference(start).inSeconds,
                          {...s.picks}));
                      s.started = null;
                      solution(s.attempts.length - 1);
                    }),
          link(36),
          favorite(34),
        ];
      case 35:
        return [
          panel('Justifier un calcul',
              'Un trajet de 120 km dure 2 h 30 min. Calcule sa vitesse moyenne en km/h et explique ta conversion.'),
          field('essay', 'Raisonnement', lines: 5),
          field('formula', 'Formule'),
          field('unit', 'Résultat et unité'),
          action('Garder comme copie à relire', () {
            if (s.value('essay').trim().isEmpty)
              return notice('Justifie ton résultat.');
            s.flags.add('pendingEssay');
            refresh();
          }),
          if (s.flags.contains('pendingEssay'))
            const Text(
                'En attente de correction locale · aucune note attribuée.'),
          favorite(35),
          link(31),
        ];
      case 36:
        return [
          panel(ex.topic, ex.text),
          for (var i = 0; i < s.hints; i++)
            panel('Indice ${i + 1}', ex.steps[i]),
          action(
              'Indice suivant · ${s.hints}/2',
              s.hints >= 2
                  ? null
                  : () {
                      s.hints++;
                      refresh();
                    }),
          link(34, 'Retour à la question'),
        ];
      case 37:
        if (s.attempts.isEmpty)
          return [
            const Text('Commence par une question pour obtenir sa correction.'),
            link(31)
          ];
        final result = s.attempts[s.focus], item = _bank[result.item];
        return [
          panel(result.correct ? 'Bravo !' : 'À retravailler', result.summary),
          panel(item.text,
              'Tes choix · ${result.picks.map((i) => item.options[i]).join(', ')}'),
          for (final step in item.steps.asMap().entries)
            fold('Étape ${step.key + 1}', step.value, open: step.key == 0),
          action('Réessayer', () => launch(result.item)),
          action('Question suivante',
              () => launch((result.item + 1) % _bank.length),
              secondary: true),
          link(38),
        ];
      case 38:
        final errors = s.attempts.where((a) => !a.correct);
        return [
          if (errors.isEmpty) const Text('Pas d’erreur enregistrée.'),
          for (final a in errors)
            tile(_bank[a.item].topic, '${_date(a.date)} · Réessayer',
                () => launch(a.item)),
          link(31),
        ];
      case 39:
        return dashboard();
      default:
        return [
          if (s.attempts.isEmpty) const Text('Aucune tentative enregistrée.'),
          for (final e in s.attempts.asMap().entries.toList().reversed)
            tile('Essai ${e.key + 1} · ${_date(e.value.date)}', e.value.summary,
                () => solution(e.key)),
          link(31),
        ];
    }
  }
}
