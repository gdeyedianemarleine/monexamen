part of 'student.dart';

const _pretest = [
  ('3 × 7 = ?', ['10', '21', '27'], 1, '3 groupes de 7 donnent 21.'),
  (
    'Choisis le verbe correctement accordé.',
    ['Ils jouent', 'Ils joue', 'Ils joues'],
    0,
    'Ils est à la troisième personne du pluriel.'
  ),
  (
    'Un ampèremètre mesure…',
    ['une tension', 'une résistance', 'une intensité'],
    2,
    'L’intensité se mesure en ampères.'
  ),
];

extension _Access on _StudentState {
  Widget secretField() => TextField(
      controller: secret,
      obscureText: !revealed,
      enableSuggestions: false,
      autocorrect: false,
      decoration: InputDecoration(
          labelText: 'Secret fictif',
          border: const OutlineInputBorder(),
          suffixIcon: IconButton(
              tooltip: 'Afficher ou masquer',
              onPressed: () {
                revealed = !revealed;
                refresh();
              },
              icon: Icon(revealed
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined))));
  Widget demo(String text) =>
      panel('Simulation locale', 'Ne saisis aucune donnée personnelle. $text',
          icon: Icons.shield_outlined);
  void finishTour(int target) {
    s.flags.add('visited');
    persist();
    go(target);
  }

  void sendCode() {
    s.deadline = DateTime.now().add(const Duration(minutes: 2));
    s.flags.remove('used');
    draft.remove('otp');
    refresh();
  }

  List<Widget> access() {
    switch (id) {
      case 1:
        return [
          panel(
              'MISSION BEPC & BAC',
              s.flags.contains('active')
                  ? 'Session de démonstration ouverte.'
                  : 'Bienvenue dans ton espace de révision.',
              icon: Icons.school_outlined),
          action(
              'Continuer',
              () => go(s.flags.contains('active')
                  ? 11
                  : s.flags.contains('visited')
                      ? 3
                      : 2)),
          link(2, 'Revoir la visite guidée'),
          link(20, 'Consulter mes copies locales'),
          link(151, 'Bibliothèque de cours'),
        ];
      case 2:
        const cards = [
          (
            'Apprendre à ton rythme',
            'Choisis un chapitre, marque les notions utiles et reprends ta lecture.',
            Icons.auto_stories_outlined
          ),
          (
            'Observer et manipuler',
            'Explore les expériences du laboratoire et teste tes hypothèses.',
            Icons.science_outlined
          ),
          (
            'Mesurer tes progrès',
            'Relis les corrections et recommence les exercices qui te résistent.',
            Icons.insights_outlined
          ),
        ];
        return [
          SizedBox(
              height: 240,
              child: PageView(
                  controller: pages,
                  onPageChanged: (i) {
                    step = i;
                    refresh();
                  },
                  children: [
                    for (final c in cards)
                      SingleChildScrollView(
                          child: panel(c.$1, c.$2, icon: c.$3))
                  ])),
          LinearProgressIndicator(value: (step + 1) / 3),
          Text('Étape ${step + 1} sur 3 · Français'),
          action(
              step == 2 ? 'Créer un profil fictif' : 'Suivant',
              () => step == 2
                  ? finishTour(4)
                  : pages.nextPage(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut)),
          action('Passer à la connexion', () => finishTour(3), secondary: true),
        ];
      case 3:
        return [
          demo(
              'Identifiant élève@example.org, secret mission. Aucun compte Google utilisé.'),
          field('login', 'Téléphone ou courriel fictif',
              local: true, initial: 'élève@example.org'),
          secretField(),
          action('Se connecter', () {
            final name = (draft['login'] ?? 'élève@example.org').trim();
            final valid =
                (name == 'élève@example.org' || name == s.registered) &&
                    secret.text == 'mission';
            secret.clear();
            if (!valid) return notice('Identifiant ou secret incorrect.');
            s.flags.add('active');
            go(11);
          }),
          action('Simuler la connexion Google', () {
            s.flags.add('active');
            go(11);
          }, secondary: true),
          link(4),
          link(6, 'Secret oublié ?'),
        ];
      case 4:
        return [
          demo('Utilise le téléphone fictif 0000000000 et le secret mission.'),
          field('alias', 'Pseudonyme fictif', local: true),
          field('phone', 'Téléphone fictif', local: true),
          field('email', 'Courriel fictif facultatif', local: true),
          secretField(),
          check(
              'consent', 'Je comprends les limites du profil de démonstration'),
          action('Demander un code', () {
            if (s.registered != null)
              return notice('Ce numéro de test est déjà utilisé.');
            if (draft['phone'] != '0000000000' ||
                (draft['alias'] ?? '').trim().isEmpty ||
                secret.text != 'mission' ||
                !s.flags.contains('consent')) {
              return notice('Vérifie les valeurs de test et le consentement.');
            }
            s.values['pendingAlias'] = draft['alias']!;
            secret.clear();
            sendCode();
            go(5);
          }),
          link(3),
        ];
      case 5:
        final seconds = s.deadline?.difference(DateTime.now()).inSeconds ?? 0;
        return [
          demo(seconds > 0 && !s.flags.contains('used')
              ? 'Code de test 123456 · $seconds s restantes.'
              : 'Aucun code actif.'),
          field('otp', 'Code temporaire', local: true, number: true),
          action('Vérifier', () {
            if (s.flags.contains('used') ||
                !(s.deadline?.isAfter(DateTime.now()) ?? false) ||
                draft['otp'] != '123456' ||
                !s.values.containsKey('pendingAlias')) {
              return notice('Code expiré, incorrect ou déjà consommé.');
            }
            s.flags.addAll(['used', 'active']);
            s.registered = '0000000000';
            s.values['alias'] = s.values.remove('pendingAlias')!;
            go(7);
          }),
          if (s.values.containsKey('pendingAlias'))
            action('Renvoyer un code de test', seconds > 0 ? null : sendCode,
                secondary: true)
          else
            link(4, 'Commencer l’inscription'),
        ];
      case 6:
        return [
          demo('Jeton à usage unique RESET. Le secret de test reste mission.'),
          field('account', 'Compte de test',
              local: true, initial: 'élève@example.org'),
          field('token', 'Jeton', local: true),
          secretField(),
          action('Réinitialiser la simulation', () {
            if ((draft['account'] ?? 'élève@example.org') !=
                    'élève@example.org' ||
                s.flags.contains('reset') ||
                draft['token'] != 'RESET' ||
                secret.text != 'mission')
              return notice('Jeton invalide ou déjà utilisé.');
            s.flags.add('reset');
            secret.clear();
            go(3);
          }),
        ];
      case 7:
        return [
          choices('year', ['2026–2027', '2027–2028'],
              label: 'Année de préparation'),
          choices('exam', ['BEPC', 'BAC'], label: 'Examen', choose: (_) {
            for (final k in ['series', 'language2', 'option']) {
              s.values.remove(k);
            }
          }),
          choices('status', ['Scolaire', 'Libre'], label: 'Statut'),
          action('Confirmer mon examen', () => go(s.exam == 'BAC' ? 8 : 9)),
        ];
      case 8:
        return [
          panel('Terminale',
              'Ces choix guident la révision. Les options du lycée restent à vérifier.'),
          choices('series', _series, label: 'Série'),
          choices('language2', ['Aucune', 'Espagnol', 'Allemand'],
              label: 'Seconde langue'),
          choices('option', ['Aucune', 'Arts plastiques', 'Éducation musicale'],
              label: 'Option de découverte'),
          action('Confirmer la série', () {
            s.values['exam'] = 'BAC';
            go(9);
          }),
        ];
      case 9:
        return goalForm(10);
      default:
        if (s.diagnostic.length == _pretest.length)
          return [
            panel('Diagnostic terminé',
                '${s.diagnostic.where((v) => v == 1).length} sur ${_pretest.length} réponses justes.'),
            action('Découvrir mon espace', () => go(11)),
            action('Recommencer', () {
              s.diagnostic.clear();
              refresh();
            }, secondary: true),
          ];
        final question = _pretest[s.diagnostic.length];
        return [
          LinearProgressIndicator(value: s.diagnostic.length / _pretest.length),
          panel('Question ${s.diagnostic.length + 1} sur ${_pretest.length}',
              question.$1),
          for (final option in question.$2.asMap().entries)
            action(option.value, () {
              s.diagnostic.add(option.key == question.$3 ? 1 : 0);
              notice(question.$4);
              refresh();
            }, secondary: true),
          action('Passer le diagnostic', () => go(11)),
        ];
    }
  }

