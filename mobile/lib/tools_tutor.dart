part of 'tools.dart';

class _Thread {
  _Thread(this.subject, this.name, this.level);
  final String subject, level;
  List<LessonMatch> references = [];
  String name;
  final DateTime created = DateTime.now().toUtc();
  final messages = <String>[];
}

class _Tutor {
  final reports = <String>[];
  final archive = <_Thread>[];
  _Thread? active;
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

extension _TutorPages on _Panel {
  _Tutor get tutor => s.tutor;
  String get subject => getValue('subject', _subjects.first);
  void chooseSubject(String v) {
    timer?.cancel();
    tutor.active = null;
    s.values['subject'] = v;
  }

  void forward(String value) {
    if (value.trim().isEmpty) {
      report('Ajoutez un texte avant de confirmer.');
      return;
    }
    put('prompt', value.trim());
    go(52);
  }

  void ask() {
    final question = getValue('prompt').trim();
    if (question.isEmpty) {
      report('Pose une question pour commencer.');
      return;
    }
    if (timer?.isActive == true) return;
    final level = getValue('level', 'BEPC');
    final thread = tutor.active ??= _Thread(subject, question, level);
    if (flag('archive', true) && !tutor.archive.contains(thread))
      tutor.archive.insert(0, thread);

    thread.messages.add('Toi • $question');
    put('prompt', '');
    final mode = getValue('help', 'Indice');
    thread.references = findToolLessons(_books ?? [], question,
        subject: subject, level: level, mode: mode);
    final answer = thread.references.isEmpty
        ? 'Aucun passage correspondant. Précise le chapitre ou change de matière et de niveau.'
        : '${thread.references.first.title} • ${thread.references.first.excerpt}';
    final words = answer.split(' ');
    if (motion(50) == Duration.zero) {
      thread.messages.add('Guide • $answer');
      update();
      return;
    }
    thread.messages.add('Guide • Réponse incomplète');
    int count = 0;
    timer = Timer.periodic(const Duration(milliseconds: 65), (t) {
      count++;
      thread.messages.last =
          'Guide • ${words.take(count).join(" ")}${count == words.length ? "" : "… (incomplète)"}';
      if (count == words.length) t.cancel();
      update();
    });
  }

