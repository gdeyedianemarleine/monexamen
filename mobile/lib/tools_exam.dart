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
  _Exam(this.key, {this.memoryOnly = false}) {
    if (memoryOnly) {
      paper = '';
      answers = [];
      flags = [];
      items = [];
      loaded = true;
    }
  }
  final bool memoryOnly;
  bool sending = false;
  // Connected copies never leave memory. The optional result contains only counts.
  List<PracticeQuestion> sources = const [];
  String subject = '';
  bool publishing = false, published = false;
  int get hits => [
        for (int i = 0; i < items.length; i++)
          if (correct(i)) i
      ].length;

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
    sources = const [];
    published = false;
    paper = name;
    plan = null;
    items = content;
    enrolled = false;
    deadline = null;
    receipt = '';
    ticket = '';
    answers = List.filled(items.length, '');
    flags = List.filled(items.length, false);
  }

  /// Le nom d’une épreuve commence toujours par sa matière.
  String get discipline =>
      subject.isNotEmpty ? subject : paper.split(' • ').first;
  bool correct(int i) => acceptsAnswer(answers[i], items[i].$2,
      subject: discipline, question: items[i].$1);
  bool accentSlip(int i) =>
      checkAnswer(answers[i], items[i].$2) == AnswerCheck.accent;

  int current = 0;
  DateTime? deadline;
  bool enrolled = false;
  String receipt = '', lastSaved = '';
  List<String> answers = List.filled(_starter.length, '');
  List<bool> flags = List.filled(_starter.length, false);
  bool loaded = false;
  String ticket = '';

  int get left {
    final remaining = deadline?.difference(DateTime.now()).inMicroseconds;
    return remaining == null
        ? 900
        : (remaining / Duration.microsecondsPerSecond).ceil().clamp(0, 900);
  }

  bool get done => receipt.isNotEmpty;
  bool get active => deadline != null && !done;
  double get grade => items.isEmpty ? 0 : hits * 20 / items.length;
  int get blanks => answers.where((v) => v.trim().isEmpty).length;
  void seal() {
    if (deadline == null || done || items.isEmpty) return;
    receipt = 'LOCAL-${deadline!.microsecondsSinceEpoch}';
    records.add({
      'paper': paper,
      'grade': grade,
      'date': DateTime.now().toUtc().toIso8601String(),
      'receipt': receipt,
      'questions': [for (final q in items) q.$1],
      'answers': List.of(answers),
      if (memoryOnly) 'solutions': [for (final q in items) '${q.$2} · ${q.$3}'],
      'ticket': ''
    });
  }

  Future<void> load() async {
    if (loaded) return;
    final raw = (await SharedPreferences.getInstance()).getString(key);
    if (raw != null) {
      // Tout lire avant d’appliquer : une copie abîmée ne doit rien mélanger.
      // L’historique des notes reste lisible à part.
      final data = jsonDecode(raw);
      records
        ..clear()
        ..addAll(List<_Doc>.from(data['records']));
      final savedItems = [
        for (final q in data['items'])
          (q[0] as String, q[1] as String, q[2] as String)
      ];
      final savedAnswers = List<String>.from(data['answers']);
      final savedFlags = List<bool>.from(data['flags']);
      final position = data['current'] as int;
      final name = data['paper'] as String;
      final signed = data['enrolled'] as bool;
      final proof = data['receipt'] as String,
          request = data['ticket'] as String;
      final slot = DateTime.tryParse(data['plan'] ?? '');
      final end = DateTime.tryParse(data['deadline'] ?? '');
      if (savedItems.isEmpty ||
          savedAnswers.length != savedItems.length ||
          savedFlags.length != savedItems.length ||
          position < 0 ||
          position >= savedItems.length) {
        throw const FormatException('Copie illisible.');
      }
      paper = name;
      items = savedItems;
      plan = slot;
      deadline = end;
      enrolled = signed;
      receipt = proof;
      current = position;
      answers = savedAnswers;
      flags = savedFlags;
      ticket = request;
    }
    loaded = true;
  }

  Future<void> save() async {
    if (memoryOnly) {
      lastSaved = 'en mémoire';
      return;
    }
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
      notice = 'Copie précédente inaccessible. Une nouvelle copie est prête.';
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
          update();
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

  List<Widget> localReview(_Exam e) {
    if (e.items.isEmpty) return [link(61)];
    final labels = [for (var i = 1; i <= e.items.length; i++) 'Q$i'];
    final selected = math.max(0, labels.indexOf(getValue('contest', 'Q1')));
    final question = e.items[selected];
    final note = 'annotation$selected';
    return [
      card([
        title('Préparer une question pour mon enseignant'),
        text(
            'Cette note reste dans la session. Copie-la pour la conserver. Aucun message ne sera envoyé.'),
        choices('contest', labels),
        text(question.$1),
        text('Correction proposée · ${question.$2} · ${question.$3}'),
        input(note, 'Point à vérifier', lines: 3, live: true),
        button(
            'Copier la note',
            getValue(note).trim().isEmpty
                ? null
                : () => copy(
                    '${e.paper} · ${labels[selected]}\n${question.$1}\n${getValue(note)}'),
            primary: true),
        link(69, 'Relire la correction'),
      ])
    ];
  }

  List<Widget> reportQuestion(_Exam e) {
    final selected = getValue('contest', 'Q1');
    final index = int.parse(selected.substring(1)) - 1;
    final excerpt = e.items[index].$1.split('\n').first;
    final topic = 'Correction · ${e.paper} · $selected';
    final body = '$excerpt\n${getValue("reason").trim()}';
    return [
      card([
        title('Demander une vérification à l’assistance'),
        if (e.ticket.isNotEmpty)
          text('Demande reçue · ${e.ticket}')
        else ...[
          text(
              'Seuls le sujet et le message affichés seront transmis. Ne joins aucune donnée personnelle. La vérification ne modifie pas la note locale.'),
          choices('contest', [for (int i = 1; i <= e.items.length; i++) 'Q$i']),
          input('reason', 'Motif', lines: 3, live: true),
          title(topic),
          text(body),
          if (body.length > 2000 || topic.length > 100)
            text(
                'Message trop long. Raccourcis le motif ou contacte directement l’assistance.'),
          button(
              e.sending ? 'Envoi…' : 'Envoyer à l’assistance',
              e.sending ||
                      getValue('reason').trim().isEmpty ||
                      body.length > 2000 ||
                      topic.length > 100
                  ? null
                  : () async {
                      e.sending = true;
                      update();
                      try {
                        final response = await account.support(body: {
                          'action': 'create',
                          'subject': topic,
                          'message': body
                        });
                        if (response.statusCode < 200 ||
                            response.statusCode >= 300)
                          throw const FormatException();
                        e.ticket = jsonDecode(
                            utf8.decode(response.bodyBytes))['ticket']['id'];
                      } catch (_) {
                        report(
                            'Envoi non confirmé. Consulte les demandes avant de réessayer.');
                      } finally {
                        e.sending = false;
                        update();
                      }
                    },
              primary: true)
        ],
        link(100, 'Mes demandes'),
      ])
    ];
  }

  Future<void> saveGrade(_Exam e) async {
    if (!connected ||
        !e.done ||
        e.published ||
        e.publishing ||
        (!offline && s.owner == null) ||
        s.owner != account.id) return;
    e.publishing = true;
    update();
    try {
      await study.record('Examens blancs', e.subject, e.hits, e.items.length);
      e.published = true;
    } catch (_) {
      report(
          'Enregistrement non confirmé. Vérifie ton historique avant de réessayer.');
    } finally {
      e.publishing = false;
      update();
    }
  }

  List<Widget> savedGrades() {
    final grades = study.results
        .where((r) =>
            r['kind'] == 'Examens blancs' &&
            r['exam'] == study.exam &&
            r['series'] == study.series)
        .toList();
    if (grades.isEmpty) return [];
    return [
      card([
        title('Mes notes enregistrées · ${study.label}'),
        text(offline
            ? 'Résultats enregistrés sur cet appareil.'
            : 'Résultats personnels parmi les 200 dernières activités du compte.'),
        for (final r in grades.take(5))
          ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(r['subject']),
              subtitle: Text(_date(DateTime.parse(r['date']).toUtc())),
              trailing: Text('${_format(r["score"] * 20 / r["total"])} / 20')),
        if (grades.length > 5) link(73, 'Toutes mes activités'),
      ])
    ];
  }

  void retryMisses(_Exam e) {
    final missed = [
      for (final (i, q) in e.sources.indexed)
        if (!e.correct(i)) q
    ];
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => Practice.retry(questions: missed, subject: e.subject)));
  }

  List<Widget> examPages() {
    final e = exam;
    final i = e.current;
    if (connected && id != 61 && e.items.isEmpty) {
      return [
        card([
          title('Prépare ton épreuve'),
          text(
              'Choisis une discipline du parcours ${study.label} avant de réserver un créneau ou de composer.'),
          link(61, 'Choisir une épreuve')
        ])
      ];
    }
    final q = e.items.isEmpty ? ('', '', '') : e.items[i];
    final seconds = e.left;
    final time =
        '${seconds ~/ 60} min ${(seconds % 60).toString().padLeft(2, "0")} s';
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
        final docs = (library ?? <_Doc>[])
            .where((b) => b['subject'] == subject && b['level'] == level);
        final pool = PracticeQuestion.read(docs.toList());
        if (connected) pool.shuffle();
        final selected = [
          for (final q in connected ? pool.take(15) : pool) q.shuffled()
        ];
        final paper = <(String, String, String)>[
          for (final q in selected)
            if (q.options.isEmpty)
              (q.prompt, q.answer, '${q.feedback} · ${q.lesson}')
            else
              (
                [
                  q.prompt,
                  for (final (j, option) in q.options.indexed)
                    '${j + 1}. $option',
                  'Écris le numéro de la bonne réponse.'
                ].join('\n'),
                '${q.options.indexOf(q.answer) + 1}',
                '${q.answer} · ${q.feedback} · ${q.lesson}'
              )
        ];
        void select(String label, List<(String, String, String)> list) {
          if (e.active || e.sending || e.publishing) return;
          e.select(label, list);
          if (connected) {
            e.sources = selected;
            e.subject = subject;
          }
          for (final f in ['conditions', 'rule', 'finalExam']) {
            s.flags[f] = false;
          }
          s.values.removeWhere((k, _) =>
              k.startsWith('answer') ||
              k.startsWith('annotation') ||
              ['reason', 'proof', 'contest'].contains(k));
          writeExam();
          go(63);
        }
        return [
          if (e.items.isNotEmpty)
            card([
              title(e.paper),
              text(
                  '15 minutes · ${e.items.length} question${e.items.length > 1 ? "s" : ""}'),
              if (e.done)
                link(68)
              else if (e.active)
                link(65)
              else
                link(63, e.enrolled ? 'Ma convocation' : 'M’inscrire'),
              if (!e.active && !e.done) link(62)
            ]),
          if (!e.active)
            card([
              title('Composer une nouvelle épreuve'),
              text(connected
                  ? '${study.label} · 15 minutes · jusqu’à 15 questions tirées des cours. La copie reste en mémoire durant la session. Tu pourras enregistrer la note dans ton parcours après la remise.'
                  : 'Les notes précédentes sont conservées.'),
              if (!connected) choices('examLevel', ['BEPC', 'BAC']),
              choices('examSubject', subjects),
              if (paper.isNotEmpty)
                button(
                    'Choisir $subject · ${paper.length} question${paper.length > 1 ? "s" : ""}',
                    () => select(
                        '$subject • ${connected ? study.label : level}', paper),
                    primary: true)
              else
                text('Aucune question disponible pour cette combinaison.'),
              if (!connected)
                button(
                    'Calcul numérique • 5 questions',
                    () => select('Mathématiques • BEPC • Calcul', [
                          for (final q in _starter) (q.$1, _format(q.$2), q.$3)
                        ]))
            ]),
          if (connected) ...savedGrades(),
          if (!connected)
            link(71, 'Historique des notes')
          else if (e.records.isNotEmpty)
            card([
              title('Historique de cette session'),
              for (final r in e.records.reversed)
                ExpansionTile(
                    title: Text('${r["paper"]} · ${_format(r["grade"])} / 20'),
                    children: [
                      for (int j = 0; j < r['questions'].length; j++)
                        ListTile(
                            title: Text(r['questions'][j]),
                            subtitle: Text(
                                'Ta réponse • ${r["answers"][j]}\nCorrigé • ${r["solutions"][j]}'))
                    ])
            ])
        ];
      case 62:
        if (e.active || e.done)
          return [
            card([
              title(e.paper),
              text('Ce créneau ne peut plus être modifié.'),
              link(e.done ? 68 : 65)
            ])
          ];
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
              e.plan = slot;
              writeExam();
              report(connected
                  ? 'Créneau réservé en mémoire, sans rappel système.'
                  : 'Créneau enregistré sur cet appareil.');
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
            text(
                '${connected ? study.label : 'Profil local'} · durée 15 minutes'),
            if (!e.active && !e.done)
              link(62, 'Planifier ou modifier mon créneau'),
            if (e.enrolled) ...[
              big('Entraînement confirmé'),
              if (e.plan != null)
                text(
                    '${_date(e.plan!)} · ${e.plan!.toString().substring(11, 16)} UTC'),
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
              if (!connected)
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
            if (connected && e.sources[i].options.isNotEmpty)
              row([
                for (final (j, option) in e.sources[i].options.indexed)
                  ChoiceChip(
                      label: Text('${j + 1}'),
                      tooltip: option,
                      selected: e.answers[i] == '${j + 1}',
                      onSelected: (selected) {
                        if (e.left <= 0 || e.done) return;
                        e.answers[i] = selected ? '${j + 1}' : '';
                        put('answer$i', e.answers[i]);
                        writeExam();
                      })
              ]),
            input('answer$i', 'Réponse', initial: e.answers[i], onChange: (v) {
              if (e.left > 0 && !e.done) {
                e.answers[i] = v;
                writeExam();
              }
            }),
            if (connected)
              text(
                  'Copie en mémoire sur cet appareil. Fermer la session efface les réponses.')
            else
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
            text(
                '${e.hits} / ${e.items.length} réponses justes · ${e.blanks} sans réponse'),
            if (connected && (offline || s.owner != null))
              if (e.published)
                text('Note enregistrée dans ton parcours.')
              else ...[
                text(offline
                    ? 'Conserver la matière et le score dans ton parcours sur cet appareil ?'
                    : 'Enregistrer la matière et le score sur ton compte ? Les questions et les réponses restent sur cet appareil.'),
                button(e.publishing ? 'Enregistrement…' : 'Enregistrer ma note',
                    e.publishing ? null : () => saveGrade(e),
                    primary: true),
              ],
            if (connected && e.hits < e.sources.length)
              button('Retravailler mes erreurs',
                  e.publishing ? null : () => retryMisses(e)),
            link(69),
            if (!connected)
              link(71, 'Voir mes résultats')
            else
              link(61, 'Voir mes copies'),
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
              if (e.accentSlip(j))
                text(e.correct(j)
                    ? 'Réponse acceptée, mais attention aux accents.'
                    : 'Tu y es presque : attention aux accents, ils comptent dans cette matière.'),
              text(
                  'Réponse attendue • ${e.items[j].$2}. ${e.items[j].$3} · Barème de ${_format(20 / e.items.length)} points.'),
              button(
                  offline
                      ? 'Annoter'
                      : connected
                          ? 'Signaler'
                          : 'Contester', () {
                put('contest', 'Q${j + 1}');
                go(70);
              })
            ])
        ];
      default:
        if (offline) return localReview(e);
        if (connected) return reportQuestion(e);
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