  List<Widget> goalForm(int target) {
    final minutes = int.tryParse(s.value('minutes', '30')) ?? 0;
    return [
      field('mark', 'Objectif sur 20', number: true, initial: '14'),
      field('minutes', 'Minutes par séance',
          number: true, initial: '30', live: true),
      if (target == 15)
        choices('weeks', ['1', '2', '3', '4'], label: 'Horizon en semaines'),
      const Text('Mes jours de révision'),
      Wrap(spacing: 6, children: [
        for (final day in _days)
          FilterChip(
              label: Text(day),
              selected: s.days.contains(day),
              onSelected: (yes) {
                if (yes) {
                  s.days.add(day);
                } else {
                  s.days.remove(day);
                }
                refresh();
              })
      ]),
      field('difficulty', 'Notions difficiles', lines: 2),
      panel('Ma semaine',
          '${s.days.length} séances · ${minutes * s.days.length} min'),
      action('Valider le programme', () {
        final mark =
            double.tryParse(s.value('mark', '14').replaceAll(',', '.'));
        if (mark == null ||
            !mark.isFinite ||
            mark < 0 ||
            mark > 20 ||
            minutes < 1 ||
            minutes > 240 ||
            s.days.isEmpty) {
          return notice(
              'Choisis une cible de 0 à 20, une durée de 1 à 240 minutes et au moins un jour.');
        }
        final now = DateTime.now();
        s.agenda.removeWhere((date, title) =>
            date.isAfter(now) && title.startsWith('Programme ·'));
        for (int i = 0; i < 7 * int.parse(s.value('weeks', '1')); i++) {
          final date = DateTime(now.year, now.month, now.day + i, 18);
          if (date.isAfter(now) && s.days.contains(_days[date.weekday - 1])) {
            s.agenda.putIfAbsent(
                date, () => 'Programme · ${s.subject} · $minutes min');
          }
        }
        go(target);
      }),
    ];
  }
}
