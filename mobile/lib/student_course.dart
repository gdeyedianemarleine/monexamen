part of 'student.dart';

typedef _Doc = Map<String, dynamic>;
List<_Doc> _courses = [];
String? _courseTrack;
int? _generationOfCourses;
Future<void> preloadStudentLessons() async {
  if (_courses.isNotEmpty &&
      (!offline ||
          study.label == _courseTrack &&
              _generationOfCourses == catalogueGeneration)) return;
  if (offline) {
    final track = study.label;
    if (track != _courseTrack) {
      _courses = [];
      _courseTrack = null;
      _indexExercises();
    }
    final courses = await offlineDocuments();
    if (study.label != track) return;
    _courses = courses;
    _courseTrack = track;
    _generationOfCourses = catalogueGeneration;
    _indexExercises();
    return;
  }
  _courses =
      (jsonDecode(await rootBundle.loadString('assets/lessons.json')) as List)
          .cast<_Doc>();
  _indexExercises();
}

const _subjects = [
  'Mathématiques',
  'Physique-Chimie',
  'Sciences de la Vie et de la Terre',
  'Français',
  'Anglais',
  'Espagnol',
  'Allemand',
  'Histoire-Géographie',
  'EDHC',
  'Philosophie',
  'Arts plastiques',
  'Éducation musicale',
  'EPS'
];

final _quizAnswers = Expando<Map<String, Map<int, Object>>>();

extension _Course on _StudentState {
  Future<void> loadCourses() async {
    if (!offline && _courses.isNotEmpty) return;
    try {
      await preloadStudentLessons();
    } catch (_) {
      s.flags.add('noCourses');
    }
    refresh();
  }

  String get mediaKey => 'media:$id:${s.value('lesson')}';
  void seek(double time) {
    position = time.clamp(0, 60).toDouble();
    s.values[mediaKey] = position.toString();
    if (position >= 60) {
      playing = false;
      clock?.cancel();
    }
    refresh();
  }

