part of 'student.dart';

const _base = [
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

class _Question {
  final String subject, topic, level, text, exam;
  final int minutes;
  final List<String> options, steps;
  final Set<int> answers;
  _Question(this.subject, this.topic, this.level, this.text, this.exam,
      this.minutes, this.options, this.steps, this.answers);
  late final String key = jsonEncode([subject, exam, topic, text, options]);
  _Doc get json => {
        'subject': subject,
        'topic': topic,
        'level': level,
        'text': text,
        'exam': exam,
        'minutes': minutes,
        'options': options,
        'steps': steps,
        'answers': answers.toList()
      };
  factory _Question.read(_Doc d) => _Question(
      d['subject'],
      d['topic'],
      d['level'],
      d['text'],
      d['exam'],
      d['minutes'],
      List<String>.from(d['options']),
      List<String>.from(d['steps']),
      Set<int>.from(d['answers']));
}

final List<_Question> _bank = [
  for (final b in _base)
    _Question('Mathématiques', b.topic, b.level, b.text, 'Tous', b.minutes,
        b.options, b.steps, b.answers),
];
void _indexExercises() {
  _bank.removeRange(_base.length, _bank.length);
  for (final d in _courses) {
    final blocks = (d['blocks'] as List).cast<_Doc>();
    for (final b
        in blocks.where((e) => ['choice', 'boolean'].contains(e['type']))) {
      final data = b['data'];
      final level = d['level'] == 'BAC'
          ? 'Avancé'
          : b['settings']['points'] == 1
              ? 'Découverte'
              : 'Intermédiaire';
      String hint(String kind) =>
          blocks.firstWhere((block) => block['type'] == kind,
              orElse: () => {
                    'data': {'text': d['skill']}
                  })['data']['text'];
      _bank.add(_Question(
          d['subject'],
          d['title'],
          level,
          data['text'],
          d['level'],
          level == 'Découverte' ? 3 : 5,
          List<String>.from(data['options']),
          [hint('prior'), hint('summary'), data['feedback']],
          {data['answer'] as int}));
    }
  }
  _questionsByKey = {for (final q in _bank) q.key: q};
}

Map<String, _Question> _questionsByKey = {for (final q in _bank) q.key: q};
_Question? _findExercise(String key) => _questionsByKey[key];

class _Attempt {
  final _Question item;
  final int seconds;
  final bool correct, help;
  final DateTime date;
  final Set<int> picks;
  _Attempt(this.item, this.correct, this.help, this.seconds, this.picks,
      {DateTime? when})
      : date = when ?? DateTime.now();
  String get summary =>
      '${item.topic} · ${correct ? 1 : 0}/1 · $seconds s · ${help ? 'Avec indice' : 'Autonome'}';
  _Doc get json => {
        'item': item.json,
        'seconds': seconds,
        'correct': correct,
        'help': help,
        'date': date.toIso8601String(),
        'picks': picks.toList()
      };
  factory _Attempt.read(_Doc d) => _Attempt(_Question.read(d['item']),
      d['correct'], d['help'], d['seconds'], Set<int>.from(d['picks']),
      when: DateTime.parse(d['date']));
}

extension _Exercise on _StudentState {
  bool attemptInTrack(_Attempt a) =>
      !scoped ||
      (a.item.exam == 'Tous' || a.item.exam == study.exam) &&
          _findExercise(a.item.key) != null;

  void launch(String index) {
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
    final ex = _findExercise(s.exercise) ?? _bank.first;
    final attempts = s.attempts.where(attemptInTrack);
    final available = _bank.where((b) => b.exam == s.exam || b.exam == 'Tous');
    final list = available.where((b) {
      return matches('searchEx', '${b.subject} ${b.topic} ${b.text}') &&
          (s.value('level', 'Tous') == 'Tous' || b.level == s.value('level')) &&
          (s.value('skill', 'Toutes') == 'Toutes' ||
              s.value('skill') == b.subject) &&
          b.minutes <= int.parse(s.value('duration', '10')) &&
          (!s.flags.contains('unseen') ||
              !s.attempts.any((a) => a.item.key == b.key));
    }).toList();
    final offset = (int.tryParse(s.value('offset')) ?? 0)
        .clamp(0, list.isEmpty ? 0 : ((list.length - 1) ~/ 8) * 8);
    switch (id) {
      case 31:
        return [
          _StudyBanner('À toi de jouer',
              '${available.length} questions pour préparer le ${s.exam}.',
              eyebrow: 'ENTRAÎNEMENT'),
          field('searchEx', 'Rechercher une notion', live: true),
          Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [link(32), link(33), link(39), link(40)]),
          if (list.isEmpty)
            panel('Aucun choix disponible',
                'Change le niveau ou élargis les critères.'),
          if (list.isNotEmpty)
            Text(
                '${offset + 1}–${offset + 8 > list.length ? list.length : offset + 8} sur ${list.length} questions'),
          for (final b in list.skip(offset).take(8))
            tile(
                b.topic,
                '${b.subject} · ${b.level} · ${b.minutes} min\n${b.text}',
                () => launch(b.key)),
          Wrap(spacing: 8, children: [
            if (offset > 0)
              action('Précédent', () {
                s.values['offset'] = '${offset - 8}';
                scroll.jumpTo(0);
                refresh();
              }, secondary: true),
            if (offset + 8 < list.length)
              action('Suivant', () {
                s.values['offset'] = '${offset + 8}';
                scroll.jumpTo(0);
                refresh();
              })
          ]),
          if (matches('searchEx', 'Mathématiques Justifier un calcul') &&
              ('Toutes' == s.value('skill', 'Toutes') ||
                  s.value('skill') == 'Mathématiques') &&
              s.value('duration', '10') == '10' &&
              s.value('level', 'Tous') == 'Tous' &&
              !s.flags.contains('unseen'))
            tile('Justifier un calcul', 'Rédaction libre · 10 min',
                () => go(35)),
        ];
      case 32:
        return [
          choices(
              'skill', ['Toutes', ...available.map((b) => b.subject).toSet()],
              label: 'Discipline'),
          choices('duration', ['10', '5', '3'],
              label: 'Durée maximale des QCM en minutes'),
          check('unseen', 'Uniquement les questions inédites'),
          action('Appliquer · ${list.length} QCM', () => go(31)),
          action('Tout réinitialiser', () {
            for (final k in [
              'skill',
              'duration',
              'level',
              'searchEx',
              'offset'
            ]) {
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
          choices('level', ['Tous', ..._bank.map((b) => b.level).toSet()]),
          for (final b
              in available.where((b) => b.level == s.value('level')).take(2))
            panel(b.topic, b.text),
          link(31, 'Appliquer le niveau'),
        ];
      case 34:
        return [
          _Prompt(ex.topic, ex.text, detail: '${ex.minutes} min'),
          Text(ex.answers.length == 1
              ? 'Choisis une seule réponse.'
              : 'Sélectionne toutes les réponses correctes.'),
          for (final option in ex.options.asMap().entries)
            _Answer(option.key, option.value, s.picks.contains(option.key), () {
              if (!s.picks.remove(option.key)) {
                if (ex.answers.length == 1) s.picks.clear();
                s.picks.add(option.key);
              }
              refresh();
            }, multiple: ex.answers.length > 1),
          _Continue(
              'Vérifier',
              s.picks.isEmpty || s.started == null
                  ? null
                  : () {
                      final start = s.started;
                      if (start == null) return;
                      final correct = s.picks.length == ex.answers.length &&
                          s.picks.containsAll(ex.answers);
                      s.attempts.add(_Attempt(
                          ex,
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
            fold('Comparer ma rédaction',
                '2 h 30 min correspondent à 2,5 h. La vitesse moyenne vaut 120 km ÷ 2,5 h = 48 km/h. Vérifie la conversion, la formule et l’unité. Aucune copie envoyée ni note automatique.'),
          favorite(35),
          link(31),
        ];
      case 36:
        return [
          _Prompt(ex.topic, ex.text, detail: '${ex.minutes} min'),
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
        if (attempts.isEmpty)
          return [
            const Text('Commence par une question pour obtenir sa correction.'),
            link(31)
          ];
        final result = s.focus < s.attempts.length &&
                    s.focus >= 0 &&
                    attemptInTrack(s.attempts[s.focus])
                ? s.attempts[s.focus]
                : attempts.last,
            item = result.item;
        final next = available.toList();
        return [
          _StudyBanner(
              result.correct ? 'Bravo !' : 'À retravailler', result.summary,
              badge: result.correct ? 'success' : 'book',
              eyebrow: result.correct ? '+10 XP' : 'CORRECTION'),
          panel(item.text,
              'Réponse attendue · ${item.answers.map((i) => item.options[i]).join(', ')}\nTes choix · ${result.picks.map((i) => item.options[i]).join(', ')}'),
          for (final step in item.steps.asMap().entries)
            fold('Étape ${step.key + 1}', step.value, open: step.key == 0),
          if (_findExercise(item.key) != null)
            action('Réessayer', () => launch(item.key)),
          action(
              'Question suivante',
              () => launch(next[
                      (next.indexWhere((q) => q.key == item.key) + 1) %
                          next.length]
                  .key),
              secondary: true),
          link(38),
        ];
      case 38:
        final errors = attempts.where((a) => !a.correct);
        return [
          if (errors.isEmpty)
            const _StudyBanner('Pas d’erreur enregistrée.',
                'Les questions à revoir apparaîtront ici.',
                badge: 'success'),
          for (final a in errors)
            tile(a.item.topic, '${_date(a.date)} · Consulter la correction',
                () => solution(s.attempts.indexOf(a))),
          link(31),
        ];
      case 39:
        return dashboard();
      default:
        return [
          if (attempts.isEmpty) const Text('Aucune tentative enregistrée.'),
          for (final e in s.attempts
              .asMap()
              .entries
              .where((e) => attemptInTrack(e.value))
              .toList()
              .reversed)
            tile('Essai ${e.key + 1} · ${_date(e.value.date)}', e.value.summary,
                () => solution(e.key)),
          link(31),
        ];
    }
  }
}

/// Énoncé commun au diagnostic, aux exercices et au lecteur.
class _Prompt extends StatelessWidget {
  const _Prompt(this.label, this.question,
      {this.position = 0, this.total = 0, this.detail, this.lesson = false});
  final String label, question;
  final String? detail;
  final int position, total;
  final bool lesson;
  @override
  Widget build(BuildContext context) {
    final tone = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xffafaaff)
        : _indigo;
    return Card(
        margin: EdgeInsets.zero,
        child: Padding(
            padding: const EdgeInsets.all(19),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    CircleAvatar(
                        radius: 18,
                        backgroundColor: const Color(0xffebe9ff),
                        child: Icon(
                            lesson
                                ? Icons.menu_book_rounded
                                : Icons.psychology_alt_outlined,
                            color: _indigo,
                            size: 22)),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Text(label,
                            style: TextStyle(
                                color: tone,
                                fontWeight: FontWeight.bold,
                                fontSize: 14))),
                    if (detail != null)
                      Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Text(detail!,
                              style: TextStyle(
                                  fontWeight: FontWeight.w600, color: tone)))
                  ]),
                  if (total > 0) ...[
                    const SizedBox(height: 14),
                    TweenAnimationBuilder<double>(
                        duration: _motion(context, 260),
                        curve: Curves.easeOutCubic,
                        tween: Tween(begin: 0.0, end: position / total),
                        builder: (context, t, _) => LinearProgressIndicator(
                            value: t,
                            color: tone,
                            minHeight: 7,
                            backgroundColor: tone.withValues(alpha: .12),
                            borderRadius: BorderRadius.circular(6))),
                  ],
                  const SizedBox(height: 16),
                  TweenAnimationBuilder<double>(
                      key: ValueKey((position, question)),
                      duration: _motion(context, 240),
                      tween: Tween(begin: 0.0, end: 1.0),
                      curve: Curves.easeOut,
                      builder: (context, t, child) => Transform.translate(
                          offset: Offset(0, 5 * (1 - t)),
                          child: Opacity(opacity: .55 + .45 * t, child: child)),
                      child: Text(question,
                          style: TextStyle(
                              fontSize: lesson ? 17 : 19,
                              fontWeight:
                                  lesson ? FontWeight.w400 : FontWeight.w700,
                              height: lesson ? 1.55 : 1.34))),
                ])));
  }
}

class _Answer extends StatelessWidget {
  const _Answer(this.index, this.value, this.chosen, this.onTap,
      {this.multiple = false});
  final int index;
  final String value;
  final bool chosen, multiple;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final tone = dark ? const Color(0xffbab6ff) : _indigo;
    final shape = BorderRadius.circular(17);
    return Semantics(
        button: true,
        checked: chosen,
        inMutuallyExclusiveGroup: !multiple,
        child: AnimatedContainer(
            duration: _motion(context, 180),
            decoration: BoxDecoration(
                color: chosen
                    ? Color.alphaBlend(
                        tone.withValues(alpha: .13), theme.colorScheme.surface)
                    : theme.colorScheme.surface,
                borderRadius: shape,
                border: Border.all(
                    width: chosen ? 2 : 1,
                    color: chosen ? tone : theme.colorScheme.outlineVariant)),
            child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                    borderRadius: shape,
                    onTap: onTap,
                    child: Padding(
                        padding: EdgeInsets.symmetric(
                            vertical: chosen ? 11 : 12,
                            horizontal: chosen ? 13 : 14),
                        child: Row(children: [
                          ExcludeSemantics(
                              child: AnimatedContainer(
                                  duration: _motion(context, 180),
                                  width: 33,
                                  height: 33,
                                  decoration: BoxDecoration(
                                      color: chosen
                                          ? _indigo
                                          : const Color(0xffeeeffb),
                                      borderRadius: BorderRadius.circular(
                                          multiple ? 10 : 18)),
                                  alignment: Alignment.center,
                                  child: Text(String.fromCharCode(65 + index),
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: chosen
                                              ? Colors.white
                                              : _indigo)))),
                          const SizedBox(width: 13),
                          Expanded(
                              child: Text(value,
                                  style: TextStyle(
                                      fontWeight: chosen
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      height: 1.4,
                                      fontSize: 16))),
                          const SizedBox(width: 8),
                          AnimatedScale(
                              scale: chosen ? 1 : .85,
                              duration: _motion(context, 180),
                              curve: Curves.easeOutBack,
                              child: Icon(
                                  chosen
                                      ? Icons.check_circle_rounded
                                      : multiple
                                          ? Icons
                                              .check_box_outline_blank_rounded
                                          : Icons
                                              .radio_button_unchecked_rounded,
                                  color: chosen
                                      ? tone
                                      : theme.colorScheme.outline))
                        ]))))));
  }
}

class _Feedback extends StatelessWidget {
  const _Feedback(this.correct, this.text);
  final bool correct;
  final String text;
  @override
  Widget build(BuildContext context) {
    final color = correct ? _jade : const Color(0xff8d4c0d);
    return Semantics(
        liveRegion: true,
        child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: _motion(context, 280),
            curve: Curves.easeOutCubic,
            builder: (context, t, child) => Opacity(
                opacity: t,
                child: Transform.translate(
                    offset: Offset(0, 8 * (1 - t)), child: child)),
            child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: correct
                        ? const Color(0xffd9f7ed)
                        : const Color(0xffffedce),
                    borderRadius: BorderRadius.circular(15)),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                          correct
                              ? Icons.check_circle_rounded
                              : Icons.tips_and_updates_outlined,
                          color: color),
                      const SizedBox(width: 11),
                      Expanded(
                          child: Text(text,
                              style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: color,
                                  height: 1.45)))
                    ]))));
  }
}