  List<Widget> tutorPages() {
    final a = tutor;
    final busy = timer?.isActive == true;
    final fallback = link(151, 'Accéder aux leçons disponibles');
    final level = getValue('level', 'BEPC');
    final available = (_books ?? <_Doc>[])
        .where((d) => d['subject'] == subject && d['level'] == level);
    final scope = card([
      title('Index embarqué · ${_books?.length ?? 0} leçons'),
      text('Recherche sans quota • $subject • $level'),
      if (available.isEmpty) ...[
        text('Aucune leçon indexée dans ce parcours.'),
        link(53, 'Changer de parcours')
      ] else
        for (final book in available)
          button(book['title'], () => forward(book['title'])),
      fallback,
    ]);
    switch (id) {
      case 51:
        return [
          scope,
          card([
            title(subject),
            link(53, 'Choisir un spécialiste'),
            button('Ouvrir le dialogue', () => go(52), primary: true),
            row([link(54), link(56), link(57)])
          ]),
          row([link(58), link(60)])
        ];
      case 52:
        final thread = a.active;
        return [
          card([
            title('$subject · ${getValue("level", "BEPC")}'),
            text(
                'Quel concept veux-tu revoir ? Recherche par mots-clés dans les cours du niveau choisi.'),
            if (thread != null)
              for (final m in thread.messages) text(m),
            if (busy)
              button('Arrêter', () {
                timer?.cancel();
                update();
              }),
            if (_books != null) ...[
              choices('help', ['Indice', 'Exemple', 'Explication']),
              input('prompt', 'Ta question', lines: 2),
              button('Demander une piste', busy ? null : ask, primary: true)
            ] else
              fallback,
            if (thread != null && !busy && thread.references.isNotEmpty) ...[
              link(59, 'Consulter les extraits et sources'),
              title('Peux-tu refaire la démarche ?'),
              row([
                button('Oui', () => go(31)),
                button('Encore un indice', () => put('help', 'Indice'))
              ])
            ],
            row([
              link(59),
              link(53),
              button(
                  'Nouveau fil',
                  busy
                      ? null
                      : () {
                          a.active = null;
                          update();
                        }),
              button('Signaler', () {
                if (thread == null) return;
                a.reports.add(thread.name);
                report('Signalement local ajouté aux archives. Aucun envoi.');
              })
            ])
          ])
        ];
      case 53:
        return [
          card([
            title('Spécialité'),
            choices('subject', _subjects, onChange: chooseSubject),
            choices('level', ['BEPC', 'BAC'],
                onChange: (_) => chooseSubject(subject)),
            choices('help', ['Indice', 'Exemple', 'Explication']),
            button('Étudier · $subject', () => go(52), primary: true)
          ])
        ];
      case 54:
        return [
          card([
            title('Recopier un énoncé'),
            text(
                'Caméra et OCR indisponibles. Recopie la partie utile de la photo, sans nom ni coordonnées.'),
            input('scan', 'Énoncé', lines: 5),
            button('Relire', () => go(55), primary: true)
          ])
        ];
      case 55:
        return [
          card([
            title('Vérifie les signes, nombres et unités'),
            input('scan', 'Texte corrigé', lines: 5, live: true),
            text(
                'Termes de recherche • ${_terms(getValue("scan")).take(12).join(" · ")}'),
            button(
                'Confirmer la transcription', () => forward(getValue('scan')),
                primary: true)
          ])
        ];
      case 56:
        final pages = getValue('document')
            .trim()
            .split(RegExp(r'\n\s*\n'))
            .where((p) => p.isNotEmpty)
            .take(20)
            .toList();
        return [
          card([
            title('Étudier un texte'),
            text(
                'Colle les paragraphes séparés par une ligne vide. Les 20 premiers sont sélectionnables.'),
            input('document', 'Texte brut', lines: 5, live: true),
            for (int i = 0; i < pages.length; i++)
              toggle('page$i', '${i + 1} · ${pages[i]}', initial: true),
            button(
                'Préparer la question',
                () => forward([
                      for (int i = 0; i < pages.length; i++)
                        if (flag('page$i', true)) pages[i]
                    ].join(' ')),
                primary: true)
          ])
        ];
      case 57:
        return [
          card([
            title('Relire une dictée'),
            text(
                'Utilise une transcription déjà réalisée. Aucun service vocal connecté ni accès au micro.'),
            input('dictated', 'Transcription', lines: 4),
            button('Confirmer', () => forward(getValue('dictated')),
                primary: true)
          ])
        ];
      case 58:
        final matches = a.archive.where((e) => e.name
            .toLowerCase()
            .contains(getValue('findThread').toLowerCase()));
        return [
          input('findThread', 'Rechercher', live: true),
          if (matches.isEmpty) text('Aucune conversation locale.'),
          for (final report in a.reports) text('Signalé • $report'),
          for (final thread in matches)
            card([
              title(thread.name),
              text('${thread.subject} · ${_date(thread.created)}'),
              input('rename${thread.created.microsecondsSinceEpoch}',
                  'Nouveau titre'),
              row([
                button('Renommer', () {
                  final name =
                      getValue('rename${thread.created.microsecondsSinceEpoch}')
                          .trim();
                  if (name.isNotEmpty) {
                    thread.name = name;
                    update();
                  }
                }),
                button('Reprendre', () {
                  s.values['subject'] = thread.subject;
                  s.values['level'] = thread.level;
                  a.active = thread;
                  go(52);
                }),
                button('Supprimer', () {
                  a.archive.remove(thread);
                  if (a.active == thread) a.active = null;
                  update();
                })
              ])
            ])
        ];
      case 59:
        final hits = a.active?.references ?? [];
        return [
          title('Références · $subject'),
          if (hits.isEmpty) text('Aucun passage associé à cette recherche.'),
          for (final hit in hits) this.sourceCard(hit),
          link(52),
          fallback
        ];
      default:
        return [
          scope,
          card([
            title('Langue · Français'),
            text('Voix indisponible dans ce guide local.'),
            choices('help', ['Indice', 'Exemple', 'Explication']),
            toggle('archive', 'Conserver les nouveaux fils en mémoire',
                initial: true),
            button('Appliquer et ouvrir un nouveau fil', () {
              a.active = null;
              go(52);
            }, primary: true)
          ])
        ];
    }
  }
}