  void play() {
    clock?.cancel();
    if (playing) {
      playing = false;
      refresh();
      return;
    }
    if (position >= 60) seek(0);
    playing = true;
    clock = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (ModalRoute.of(context)?.isCurrent == false) {
        playing = false;
        clock?.cancel();
        refresh();
        return;
      }
      seek(position + double.parse(s.value('speed', '1')) / 2);
    });
    refresh();
  }

  /// Réponses du quiz en cours, gardées en mémoire vive seulement.
  Map<int, Object> givenIn(String code) =>
      (_quizAnswers[s] ??= {}).putIfAbsent(code, () => {});

  void submitQuiz(String code, List<_Doc> q, _Doc doc, Object response) {
    final quiz = s.quizzes[code]!;
    final i = quiz.length, d = q[i]['data'];
    final ok = d['options'] != null
        ? response == d['answer']
        : acceptsAnswer(response as String, d['answer'],
            subject: doc['subject'], question: d['text'] ?? '');
    if (i == 0) givenIn(code).clear();
    givenIn(code)[i] = response;
    quiz.add(ok ? q[i]['settings']['points'] as int : 0);
    selected = null;
    if (quiz.length == q.length) {
      s.results.add(_QuizScore(
          doc['title'],
          s.subject,
          s.exam,
          quiz.fold<int>(0, (a, b) => a + b),
          q.fold<int>(0, (sum, b) => sum + (b['settings']['points'] as int)),
          DateTime.now(),
          series: offline ? study.series : null));
      go(30);
    } else {
      scroll.jumpTo(0);
      refresh();
    }
  }

  List<Widget> course() {
    final lessons = _courses
        .where((e) => e['subject'] == s.subject && e['level'] == s.exam)
        .toList();
    if (id == 21)
      return [
        choices('tab', ['Mes cours', 'Ressources ivoiriennes']),
        if (s.value('tab') == 'Ressources ivoiriennes') ...[
          panel('DPFC',
              'Progressions du secondaire · Vérifier la classe, la série et la semaine sur le portail officiel.'),
          panel('Mon école à la maison',
              'Portail de cours du ministère. Disponibilité et conditions d’accès à vérifier.'),
          link(151, 'Ouvrir les ressources internes'),
        ] else ...[
          field('query', 'Rechercher une matière', live: true),
          for (final name in offline
              ? (_courses.map((d) => d['subject'] as String).toSet().toList()
                ..sort())
              : _subjects)
            if (matches('query', name) &&
                (!['Espagnol', 'Allemand'].contains(name) ||
                    s.value('language2', name) == name))
              tile(name,
                  '${_courses.where((e) => e['subject'] == name && e['level'] == s.exam).length} leçons locales',
                  () {
                s.values['subject'] = name;
                go(22);
              }, icon: Icons.auto_stories_outlined),
          link(151, 'Toute la bibliothèque'),
        ],
      ];
    if (_courses.isEmpty && !s.flags.contains('noCourses'))
      return [const LinearProgressIndicator()];
    if (lessons.isEmpty)
      return [
        panel(s.subject,
            'Aucune leçon locale pour ce niveau. Vérifie la bibliothèque ou change de matière.'),
        link(21),
        link(151, 'Consulter la bibliothèque'),
      ];
    final doc = lessons.firstWhere((e) => e['title'] == s.value('lesson'),
        orElse: () => lessons.first);
    final String title = doc['title'];
    final blocks = (doc['blocks'] as List).cast<_Doc>();
    final body =
        blocks.where((b) => !b['settings'].containsKey('points')).toList();
    final q = blocks.where((b) => b['settings'].containsKey('points')).toList();
    final code = jsonEncode([s.exam, s.subject, title, doc['schema']]);
    final pageKey = 'page:$code';
    final page = body
        .indexWhere((b) => b['id'] == s.value(pageKey))
        .clamp(0, body.length - 1);
    void selectPage(int i) {
      s.values[pageKey] = body[i]['id'];
      scroll.jumpTo(0);
      refresh();
    }

    final quiz = s.quizzes.putIfAbsent(code, () => []);
    if (quiz.length > q.length) quiz.clear();
    final total =
        q.fold<int>(0, (sum, b) => sum + (b['settings']['points'] as int));
    switch (id) {
      case 22:
        return [
          Text(s.subject, style: Theme.of(context).textTheme.headlineSmall),
          for (final lesson in lessons)
            fold(lesson['title'],
                '${lesson['skill']}\n${lesson['blocks'].length} blocs · ${lesson['level']}',
                open: title == lesson['title'],
                child: action('Étudier', () {
                  s.values['lesson'] = lesson['title'];
                  go(23);
                })),
          link(21),
        ];
      case 23:
        return [
          _StudyBanner(title, doc['skill'],
              eyebrow: '${s.profile}  ·  ${s.subject}'),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Bloc ${page + 1} / ${body.length}'),
            const SizedBox(height: 8),
            LinearProgressIndicator(
                value: (page + 1) / body.length,
                semanticsLabel: 'Progression dans la leçon'),
          ]),
          LessonBlockCard(
              block: body[page],
              doc: doc,
              activity: LessonActivity.types.contains(body[page]['type'])
                  ? LessonActivity(
                      key: ValueKey('$code:${body[page]['id']}'),
                      block: body[page],
                      subject: s.subject)
                  : null),
          ExpansionTile(title: const Text('Sommaire'), children: [
            for (final entry in body.asMap().entries)
              ListTile(
                  leading: Icon(blockStyle(entry.value['type']).icon),
                  title: Text(
                      '${entry.key + 1}. ${blockStyle(entry.value['type']).label}'),
                  subtitle: Text('${entry.value['data']['text']}',
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                  selected: entry.key == page,
                  onTap: () {
                    selectPage(entry.key);
                  })
          ]),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (page > 0)
              action('Retour', () {
                selectPage(page - 1);
              }, secondary: true),
            if (page + 1 < body.length)
              action('Suite', () {
                selectPage(page + 1);
              })
            else
              link(29),
          ]),
          favorite(23),
          link(151, 'Explorer les cours'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final n in [24, 25, 26, 27, 28, 29]) link(n),
            link(52, 'Poser une question'),
            link(152, 'Laboratoire')
          ]),
        ];
      case 24:
      case 25:
        final paragraph =
            (position / 60 * body.length).floor().clamp(0, body.length - 1);
        return [
          panel(id == 24 ? 'Storyboard de la leçon' : 'Transcription minutée',
              'Simulation sans flux vidéo ni piste sonore. Les commandes pilotent les paragraphes du cours local.',
              icon: id == 24 ? Icons.movie_outlined : Icons.headphones),
          _Prompt(
              '${position.floor()} s / 60 s', body[paragraph]['data']['text'],
              position: position.floor(), total: 60, lesson: true),
          Slider(min: 0, max: 60, value: position, onChanged: seek),
          choices('speed', ['1', '1.5', '2'], label: 'Vitesse de défilement'),
          action(playing ? 'Pause' : 'Lire les paragraphes', play),
          action('Reculer de 10 secondes', () => seek(position - 10),
              secondary: true),
          fold(
              'Transcription', body.map((b) => b['data']['text']).join('\n\n')),
          link(23),
        ];
      case 26:
        return [
          panel(title, doc['skill'], icon: Icons.extension_outlined),
          action(
              'Ateliers · ${s.subject}',
              () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => Workshops(subject: s.subject)))),
          link(29, 'Tester ma compréhension'),
        ];
      case 27:
        return [
          panel(title, 'Synthèse du cours local · v1'),
          for (final block in body.where((b) => [
                'definition',
                'summary',
                'remedy',
                'example'
              ].contains(b['type'])))
            fold(
                const {
                  'definition': 'Définition',
                  'summary': 'À retenir',
                  'remedy': 'À retravailler',
                  'example': 'Exemple'
                }[block['type']]!,
                block['data']['text']),
          link(81, 'Créer une carte'),
          link(29),
        ];
      case 28:
        return [
          panel(title, 'Bloc ${page + 1} · version 1'),
          KeyedSubtree(
              key: ValueKey(s.notes.length),
              child: Column(children: [
                field('noteTitle', 'Titre', local: true),
                const SizedBox(height: 10),
                field('note', 'Texte ou formule', local: true, lines: 4)
              ])),
          action('Enregistrer la note', () {
            if ((draft['note'] ?? '').trim().isEmpty)
              return notice('Écris une note.');
            s.notes.add(_Note(code, body[page]['id'], draft['noteTitle'] ?? '',
                draft['note']!, DateTime.now()));
            draft.remove('noteTitle');
            draft.remove('note');
            refresh();
          }),
          for (final note in s.notes.reversed.where((n) => n.lesson == code))
            panel(
                '${note.title.isEmpty ? 'Note' : note.title} · ${_date(note.date)}',
                note.text,
                child: Wrap(spacing: 8, children: [
                  action('Revoir le bloc', () {
                    final index = body.indexWhere((b) => b['id'] == note.block);
                    if (index < 0) return notice('Bloc retiré.');
                    s.values[pageKey] = note.block;
                    go(23);
                  }, secondary: true),
                  action('Supprimer', () {
                    s.notes.remove(note);
                    refresh();
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: const Text('Note supprimée'),
                        action: SnackBarAction(
                            label: 'Annuler',
                            onPressed: () {
                              s.notes.add(note);
                              refresh();
                            })));
                  }, secondary: true)
                ])),
          link(23),
        ];
      case 29:
        if (quiz.length >= q.length) return [link(30)];
        final i = quiz.length;
        final d = q[i]['data'];
        final List? options = d['options'];
        return [
          if (i > 0)
            fold('Correction de la question précédente',
                q[i - 1]['data']['text'],
                open: true,
                child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: AnswerReview(
                        data: q[i - 1]['data'],
                        subject: s.subject,
                        correct: quiz.last > 0,
                        given: givenIn(code)[i - 1]))),
          _Prompt('Question ${i + 1} sur ${q.length}', d['text'],
              total: q.length,
              position: i + 1,
              detail: '${q[i]['settings']['points']} pt'),
          if (options != null) ...[
            for (final choice in options.asMap().entries)
              _Answer(choice.key, choice.value, selected == choice.key, () {
                selected = choice.key;
                refresh();
              }),
            _Continue('Valider', () {
              if (quiz.length != i) return;
              if (selected == null) return notice('Choisis une réponse.');
              submitQuiz(code, q, doc, selected!);
            }),
          ] else
            AnswerField(
                key: ValueKey('$code:$i'),
                label: 'Valider',
                onSubmit: (text) {
                  if (quiz.length == i) submitQuiz(code, q, doc, text);
                }),
          fold('Indice', doc['skill']),
        ];
      default:
        final points = quiz.fold<int>(0, (a, b) => a + b);
        final complete = q.isNotEmpty && quiz.length == q.length;
        return [
          _StudyBanner(
              title, complete ? '$points / $total points' : 'Quiz en attente',
              eyebrow: complete ? 'BILAN DU QUIZ' : s.subject,
              badge: complete && points == total ? 'success' : 'book'),
          if (complete)
            _Feedback(
                points == total,
                points == total
                    ? 'Toutes les réponses sont justes !'
                    : 'Reprends les corrections avant ton prochain essai.'),
          for (final entry in quiz.asMap().entries)
            fold(
                'Question ${entry.key + 1} · ${entry.value > 0 ? 'Réussie' : 'À revoir'}',
                q[entry.key]['data']['text'],
                open: entry.value == 0,
                child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: AnswerReview(
                        data: q[entry.key]['data'],
                        subject: s.subject,
                        correct: entry.value > 0,
                        given: givenIn(code)[entry.key]))),
          action('Refaire le quiz', () {
            quiz.clear();
            givenIn(code).clear();
            go(29);
          }),
          link(31),
        ];
    }
  }
}
