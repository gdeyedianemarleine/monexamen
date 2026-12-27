part of 'learning_live.dart';

class _Question {
  final _Doc row;
  final String key, prompt, answer, feedback;
  final List<String> options;
  final int points;

  /// Même règle de mélange que les séries d’entraînement.
  _Question shuffled() => _Question(
      row,
      key,
      prompt,
      answer,
      feedback,
      PracticeQuestion('', prompt, options, answer, feedback, '', points)
          .shuffled()
          .options,
      points);
  const _Question(this.row, this.key, this.prompt, this.answer, this.feedback,
      this.options, this.points);
  String get level => options.isEmpty
      ? 'Autonomie'
      : options.length == 2
          ? 'Découverte'
          : 'Consolidation';
  String get clue {
    for (final type in ['definition', 'summary', 'objective']) {
      final text = _extract(row, type);
      if (text.isNotEmpty) return text;
    }
    return _text(row['content']['skill']);
  }
}

List<_Question> _questions(List<_Doc> rows) {
  final result = <_Question>[];
  for (final row in rows) {
    for (final (i, b) in _blocks(row).indexed) {
      final data = b['data'];
      if (data is! Map || !['choice', 'boolean', 'gap'].contains(b['type']))
        continue;
      final prompt = _text(data['text']);
      if (prompt.isEmpty) continue;
      final raw = data['answer'];
      final options = <String>[];
      String solution;
      if (b['type'] == 'gap') {
        solution = _text(raw);
        if (solution.isEmpty) continue;
      } else {
        if (data['options'] is! List || raw is! int) continue;
        options.addAll((data['options'] as List).map(_text));
        if (options.length < 2 ||
            raw < 0 ||
            raw >= options.length ||
            options.contains('') ||
            options.toSet().length != options.length) continue;
        solution = options[raw];
      }
      final points = b['settings']?['points'];
      final key = jsonEncode([row['id'], row['version'], b['id'] ?? i]);
      result.add(_Question(row, key, prompt, solution, _text(data['feedback']),
          options, points is int && points > 0 && points <= 100 ? points : 1));
    }
  }
  return result;
}

extension _Drills on _LearningState {
  String get pins => '${scope}pins';
  String get attempts => '${scope}attempts';
  void start(Iterable<_Question> items) {
    update(() {
      round = [for (final q in items) q.shuffled()];
      position = 0;
      answer = null;
      hint = id == 36;
      report = null;
      outcomes.clear();
      input.clear();
    });
  }

  Widget pin(_Question q) {
    final marked = saved(pins).contains(q.key);
    return IconButton(
        tooltip: marked ? 'Retirer cet exercice' : 'Garder cet exercice',
        onPressed: () => toggle(pins, q.key),
        icon: Icon(marked ? Icons.star_rounded : Icons.star_border_rounded,
            color: _purple));
  }

  Future<void> finish() async {
    // Un double appui ne doit pas publier deux fois le même score.
    if (busy || report != null || round.isEmpty) return;
    final names = round.map((q) => _subject(q.row)).toSet();
    final score = round.fold<int>(
        0, (n, q) => n + (outcomes[q.key] == true ? q.points : 0));
    final total = round.fold<int>(0, (n, q) => n + q.points);
    final date = DateTime.now().toIso8601String().split('T').first;
    final label = names.length == 1
        ? names.first
        : 'Diagnostic · ${names.length} matières';
    final ok = await append(attempts, {
      'route': id,
      'subject': label,
      'date': date,
      'score': score,
      'total': total,
      'outcomes': Map<String, bool>.from(outcomes)
    });
    if (!current) return;
    update(() {
      report = ok
          ? 'Résultat conservé sur cet appareil.'
          : 'Résultat non enregistré.';
      position = round.length;
    });
    if (names.length == 1 && id != 10) {
      update(() => busy = true);
      try {
        await study.record('Exercices', names.first, score, total);
        update(() => report = 'Score ajouté à ta progression.');
      } catch (_) {
        update(() => report = '$report Synchronisation indisponible.');
      } finally {
        update(() => busy = false);
      }
    }
  }

