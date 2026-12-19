part of 'tools.dart';

class _Thread {
  _Thread(this.subject, this.name);
  final String subject;
  String name;
  final DateTime created = DateTime.now().toUtc();
  final messages = <String>[];
}

class _Tutor {
  int quota = 5;
  final archive = <_Thread>[];
  _Thread? active;
  bool recording = false;
  int seconds = 0;
}

const _subjects = [
  'Mathématiques',
  'Physique-Chimie',
  'SVT',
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
const _tips = [
  'Repère les grandeurs et leurs unités. Dans un tableau de proportionnalité, cherche le prix d’une unité.',
  'Détermine le système et les unités SI. Pour un conducteur ohmique, U = R × I.',
  'Distingue une observation mesurable et son interprétation. Quel facteur varie entre les deux groupes ?',
  'Lis les verbes de consigne. Relève ensuite une citation précise qui justifie ton interprétation.',
  'Cherche un repère temporel. « Yesterday » indique souvent le prétérit.',
  'Identifie le sujet. Pour hablar au présent, yo hablo devient nosotros hablamos.',
  'Dans une phrase déclarative principale, le verbe conjugué occupe la deuxième position.',
  'Vérifie la date, le territoire et le point de vue de l’auteur avant de commenter le document.',
  'Identifie le droit concerné et propose une action qui respecte aussi les droits des autres.',
  'Définis les termes et formule une objection à ta première réponse.',
  'Compare le contraste, le point focal et la place des formes dans la composition.',
  'Marque une pulsation régulière, puis compte le nombre de temps par mesure.',
  'Prévois un échauffement adapté avec ton enseignant avant tout effort.',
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
    if (tutor.quota <= 0 || timer?.isActive == true) return;
    final thread = tutor.active ??= _Thread(subject, question);
    if (flag('archive', true) && !tutor.archive.contains(thread))
      tutor.archive.insert(0, thread);
    tutor.quota--;
    thread.messages.add('Toi • $question');
    put('prompt', '');
    final tip = _tips[_subjects.indexOf(subject)];
    final mode = getValue('help', 'Indice');
    final answer = switch (mode) {
      'Exemple' when subject == _subjects.first =>
        'Trois mangues coûtent 600 F CFA. Une mangue coûte 600 ÷ 3 = 200 F CFA. Et cinq mangues ?',
      'Explication' =>
        '$tip Reformule la règle avec tes mots puis vérifie-la sur une autre situation.',
      'Exemple' => 'Essaie cette démarche sur un exemple de ton cours. $tip',
      _ => tip,
    };
    final words = answer.split(' ');
    if (motion(50) == Duration.zero) {
      thread.messages.add('Guide • $answer');
      update();
      return;
    }
    thread.messages.add('Guide • Réponse incomplète');
    int count = 0;
    timer = Timer.periodic(const Duration(milliseconds: 100), (t) {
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
    final quota = card([
      title('Questions de démonstration'),
      big('${a.quota} / 5'),
      progress(a.quota / 5),
      if (a.quota == 0) fallback
    ]);
    switch (id) {
      case 51:
        return [
          quota,
          card([
            title(subject),
            link(53, 'Choisir un spécialiste'),
            button('Ouvrir le dialogue', a.quota == 0 ? null : () => go(52),
                primary: true),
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
                'Où bloques-tu ? Ce guide propose une piste par matière, sans analyser tes données.'),
            if (thread != null)
              for (final m in thread.messages) text(m),
            if (busy)
              button('Arrêter', () {
                timer?.cancel();
                update();
              }),
            if (a.quota > 0) ...[
              choices('help', ['Indice', 'Exemple', 'Explication']),
              input('prompt', 'Ta question', lines: 2),
              button('Demander une piste · ${a.quota} restantes',
                  busy ? null : ask,
                  primary: true)
            ] else
              fallback,
            if (thread != null && !busy) ...[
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
              button(
                  'Signaler',
                  () => report(
                      'Signalement de démonstration enregistré localement. Aucun envoi.'))
            ])
          ])
        ];
      case 53:
        return [
          card([
            title('Spécialité'),
            choices('subject', _subjects, onChange: chooseSubject),
            choices('level', ['BEPC', 'BAC']),
            choices('help', ['Indice', 'Exemple', 'Explication']),
            button('Étudier · $subject', () => go(52), primary: true)
          ])
        ];
      case 54:
        return [
          card([
            const Icon(Icons.document_scanner_outlined, size: 76),
            title('Cadrer le document'),
            text('Sans accès caméra, utilise un spécimen ou recopie l’énoncé.'),
            toggle('flash', 'Flash simulé'),
            choices('crop', ['Page entière', 'Énoncé seul']),
            button('Charger la photo exemple', () {
              put('scan',
                  '${flag("flash") ? "" : "Trouver le prix de "}5 mangues pour 600 F les 3.');
              go(55);
            }),
            button('Saisir manuellement', () {
              put('scan', '');
              go(55);
            }, primary: true)
          ])
        ];
      case 55:
        return [
          card([
            title('Vérifie la transcription'),
            RotatedBox(
                quarterTurns: int.parse(getValue('turns', '0')),
                child:
                    Icon(Icons.description_outlined, size: 76, color: accent)),
            button(
                'Pivoter de 90°',
                () => put(
                    'turns', '${(int.parse(getValue("turns", "0")) + 1) % 4}')),
            text(
                'Contrôle les chiffres, les signes et les unités avant de continuer.'),
            input('scan', 'Texte corrigé', lines: 4),
            button(
                'Confirmer la transcription', () => forward(getValue('scan')),
                primary: true)
          ])
        ];
      case 56:
        final pages = [
          'Trois mangues valent 600 F CFA.',
          'Quel est le prix unitaire ?',
          'Combien coûtent cinq mangues ?'
        ];
        return [
          card([
            title('Dossier exemple · 3 pages'),
            text(
                'Fichier simulé · PDF ou TXT · 1 Ko. Aucun fichier réel envoyé.'),
            input('document', 'Nom du spécimen', initial: 'exercice.pdf'),
            for (int i = 0; i < pages.length; i++)
              toggle('page$i', 'Page ${i + 1} · ${pages[i]}', initial: true),
            button('Préparer la question', () {
              if (!RegExp(r'\.(pdf|txt)$', caseSensitive: false)
                  .hasMatch(getValue('document', 'exercice.pdf'))) {
                report('Formats admis : PDF et TXT.');
                return;
              }
              forward([
                for (int i = 0; i < pages.length; i++)
                  if (flag('page$i', true)) pages[i]
              ].join(' '));
            }, primary: true)
          ])
        ];
      case 57:
        return [
          card([
            title('Dictée de démonstration'),
            text('Seconde ${a.seconds} · transcription simulée'),
            SizedBox(
                height: 56,
                child:
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (int i = 0; i < 20; i++)
                    Container(
                        width: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        height:
                            busy ? 12 + 40 * math.sin(i + a.seconds).abs() : 10,
                        color: accent)
                ])),
            button(busy ? 'Arrêter' : 'Démarrer la dictée', () {
              if (busy) {
                timer?.cancel();
                update();
                return;
              }
              const words = [
                'Comment',
                'calculer',
                'le',
                'prix',
                'unitaire',
                '?'
              ];
              a.seconds = 0;
              timer = Timer.periodic(const Duration(seconds: 1), (t) {
                a.seconds++;
                if (a.seconds == words.length) t.cancel();
                put('dictated', words.take(a.seconds).join(' '));
              });
              update();
            }),
            input('dictated', 'Transcription à corriger', lines: 3),
            button(
                'Confirmer', busy ? null : () => forward(getValue('dictated')),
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
        return [
          card([
            title('Références · $subject'),
            text('Aucune source publiée associée à ces pistes préparées.'),
            fallback,
            link(23, 'Explorer les chapitres')
          ])
        ];
      default:
        return [
          quota,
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
