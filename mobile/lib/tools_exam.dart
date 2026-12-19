part of 'tools.dart';

const _starter = [
  (
    'Trois mangues valent 600 F CFA. Quel est le prix d’une mangue en F CFA ?',
    200.0,
    '600 ÷ 3 = 200'
  ),
  (
    'Une mangue vaut 200 F CFA. Combien coûtent cinq mangues ?',
    1000.0,
    '200 × 5 = 1 000'
  ),
  ('Résous 3x + 6 = 18.', 4.0, 'x = (18 − 6) ÷ 3 = 4'),
  ('Quel est le carré de 12 ?', 144.0, '12 × 12 = 144'),
  ('Quelle est la moyenne de 10, 12 et 17 ?', 13.0, '(10 + 12 + 17) ÷ 3 = 13'),
];

class _Exam {
  _Exam(this.key);
  final String key;
  final records = <_Doc>[];
  String paper = 'Mathématiques • BEPC • Calcul';
  DateTime? plan;
  List<(String, String, String)> items = [
    for (final q in _starter) (q.$1, _format(q.$2), q.$3)
  ];
  void select(String name, List<(String, String, String)> content) {
    if (active || content.isEmpty) return;
    current = 0;
    paper = name;
    items = content;
    enrolled = false;
    deadline = null;
    receipt = '';
    ticket = '';
    answers = List.filled(items.length, '');
    flags = List.filled(items.length, false);
  }

  bool correct(int i) {
    final expected = items[i].$2;
    if (_number(expected) != null)
      return _number(answers[i]) == _number(expected);
    return answers[i].trim().toLowerCase() == expected.trim().toLowerCase();
  }

  int current = 0;
  DateTime? deadline;
  bool enrolled = false;
  String receipt = '', lastSaved = '';
  List<String> answers = List.filled(_starter.length, '');
  List<bool> flags = List.filled(_starter.length, false);
  bool loaded = false;
  String ticket = '';

  int get left =>
      math.max(0, deadline?.difference(DateTime.now()).inSeconds ?? 900);
  bool get done => receipt.isNotEmpty;
  bool get active => deadline != null && !done;
  double get grade =>
      [
        for (int i = 0; i < answers.length; i++)
          if (correct(i)) i
      ].length *
      20 /
      items.length;
  int get blanks => answers.where((v) => v.trim().isEmpty).length;
  void seal() {
    if (deadline == null || done) return;
    receipt = 'LOCAL-${deadline!.microsecondsSinceEpoch}';
    records.add({
      'paper': paper,
      'grade': grade,
      'date': DateTime.now().toUtc().toIso8601String(),
      'receipt': receipt,
      'questions': [for (final q in items) q.$1],
      'answers': List.of(answers),
      'ticket': ''
    });
  }

  Future<void> load() async {
    if (loaded) return;
    final raw = (await SharedPreferences.getInstance()).getString(key);
    if (raw != null) {
      final data = jsonDecode(raw);
      paper = data['paper'];
      items = [
        for (final q in data['items'])
          (q[0] as String, q[1] as String, q[2] as String)
      ];
      records.clear();
      records.addAll(List<_Doc>.from(data['records']));
      plan = DateTime.tryParse(data['plan'] ?? '');
      deadline = DateTime.tryParse(data['deadline'] ?? '');
      enrolled = data['enrolled'];
      receipt = data['receipt'];
      current = data['current'];
      answers = List<String>.from(data['answers']);
      flags = List<bool>.from(data['flags']);
      ticket = data['ticket'];
    }
    loaded = true;
  }

  Future<void> save() async {
    final raw = jsonEncode({
      'paper': paper,
      'plan': plan?.toIso8601String(),
      'records': records,
      'items': [
        for (final q in items) [q.$1, q.$2, q.$3]
      ],
      'enrolled': enrolled,
      'deadline': deadline?.toIso8601String(),
      'receipt': receipt,
      'current': current,
      'answers': answers,
      'flags': flags,
      'ticket': ticket
    });
    final ok =
        await (await SharedPreferences.getInstance()).setString(key, raw);
    lastSaved = ok
        ? DateTime.now().toUtc().toString().substring(11, 19)
        : 'mémoire seule';
  }
}

