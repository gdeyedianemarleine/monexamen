part of 'tools.dart';

const _items = [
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
  int current = 0;
  DateTime? deadline;
  bool enrolled = false;
  String receipt = '', lastSaved = '';
  final answers = List.filled(_items.length, '');
  final flags = List.filled(_items.length, false);
  bool loaded = false;
  String ticket = '';
  static const key = 'mission.demo.exam.v1';
  int get left =>
      math.max(0, deadline?.difference(DateTime.now()).inSeconds ?? 900);
  bool get done => receipt.isNotEmpty;
  bool get active => deadline != null && !done;
  int get grade =>
      [
        for (int i = 0; i < answers.length; i++)
          if (_number(answers[i]) == _items[i].$2) i
      ].length *
      4;
  int get blanks => answers.where((v) => v.trim().isEmpty).length;
  void seal() {
    if (deadline != null && !done)
      receipt = 'LOCAL-${deadline!.millisecondsSinceEpoch}';
  }

  Future<void> load() async {
    if (loaded) return;
    final raw = (await SharedPreferences.getInstance()).getString(key);
    if (raw != null) {
      final data = jsonDecode(raw);
      deadline = DateTime.tryParse(data['deadline'] ?? '');
      enrolled = data['enrolled'];
      receipt = data['receipt'];
      current = data['current'];
      answers.setAll(0, List<String>.from(data['answers']));
      flags.setAll(0, List<bool>.from(data['flags']));
      ticket = data['ticket'];
    }
    loaded = true;
  }

  Future<void> save() async {
    final raw = jsonEncode({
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
    final q = _items[i];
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
              '15 minutes pour 5 réponses numériques. Ouvre ta session pour découvrir le sujet.',
              'Les cinq questions et tes drapeaux apparaîtront au démarrage de l’épreuve.',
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
          progress((5 - e.blanks) / 5),
          text('${5 - e.blanks} / 5 réponses'),
          link(e.active ? 65 : 61)
        ])
      ];
    switch (id) {
      case 61:
        final filter = getValue('examFilter', 'Toutes');
        return [
          choices('examFilter', ['Toutes', 'Ouvertes', 'Closes']),
          if (filter != 'Closes')
            card([
              title('Mathématiques • BEPC'),
              text('15 minutes · 5 questions · entraînement libre'),
              if (e.done)
                link(68)
              else if (e.active)
                link(65)
              else
                link(63, e.enrolled ? 'Ma convocation' : 'M’inscrire')
            ]),
          if (filter != 'Ouvertes')
            card([
              title('Physique-Chimie • BAC'),
              text('Clôturée · 45 minutes'),
              button('Inscriptions closes', null)
            ]),
          link(62)
        ];
      case 62:
        return [
          card([
            title('${_date(DateTime.now().toUtc())} · Abidjan'),
            text('Mathématiques • séance libre dès maintenant.'),
            toggle('reminder', 'Marquer dans mon agenda local'),
            toggle('collision', 'Prévoir une révision sur le même créneau'),
            if (flag('collision'))
              text('Attention, cette révision chevauche l’épreuve.'),
            link(63)
          ])
        ];
      case 63:
        return [
          card([
            title('Mathématiques · BEPC'),
            text('Profil local • candidat 01 · durée 15 minutes'),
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
                '15 minutes • réponses numériques. Papier et crayon autorisés. La copie est automatiquement figée à l’échéance.'),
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
            progress((_items.length - e.blanks) / _items.length),
            title('Question ${i + 1} sur ${_items.length}'),
            AnimatedSwitcher(
                duration: motion(120),
                child: Text(q.$1,
                    key: ValueKey(i), style: const TextStyle(fontSize: 18))),
            input('answer$i', 'Nombre sans unité', initial: e.answers[i],
                onChange: (v) {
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
              if (i + 1 < _items.length)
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
            for (int j = 0; j < _items.length; j++)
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
            title('Mathématiques • entraînement'),
            big('${e.grade} / 20'),
            progress(e.grade / 20),
            text('Reçu ${e.receipt} • hors classement'),
            link(69),
            link(71, 'Voir le classement fictif')
          ])
        ];
      case 69:
        return [
          for (int j = 0; j < _items.length; j++)
            card([
              title(
                  'Question ${j + 1} · ${_number(e.answers[j]) == _items[j].$2 ? 4 : 0} / 4'),
              text(_items[j].$1),
              text('Ta réponse • ${e.answers[j].isEmpty ? "—" : e.answers[j]}'),
              text('4 points pour le résultat exact. ${_items[j].$3}'),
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
              choices('contest', [for (int j = 1; j <= 5; j++) 'Q$j']),
              input('reason', 'Motif', lines: 3),
              input('proof', 'Précisions sur la preuve'),
              button('Créer une demande locale', () {
                if (getValue('reason').trim().isEmpty) {
                  report('Indiquez le motif.');
                  return;
                }
                e.ticket =
                    'R-${e.receipt} · ${getValue("contest", "Q1")} · ${getValue("reason")} · ${getValue("proof")}';
                writeExam();
              }, primary: true)
            ]
          ])
        ];
    }
  }
}