  List<Widget> session() {
    if (report != null) {
      final missed = round.where((q) => outcomes[q.key] != true).toList();
      return [
        heading(
            '${round.length - missed.length} / ${round.length} réponses justes',
            report),
        if (missed.isEmpty)
          const Text('Bravo, toutes tes réponses sont justes.'),
        if (missed.isNotEmpty) ...[
          action('Reprendre mes erreurs', () => start(missed),
              primary: true, icon: Icons.replay),
          for (final row in missed.map((q) => q.row).toSet())
            tile(_title(row), 'Réviser · ${_subject(row)}', () => read(row)),
        ],
        action('Terminer', () => start([]), icon: Icons.done),
        link(id == 29 ? 30 : 40),
      ];
    }
    final q = round[position];
    final checked = answer != null;
    final correct = outcomes[q.key] == true;
    void check(String value) {
      if (value.trim().isEmpty || checked) return;
      update(() {
        answer = value.trim();
        outcomes[q.key] = q.options.isEmpty
            ? acceptsAnswer(answer, q.answer,
                subject: _subject(q.row), question: q.prompt)
            : answer == q.answer;
      }, top: false);
    }

    return [
      LeaveGuard(
          active: true,
          message: 'Tes réponses à cette série seront perdues.',
          child: heading(_title(q.row),
              '${_subject(q.row)} · Question ${position + 1} / ${round.length} · ${q.points} pt')),
      TweenAnimationBuilder<double>(
          tween: Tween(
              begin: 0, end: (position + (checked ? 1 : 0)) / round.length),
          duration: Duration(
              milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 350),
          builder: (_, v, __) => LinearProgressIndicator(value: v)),
      Row(children: [
        Expanded(
            child:
                Text(q.prompt, style: Theme.of(context).textTheme.titleLarge)),
        pin(q)
      ]),
      if (!checked) ...[
        if (q.options.isEmpty) ...[
          TextField(
              controller: input,
              decoration: const InputDecoration(labelText: 'Ta réponse'),
              maxLength: 500,
              onSubmitted: check),
          action('Vérifier', () => check(input.text), primary: true),
        ] else
          for (final option in q.options)
            OutlinedButton(onPressed: () => check(option), child: Text(option)),
        if (q.clue.isNotEmpty) ...[
          action(hint ? 'Masquer l’indice' : 'Voir un indice',
              () => update(() => hint = !hint, top: false),
              icon: Icons.lightbulb_outline),
          if (hint) Text(q.clue),
        ]
      ] else ...[
        Semantics(
            liveRegion: true,
            child: Reveal(
                child: Card(
                    child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text([
                          correct ? 'Bonne réponse !' : 'À revoir',
                          if (!correct) 'Ta réponse · $answer',
                          'Réponse attendue · ${q.answer}',
                          if (q.options.isEmpty &&
                              checkAnswer(answer, q.answer) ==
                                  AnswerCheck.accent)
                            correct
                                ? 'Réponse acceptée, mais attention aux accents.'
                                : 'Tu y es presque : attention aux accents, ils comptent dans cette matière.',
                          if (q.feedback.isNotEmpty) q.feedback,
                          if (!correct) _extract(q.row, 'remedy')
                        ].join('\n\n')))))),
        if (position + 1 == round.length)
          action('Voir mon résultat', finish, primary: true)
        else
          action(
              'Question suivante',
              () => update(() {
                    position++;
                    answer = null;
                    hint = id == 36;
                    input.clear();
                  }),
              primary: true),
      ],
    ];
  }

  List<Widget> exercises() {
    final logs = records(attempts).toList();
    if (id == 30 || id == 40) {
      final history = logs.where((r) => id == 40 || r['route'] == 29);
      final remote = study.results
          .where((r) => r['exam'] == study.exam && r['series'] == study.series);
      return [
        heading(id == 30 ? 'Mes quiz' : 'Mes entraînements',
            'Les 60 dernières tentatives locales de ce parcours.'),
        if (history.isEmpty)
          const Text('Aucune tentative enregistrée sur cet appareil.'),
        for (final r in history)
          tile(_text(r['subject']),
              "${r['date']} · ${r['score']} / ${r['total']} pts", null,
              icon: Icons.checklist),
        link(id == 30 ? 29 : 38),
        if (id == 40 && remote.isNotEmpty) ...[
          const Divider(),
          const Text(
              'Activités synchronisées · peuvent aussi figurer ci-dessus'),
          for (final r in remote)
            tile(_text(r['subject']), "${r['kind']} · ${scoreLabel(r)} pts",
                null),
        ]
      ];
    }
    if (id == 10) {
      final names = <String>{};
      final test = bank.where((q) => names.add(_subject(q.row))).toList();
      return [
        heading('Où en es-tu ?',
            'Une question par matière disponible pour choisir quoi réviser. Ce repérage est indicatif.'),
        if (test.isEmpty)
          const Text('Aucune question disponible pour ce parcours.')
        else ...[
          action(
              'Démarrer · ${test.length} question${test.length > 1 ? 's' : ''}',
              () => start(test),
              primary: true),
          for (final q in test)
            tile(_subject(q.row), _title(q.row), null,
                icon: Icons.check_circle_outline),
        ],
        link(40)
      ];
    }
    final latest = <String, bool>{};
    if (id == 38) {
      for (final log in logs) {
        final pairs = log['outcomes'];
        if (pairs is Map) {
          for (final entry in pairs.entries) {
            if (entry.key is String && entry.value is bool)
              latest.putIfAbsent(entry.key, () => entry.value);
          }
        }
      }
    }
    final marked = saved(pins);
    final items = bank.where((q) {
      if (subject.isNotEmpty && _subject(q.row) != subject) return false;
      if (!matches('${q.prompt} ${_title(q.row)} ${_subject(q.row)}'))
        return false;
      if (format.isNotEmpty && q.level != format) return false;
      return switch (id) {
        34 => q.options.isNotEmpty,
        35 => q.options.isEmpty,
        36 => q.clue.isNotEmpty,
        38 => latest[q.key] == false,
        39 => marked.contains(q.key),
        _ => true,
      };
    }).toList();
    return [
      heading(
          titles[id - 1],
          switch (id) {
            33 =>
              'Repères par format : deux choix, plusieurs choix ou saisie sans proposition.',
            38 =>
              'La dernière réponse enregistrée à chaque question détermine les erreurs à revoir.',
            39 => 'Ajoute une étoile pour retrouver un exercice ici.',
            35 =>
              'Saisis la réponse attendue. Majuscules et espaces superflus sont ignorés ; les accents comptent en langues.',
            37 =>
              'Déplie une question pour retrouver sa réponse et son explication.',
            _ => 'Questions issues des leçons de ton parcours.',
          }),
      search('Question ou chapitre'),
      subjects(bank.map((q) => _subject(q.row))),
      if ([31, 32, 33].contains(id))
        Wrap(spacing: 6, children: [
          for (final level in ['', 'Découverte', 'Consolidation', 'Autonomie'])
            ChoiceChip(
                selected: format == level,
                label: Text(level.isEmpty ? 'Tous' : level),
                onSelected: (_) => update(() {
                      format = level;
                      page = 0;
                    })),
        ]),
      if (items.isNotEmpty && id != 37)
        action(
            'Lancer une série · ${items.take(10).length} question${items.length > 1 ? 's' : ''}',
            () => start((List.of(items)..shuffle()).take(10)),
            primary: true,
            icon: Icons.play_arrow_rounded),
      ...paginate(items, (q) {
        if (id == 37)
          return Card(
              child: ExpansionTile(
                  key: ValueKey(q.key),
                  title: Text(q.prompt),
                  subtitle: Text(_title(q.row)),
                  childrenPadding: const EdgeInsets.all(16),
                  children: [
                SelectableText('${q.answer}\n${q.feedback}'),
                action('Réviser ce cours', () => read(q.row))
              ]));
        return tile(
            q.prompt, '${_subject(q.row)} · ${q.level}', () => start([q]),
            end: pin(q), icon: Icons.quiz_outlined);
      },
          id == 38
              ? 'Aucune erreur à revoir pour cette sélection.'
              : 'Aucune question pour cette sélection.'),
      if (id == 31)
        Wrap(spacing: 6, children: [
          for (final to in [32, 33, 34, 35, 36, 37, 38, 39, 40]) link(to)
        ]),
    ];
  }
}