extension _ExamPages on _Panel {
  _Exam get exam => s.exam;
  void writeExam() {
    update();
    exam.save().then((_) {
      update();
    }).catchError((Object e) {
      report('Copie en mémoire seule.');
    });
  }

  Future<void> initExam() async {
    try {
      await exam.load();
    } catch (_) {
      exam.loaded = true;
      notice = 'Stockage indisponible. Copie en mémoire seule.';
    }
    if (!mounted) return;
    if (exam.active && exam.left == 0) {
      exam.seal();
      writeExam();
    }
    if (exam.active && id >= 65 && id <= 67) {
      timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!exam.active) {
          t.cancel();
          return;
        }
        if (exam.left == 0) {
          exam.seal();
          writeExam();
          t.cancel();
        } else {
          update();
        }
      });
    }
    update();
  }

  List<Widget> examPages() {
    final e = exam;
    final i = e.current;
    final q = e.items[i];
    final time =
        '${e.left ~/ 60} min ${(e.left % 60).toString().padLeft(2, "0")} s';
    if (!e.loaded) return [text('Restauration de la session…')];
    if (id >= 65 && id <= 67 && !e.active)
      return [
        card([
          if (e.done) ...[
            title('Copie remise'),
            text(e.receipt),
            link(68)
          ] else ...[
            title([
              'Avant de composer',
              'Navigation verrouillée',
              'Remise indisponible'
            ][id - 65]),
            text([
              '15 minutes pour des réponses courtes. Ouvre ta session pour découvrir le sujet.',
              'Les questions et tes drapeaux apparaîtront au démarrage de l’épreuve.',
              'Aucune copie en cours. Avant de la remettre, tu pourras vérifier les questions sans réponse.'
            ][id - 65]),
            progress(0),
            link(64)
          ]
        ])
      ];
    if (id >= 68 && !e.done)
      return [
        card([
          title([
            'Note en attente',
            'Corrigé verrouillé',
            'Pas de copie à contester'
          ][id - 68]),
          text([
            'La note sur 20 apparaît après remise de ta copie. Cette session personnelle reste hors classement.',
            'Après la remise, compare tes réponses à la méthode attendue, question par question.',
            'Une fois la copie remise, choisis une question dans le corrigé et détaille ta demande.'
          ][id - 68]),
          progress((e.items.length - e.blanks) / e.items.length),
          text('${e.items.length - e.blanks} / ${e.items.length} réponses'),
          link(e.active ? 65 : 61)
        ])
      ];
    switch (id) {
      case 61:
        final level = getValue('examLevel', 'BEPC');
        final subject = getValue('examSubject', 'Mathématiques');
        final docs = (_books ?? <_Doc>[])
            .where((b) => b['subject'] == subject && b['level'] == level);
        final paper = <(String, String, String)>[];
        for (final doc in docs) {
          for (final block in doc['blocks']) {
            final b = block['data'];
            final options = b['options'] as List?;
            if (options != null) {
              final lines = [
                for (int j = 0; j < options.length; j++)
                  '${j + 1}. ${options[j]}'
              ];
              paper.add((
                '${b["text"]}\n${lines.join("\n")}\nÉcris le numéro de la bonne réponse.',
                '${b["answer"] + 1}',
                '${options[b["answer"]]} · ${b["feedback"]}'
              ));
            } else if (block['type'] == 'gap') {
              paper.add((
                b['text'] as String,
                b['answer'] as String,
                b['feedback'] as String
              ));
            }
          }
        }
        void select(String label, List<(String, String, String)> list) {
          if (e.active) return;
          e.select(label, list);
          for (final f in ['conditions', 'rule', 'finalExam']) {
            s.flags[f] = false;
          }
          s.values.removeWhere((k, _) =>
              k.startsWith('answer') ||
              ['reason', 'proof', 'contest'].contains(k));
          writeExam();
          go(63);
        }
        return [
          card([
            title(e.paper),
            text('15 minutes · ${e.items.length} questions'),
            if (e.done)
              link(68)
            else if (e.active)
              link(65)
            else
              link(63, e.enrolled ? 'Ma convocation' : 'M’inscrire'),
            link(62)
          ]),
          if (!e.active)
            card([
              title('Composer une nouvelle épreuve'),
              text('Les notes précédentes sont conservées.'),
              choices('examLevel', ['BEPC', 'BAC']),
              choices('examSubject', _subjects),
              if (paper.isNotEmpty)
                button('Choisir $subject · ${paper.length} questions',
                    () => select('$subject • $level', paper),
                    primary: true)
              else
                text('Aucune question disponible pour cette combinaison.'),
              button(
                  'Calcul numérique • 5 questions',
                  () => select('Mathématiques • BEPC • Calcul',
                      [for (final q in _starter) (q.$1, _format(q.$2), q.$3)]))
            ]),
          link(71, 'Historique des notes')
        ];
      case 62:
        return [
          card([
            title(e.paper),
            text('Choisir un créneau de 15 minutes, heure d’Abidjan.'),
            if (e.plan != null)
              text(
                  '${_date(e.plan!)} · ${e.plan!.toString().substring(11, 16)} UTC'),
            button('Planifier', () async {
              final now = DateTime.now().toUtc();
              final date = await showDatePicker(
                  context: context,
                  firstDate: now,
                  lastDate: now.add(const Duration(days: 365)));
              if (date == null || !mounted) return;
              final time = await showTimePicker(
                  context: context, initialTime: TimeOfDay.fromDateTime(now));
              if (time == null || !mounted) return;
              final slot = DateTime.utc(
                  date.year, date.month, date.day, time.hour, time.minute);
              if (slot.isBefore(DateTime.now().toUtc())) {
                report('Choisis un créneau à venir.');
                return;
              }
              if (e.plan != null &&
                  slot.difference(e.plan!).inMinutes.abs() < 15) {
                report('Chevauchement avec ton créneau réservé.');
                return;
              }
              e.plan = slot;
              writeExam();
              report('Créneau enregistré sur cet appareil.');
            }),
            if (e.plan != null)
              button('Annuler le créneau', () {
                e.plan = null;
                writeExam();
              }),
            link(63)
          ])
        ];
      case 63:
        return [
          card([
            title(e.paper),
            text('Profil local · durée 15 minutes'),
            if (e.enrolled) ...[
              big('Convocation M-01'),
              link(64)
            ] else ...[
              toggle('conditions',
                  'J’accepte les conditions de l’entraînement local.'),
              button(
                  'Confirmer mon inscription',
                  flag('conditions')
                      ? () {
                          e.enrolled = true;
                          writeExam();
                        }
                      : null,
                  primary: true)
            ]
          ])
        ];
      case 64:
        return [
          card([
            title('Avant de commencer'),
            text(
                '15 minutes • réponses courtes. Papier et crayon autorisés. La copie est automatiquement figée à l’échéance.'),
            if (!e.enrolled)
              link(63)
            else if (e.done)
              link(68)
            else if (e.active)
              link(65)
            else ...[
              button('Tester le stockage local', () async {
                try {
                  await e.save();
                  report('Dernière écriture • ${e.lastSaved}');
                } catch (_) {
                  report('Stockage indisponible.');
                }
              }),
              toggle('rule', 'J’ai lu le règlement.'),
              button(
                  'Démarrer le chronomètre',
                  flag('rule')
                      ? () {
                          e.deadline ??= DateTime.now()
                              .toUtc()
                              .add(const Duration(minutes: 15));
                          writeExam();
                          go(65);
                        }
                      : null,
                  primary: true)
            ]
          ])
        ];
      case 65:
        return [
          card([
            big(time),
            progress((e.items.length - e.blanks) / e.items.length),
            title('Question ${i + 1} sur ${e.items.length}'),
            AnimatedSwitcher(
                duration: motion(120),
                child: Text(q.$1,
                    key: ValueKey(i), style: const TextStyle(fontSize: 18))),
            input('answer$i', 'Réponse', initial: e.answers[i], onChange: (v) {
              if (e.left > 0 && !e.done) {
                e.answers[i] = v;
                writeExam();
              }
            }),
            text(
                'Sauvegarde locale • ${e.lastSaved.isEmpty ? "aucune" : e.lastSaved}'),
            row([
              button(e.flags[i] ? 'Enlever le drapeau' : 'À revoir', () {
                e.flags[i] = !e.flags[i];
                writeExam();
              }),
              if (i > 0)
                button('Précédente', () {
                  e.current--;
                  writeExam();
                }),
              if (i + 1 < e.items.length)
                button('Suivante', () {
                  e.current++;
                  writeExam();
                }, primary: true)
            ]),
            row([link(66), link(67)])
          ])
        ];
      case 66:
        return [
          card([
            title('Temps restant · $time'),
            text('Les réponses restent locales tant que la copie est ouverte.'),
            for (int j = 0; j < e.items.length; j++)
              button(
                  'Q${j + 1} · ${e.answers[j].trim().isEmpty ? "Vide" : "Réponse locale"}${e.flags[j] ? " • À revoir" : ""}',
                  () {
                e.current = j;
                writeExam();
                go(65);
              }),
            link(67)
          ])
        ];
      case 67:
        return [
          card([
            title('Dernière vérification'),
            big('${e.blanks} sans réponse'),
            text('Temps restant • $time'),
            link(65, 'Revenir à la copie'),
            toggle('finalExam', 'Je confirme la remise définitive.'),
            button(
                'Remettre ma copie',
                flag('finalExam')
                    ? () {
                        e.seal();
                        writeExam();
                        go(68);
                      }
                    : null,
                primary: true)
          ])
        ];
      case 68:
        return [
          card([
            title(e.paper),
            big('${_format(e.grade)} / 20'),
            progress(e.grade / 20),
            text('Reçu ${e.receipt} • hors classement'),
            link(69),
            link(71, 'Voir mes résultats'),
            link(61, 'Recommencer')
          ])
        ];
      case 69:
        return [
          for (int j = 0; j < e.items.length; j++)
            card([
              title(
                  'Question ${j + 1} · ${e.correct(j) ? "Correct" : "À revoir"}'),
              text(e.items[j].$1),
              text('Ta réponse • ${e.answers[j].isEmpty ? "—" : e.answers[j]}'),
              text(
                  'Réponse attendue • ${e.items[j].$2}. ${e.items[j].$3} · ${_format(20 / e.items.length)} points.'),
              button('Contester', () {
                put('contest', 'Q${j + 1}');
                go(70);
              })
            ])
        ];
      default:
        return [
          card([
            title('Demande de réexamen'),
            if (e.ticket.isNotEmpty)
              text('${e.ticket} • demande locale non transmise')
            else ...[
              choices(
                  'contest', [for (int j = 1; j <= e.items.length; j++) 'Q$j']),
              input('reason', 'Motif', lines: 3),
              input('proof', 'Précisions sur la preuve'),
              button('Créer une demande locale', () {
                if (getValue('reason').trim().isEmpty) {
                  report('Indiquez le motif.');
                  return;
                }
                e.ticket =
                    'R-${e.receipt} · ${getValue("contest", "Q1")} · ${getValue("reason")} · ${getValue("proof")}';
                if (e.records.isNotEmpty) e.records.last['ticket'] = e.ticket;
                writeExam();
              }, primary: true)
            ]
          ])
        ];
    }
  }
}
