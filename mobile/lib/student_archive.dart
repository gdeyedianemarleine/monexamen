part of 'student.dart';

class _Exam {
  final String label;
  final List<String> answers;
  final List<int> expected;
  final int seconds;
  _Doc get json => {
        'label': label,
        'answers': answers,
        'expected': expected,
        'seconds': seconds
      };
  factory _Exam.read(_Doc d) => _Exam(
      d['label'],
      List<String>.from(d['answers']),
      List<int>.from(d['expected']),
      d['seconds']);
  int get grade => [
        for (var i = 0; i < 2; i++)
          int.tryParse(answers[i]) == expected[i] ? 10 : 0
      ].reduce((a, b) => a + b);
  _Exam(this.label, this.answers, this.expected, this.seconds);
}

extension _Archive on _StudentState {
  String get archiveLabel =>
      '${s.exam}:${s.value('archiveYear', '2025')}:${s.exam == 'BAC' ? s.value('archiveSeries', 'A1') : ''}';
  List<Widget> archive() {
    if (live) return paperBrowser();
    if (id <= 46) {
      return [
        Wrap(spacing: 8, children: [
          ChoiceChip(
              label: const Text('Annales'),
              selected: !localPapers,
              onSelected: (_) async {
                if (_papers == null) await preloadStudentPapers();
                localPapers = false;
                refresh(save: false);
              }),
          ChoiceChip(
              label: const Text('Exercices locaux'),
              selected: localPapers,
              onSelected: (_) {
                localPapers = true;
                if (id == 45) s.record(45);
                refresh(save: false);
              })
        ]),
        if (localPapers) ...[
          const Text(
              'Entraînement original · Sessions fictives, sans valeur officielle.'),
          ...localArchive(),
        ] else
          ...paperBrowser()
      ];
    }
    return localArchive();
  }

