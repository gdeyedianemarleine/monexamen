part of 'student.dart';

const _pretest = [
  ('3 × 7 = ?', ['10', '21', '27'], 1, '3 groupes de 7 donnent 21.'),
  (
    'Choisis le verbe correctement accordé.',
    ['Ils jouent', 'Ils joue', 'Ils joues'],
    0,
    'Le sujet « ils » est à la troisième personne du pluriel.'
  ),
  (
    'Un ampèremètre mesure…',
    ['une tension', 'une résistance', 'une intensité'],
    2,
    'L’intensité se mesure en ampères.'
  ),
];

// Transient handoff to E005 only. Never written to preferences.
({String owner, String code})? _issued;

extension _Access on _StudentState {
  Widget secretField() => TextField(
      controller: secret,
      obscureText: !revealed,
      enableSuggestions: false,
      autocorrect: false,
      decoration: InputDecoration(
          labelText: id == 6 ? 'Nouveau mot de passe' : 'Mot de passe',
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
  void finishTour(int target) {
    s.flags.add('visited');
    go(target);
  }

  Future<void> authenticate() async {
    if (busy) return;
    final alias = (draft['login'] ?? '').trim();
    final password = secret.text;
    final code = draft['code']?.trim() ?? '';
    secret.clear();
    if (!RegExp(r'^[A-Za-z0-9_-]{3,32}$').hasMatch(alias))
      return notice(
          'Choisis un identifiant de 3 à 32 lettres non accentuées, chiffres, tirets ou traits bas.');
    if (password.length < 10 || password.length > 128)
      return notice('Le mot de passe doit contenir de 10 à 128 caractères.');
    if (id == 4 && draft['consent'] != 'yes')
      return notice('Confirme les conditions de conservation locale.');
    if (id == 6 && code.isEmpty)
      return notice('Saisis ton code de récupération.');
    busy = true;
    refresh(save: false);
    try {
      await s.save();
      String? issued;
      if (id == 4) {
        issued = await account.register(alias, password);
      } else if (id == 6) {
        issued = await account.recover(alias, code, password);
      } else {
        await account.login(alias, password);
      }
      if (!mounted) return;
      if (issued != null) _issued = (owner: account.id!, code: issued);
      resetRoutes(issued == null ? 11 : 5);
    } catch (e) {
      if (!mounted) return;
      busy = false;
      notice(
          e is FormatException || e is TimeoutException || e is ClientException
              ? 'Service de connexion indisponible. Réessaie plus tard.'
              : e.toString().replaceFirst('Exception: ', ''));
      refresh(save: false);
    }
  }

  Future<void> logout() async {
    if (busy) return;
    busy = true;
    refresh(save: false);
    try {
      await s.save();
      await account.logout();
    } catch (_) {
      if (mounted) notice('Fermeture de la session distante non confirmée.');
    }
    if (!mounted) return;
    busy = false;
    if (account.id == null)
      resetRoutes(3);
    else
      refresh(save: false);
  }

  List<Widget> access() {
    switch (id) {
      case 1:
        return [
          panel(
              'MISSION BEPC & BAC',
              account.id != null
                  ? 'Session ouverte.'
                  : 'Bienvenue dans ton espace de révision.',
              icon: Icons.school_outlined),
          action(
              'Continuer',
              () => go(account.id != null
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
              step == 2 ? 'Créer un compte' : 'Suivant',
              () => step == 2
                  ? finishTour(4)
                  : pages.nextPage(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut)),
          action('Passer à la connexion', () => finishTour(3), secondary: true),
        ];
      case 3:
      case 4:
      case 6:
        if (account.id != null)
          return [
            panel('Session ouverte', 'Profil de ${s.name} sur cet appareil.'),
            link(11),
            action('Se déconnecter', busy ? null : logout),
          ];
        return [
          panel(
              id == 4
                  ? 'Un compte avec pseudonyme'
                  : id == 6
                      ? 'Retrouver mon compte'
                      : 'Retrouver mon espace',
              id == 6
                  ? 'Saisis le code unique reçu lors de la création de ton compte puis choisis un nouveau mot de passe.'
                  : 'Utilise un pseudonyme, jamais ton vrai nom. Les informations de connexion sont transmises au serveur. Les progrès restent sur cet appareil.',
              icon: Icons.lock_outline),
          field('login', 'Identifiant', local: true),
          if (id == 6)
            TextFormField(
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: const InputDecoration(
                  labelText: 'Code de récupération',
                  border: OutlineInputBorder()),
              onChanged: (v) => draft['code'] = v,
            ),
          secretField(),
          const Text(
              'Identifiant de 3 à 32 caractères (lettres sans accent, chiffres, - ou _). Mot de passe de 10 à 128 caractères.'),
          if (id == 4)
            CheckboxListTile(
                title: const Text(
                    'Je comprends que le profil et les réponses sont enregistrés sans chiffrement dans cet appareil.'),
                value: draft['consent'] == 'yes',
                onChanged: (v) {
                  draft['consent'] = v == true ? 'yes' : 'no';
                  refresh(save: false);
                }),
          action(
              id == 3
                  ? 'Se connecter'
                  : id == 4
                      ? 'Créer mon compte'
                      : 'Réinitialiser le mot de passe',
              busy ? null : authenticate),
          if (id == 3) ...[
            link(4),
            link(6, 'Mot de passe oublié ?'),
            link(11, 'Continuer sans compte')
          ] else
            link(3),
        ];
      case 5:
        if (recoveryCode == null)
          return [
            panel('Code de récupération',
                'Le code est affiché une fois à l’inscription ou après réinitialisation. Aucun SMS ni courriel n’est envoyé.'),
            link(account.id == null ? 4 : 11),
          ];
        return [
          panel('Conserve ce code en lieu sûr',
              'Ce code permet de remplacer ton mot de passe. Ne le communique à personne. Il disparaîtra en quittant cette page.',
              icon: Icons.key, child: SelectableText(recoveryCode!)),
          check('savedCode', 'J’ai conservé le code en lieu sûr'),
          action(
              'Poursuivre',
              s.flags.contains('savedCode')
                  ? () {
                      recoveryCode = null;
                      s.flags.remove('savedCode');
                      resetRoutes(7);
                    }
                  : null),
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
        final index = s.diagnostic.length;
        final question = _pretest[index];
        return [
          LinearProgressIndicator(value: s.diagnostic.length / _pretest.length),
          panel('Question ${s.diagnostic.length + 1} sur ${_pretest.length}',
              question.$1),
          for (final option in question.$2.asMap().entries)
            action(option.value, () {
              if (s.diagnostic.length != index) return;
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
        s.reminders.removeWhere((date) =>
            date.isAfter(now) &&
            (s.agenda[date]?.startsWith('Programme ·') ?? false));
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