  List<Widget> localArchive() {
    final year = s.value('archiveYear', '2025');
    final series =
        s.exam == 'BEPC' ? 'BEPC' : 'BAC ${s.value('archiveSeries', 'A1')}';
    final label = '$series · $year · Mathématiques';
    final n = year == '2025' ? 4 : 5;
    final total = n * 150;
    final question =
        'Au marché, $n cahiers identiques coûtent $total F CFA. Le prix unitaire reste constant.\n\n1. Quel est le prix d’un cahier ?\n2. Quel est le prix de ${n + 3} cahiers ?';
    final method = [
      'Divise le prix du lot par sa quantité. $total ÷ $n = 150 F CFA.',
      'Multiplie le prix unitaire par la nouvelle quantité. 150 × ${n + 3} = ${150 * (n + 3)} F CFA.'
    ];
    final runs = s.exams.where((e) => e.label == label).toList();
    const attribution =
        'Exercice original de révision · session fictive, aucun sujet officiel. Copie locale permise.';
    switch (id) {
      case 41:
        return [
          panel('Sessions d’entraînement', attribution,
              icon: Icons.history_edu_outlined),
          field('archives', 'Année, matière ou série', live: true),
          choices('archiveYear', ['2025', '2024'], label: 'Année simulée'),
          if (matches('archives', label))
            tile(label, 'Proportionnalité · 10 min', () => go(45))
          else
            const Text('Aucun résultat pour cette session.'),
          link(42),
          link(7, 'Changer d’examen'),
        ];
      case 42:
        return [
          for (final y in ['2025', '2024', '2023'])
            tile(
                y,
                y == '2023' ? 'Session vide' : '1 exercice original',
                y == '2023'
                    ? null
                    : () {
                        s.values['archiveYear'] = y;
                        go(s.exam == 'BEPC' ? 44 : 43);
                      }),
        ];
      case 43:
        return [
          if (s.exam == 'BEPC')
            link(44, 'BEPC · sans série')
          else
            for (final v in scoped ? [study.series] : _series)
              tile('Série $v', '1 exercice transversal de révision · $year',
                  () {
                s.values['archiveSeries'] = v;
                go(44);
              }),
        ];
      case 44:
        return [
          field('archiveSubject', 'Rechercher une discipline', live: true),
          if (matches('archiveSubject', 'Mathématiques'))
            tile('Mathématiques', '$series · $year · 1 exercice', () => go(45))
          else
            const Text('Aucun exercice disponible pour cette recherche.'),
          link(42),
        ];
      case 45:
        return [
          panel(label, question),
          const Text(attribution),
          const Text('Durée conseillée · 10 minutes.'),
          action('Composer librement', () => go(49)),
          link(46),
          link(47),
          link(48),
          favorite(45),
        ];
      case 46:
        return [
          panel('Corrigé proposé · v1',
              'MISSION BEPC & BAC · $label\n$attribution'),
          fold('Énoncé', question),
          for (final e in method.asMap().entries)
            fold('Méthode ${e.key + 1}', e.value, open: true),
          link(47),
          link(45),
        ];
      case 47:
        return [
          panel('Total · 20 points',
              'Barème d’entraînement. Réponse numérique exacte en F CFA, sans unité.'),
          for (var i = 1; i <= 2; i++)
            fold('Question $i · 10 points', method[i - 1]),
          link(46),
        ];
      case 48:
        final pack =
            '$label\n$attribution\n$question\n\nCorrigé proposé\n${method.join('\n')}';
        return [
          panel('Copie texte · ${utf8.encode(pack).length} octets',
              'Sujet et corrigé de la session $year. Remplace la copie d’entraînement précédente.'),
          action('Enregistrer sur cet appareil', () async {
            try {
              final prefs = await SharedPreferences.getInstance();
              if (await prefs.setString(s.archiveKey, pack)) {
                s.values['offline'] = pack;
                if (mounted) go(20);
                return;
              }
            } catch (_) {}
            if (mounted) notice('Enregistrement impossible sur cet appareil.');
          }),
          link(45, 'Annuler'),
        ];
      case 49:
        final elapsed = DateTime.now()
            .difference(s.clocks[archiveLabel] ?? DateTime.now())
            .inSeconds;
        return [
          panel(label, question),
          const Text(attribution),
          check('hideClock', 'Masquer le chronomètre'),
          if (!s.flags.contains('hideClock'))
            Text('Temps écoulé · ${elapsed ~/ 60} min ${elapsed % 60} s'),
          for (final i in [1, 2])
            field('answer$label$i', 'Réponse $i en F CFA, chiffres seuls',
                number: true),
          action('Rendre ma copie', () {
            if (s.clocks[archiveLabel] == null) return;
            final answers = [
              for (final i in [1, 2]) s.value('answer$label$i').trim()
            ];
            if (answers.any((a) => !RegExp(r'^[0-9]{1,16}$').hasMatch(a)))
              return notice('Remplis les deux réponses en chiffres.');
            s.exams.add(_Exam(label, answers, [150, 150 * (n + 3)], elapsed));
            s.clocks.remove(archiveLabel);
            for (final i in [1, 2]) {
              s.values.remove('answer$label$i');
            }
            go(50);
          }),
          link(45, 'Garder le brouillon'),
        ];
      default:
        return [
          panel('Bilan · $label', 'Entraînement personnel hors classement.'),
          if (runs.isEmpty)
            const Text('Aucune copie remise pour cette session.'),
          for (final run in runs.reversed)
            fold(
                '${run.grade}/20 · ${run.seconds} s',
                [
                  for (int i = 0; i < 2; i++)
                    'Q${i + 1} · ${run.answers[i]} F CFA · ${int.tryParse(run.answers[i]) == run.expected[i] ? 10 : 0}/10'
                ].join('\n'),
                open: run == runs.last),
          link(46),
          link(49, 'Nouvel essai'),
        ];
    }
  }
}
