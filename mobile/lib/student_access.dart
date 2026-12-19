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
      textInputAction: TextInputAction.done,
      onSubmitted: (_) {
        if (id != 4 || draft['consent'] == 'yes') authenticate();
      },
      enableSuggestions: false,
      autocorrect: false,
      decoration: InputDecoration(
          labelText: id == 6 ? 'Nouveau mot de passe' : 'Mot de passe',
          prefixIcon: const Icon(Icons.lock_outline_rounded),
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
    if (offline && id <= 6 && id != 2) {
      final configured = study.exam.isNotEmpty;
      if (id == 1)
        return [
          const _StudyBanner('MISSION Intégrale',
              'Tes cours et tes documents sont sur cet appareil.',
              eyebrow: 'HORS LIGNE'),
          _Continue('Découvrir le parcours', () => finishTour(2)),
          link(11, 'Accéder au tableau de bord'),
          link(41, 'Ouvrir les annales'),
        ];
      if (id == 4)
        return [
          panel(
              'Un parcours sans compte',
              configured
                  ? 'Parcours actuel · ${study.label}'
                  : 'Choisis ton examen avant de définir tes objectifs.'),
          link(7, 'Sélectionner le niveau et la série'),
          link(9, 'Définir mon objectif'),
          link(10, 'Évaluer mes acquis'),
        ];
      if (id == 5)
        return [
          panel('Protéger ma vie privée',
              'Les notes et résultats sont conservés sur ce téléphone. Toute personne qui y a accès peut les consulter. Utilise le verrouillage de ton appareil et ne saisis aucune information personnelle.'),
          link(13, 'Gérer les données enregistrées'),
          link(28, 'Vérifier mes notes'),
        ];
      if (id == 6)
        return [
          panel('Retrouver mes activités',
              'Retrouve les éléments enregistrés dans ce parcours. Une désinstallation ou un effacement peut les supprimer définitivement.'),
          link(18, 'Mes favoris'),
          link(19, 'Parcours récent'),
          link(38, 'Reprendre mes erreurs'),
          link(40, 'Tentatives précédentes'),
        ];
      return [
        _StudyBanner(
          configured ? study.label : 'Mon parcours',
          'Cette édition fonctionne sans connexion ni compte distant.',
          eyebrow: 'SUR CET APPAREIL',
        ),
        _Continue(configured ? 'Reprendre les révisions' : 'Choisir mon examen',
            () => finishTour(configured ? 11 : 7)),
        if (configured) link(7, 'Modifier mon parcours'),
        panel('Profil local',
            'Aucun mot de passe ni code de récupération. Les données locales ne sont pas synchronisées. Une suppression des données de l’application peut les effacer. Sur un appareil partagé, les autres utilisateurs peuvent les consulter.',
            icon: Icons.phone_android_rounded),
        link(2, 'Découvrir les activités'),
        link(100, 'Aide hors ligne'),
      ];
    }
    switch (id) {
      case 1:
        return [
          _StudyBanner(
              'MISSION BEPC & BAC',
              account.id != null
                  ? 'Session ouverte.'
                  : 'Bienvenue dans ton espace de révision.',
              eyebrow: 'BIENVENUE'),
          _Continue(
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
              step == 2
                  ? (offline ? 'Choisir mon examen' : 'Créer un compte')
                  : 'Suivant',
              () => step == 2
                  ? finishTour(offline ? 7 : 4)
                  : MediaQuery.disableAnimationsOf(context)
                      ? pages.jumpToPage(step + 1)
                      : pages.nextPage(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut)),
          action(offline ? 'Passer la découverte' : 'Passer à la connexion',
              () => finishTour(offline ? 7 : 3),
              secondary: true),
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
          _StudyBanner(
              id == 4
                  ? 'Un compte avec pseudonyme'
                  : id == 6
                      ? 'Retrouver mon compte'
                      : 'Retrouver mon espace',
              id == 6
                  ? 'Saisis le code unique reçu lors de la création de ton compte puis choisis un nouveau mot de passe.'
                  : 'Utilise un pseudonyme, jamais ton vrai nom.',
              badge: 'access',
              eyebrow: id == 6
                  ? 'RÉCUPÉRATION'
                  : id == 4
                      ? 'INSCRIPTION'
                      : 'CONNEXION'),
          Card(
              margin: EdgeInsets.zero,
              child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                            key: const ValueKey('login'),
                            initialValue: draft['login'],
                            enableSuggestions: false,
                            autocorrect: false,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                                labelText: 'Identifiant',
                                prefixIcon: Icon(Icons.person_outline_rounded)),
                            onChanged: (value) => draft['login'] = value),
                        const SizedBox(height: 16),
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
                        if (id == 6) const SizedBox(height: 16),
                        secretField(),
                        const SizedBox(height: 10),
                        const Text(
                            'Identifiant de 3 à 32 caractères (lettres sans accent, chiffres, - ou _). Mot de passe de 10 à 128 caractères.',
                            style: TextStyle(fontSize: 12, height: 1.5)),
                        if (id == 4)
                          CheckboxListTile(
                              title: const Text(
                                  'Je comprends que le profil et les réponses sont enregistrés sans chiffrement dans cet appareil.'),
                              value: draft['consent'] == 'yes',
                              onChanged: (v) {
                                draft['consent'] = v == true ? 'yes' : 'no';
                                refresh(save: false);
                              }),
                        const SizedBox(height: 16),
                        _Continue(
                            id == 3
                                ? 'Se connecter'
                                : id == 4
                                    ? 'Créer mon compte'
                                    : 'Réinitialiser le mot de passe',
                            busy ? null : authenticate,
                            loading: busy),
                        if (id == 3)
                          TextButton(
                              onPressed: () => go(6),
                              child: const Text('Mot de passe oublié ?')),
                      ]))),
          const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.privacy_tip_outlined, size: 18),
            SizedBox(width: 8),
            Expanded(
                child: Text(
                    'Les informations de connexion sont transmises au serveur. Tes progrès restent sur cet appareil sauf sauvegarde volontaire.',
                    style: TextStyle(fontSize: 12, height: 1.45)))
          ]),
          if (id == 3) ...[link(4), link(11, 'Continuer sans compte')] else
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
            _StudyBanner('Diagnostic terminé',
                '${s.diagnostic.where((v) => v == 1).length} sur ${_pretest.length} réponses justes.',
                badge: 'success'),
            action('Découvrir mon espace', () => go(11)),
            action('Recommencer', () {
              s.diagnostic.clear();
              refresh();
            }, secondary: true),
          ];
        final index = s.diagnostic.length;
        final question = _pretest[index];
        return [
          _Prompt('Question ${index + 1} sur ${_pretest.length}', question.$1,
              position: index + 1, total: _pretest.length),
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

const _ink = Color(0xff162348);
const _indigo = Color(0xff5145cd);
const _jade = Color(0xff08776e);
const _gold = Color(0xffffc95e);

Duration _motion(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Duration(milliseconds: ms);

/// Une chouette étudiante, dessinée à l’échelle du bandeau, avec des détails
/// différents pour l’accueil, l’accès au compte et les bilans.
class _Scholar extends CustomPainter {
  const _Scholar(this.badge);
  final String badge;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 156, size.height / 156);
    final brush = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void fill(Path path, Color color) => canvas.drawPath(
        path,
        brush
          ..style = PaintingStyle.fill
          ..color = color);
    void oval(double x, double y, double w, double h, Color c) =>
        canvas.drawOval(
            Rect.fromCenter(center: Offset(x, y), width: w, height: h),
            brush
              ..style = PaintingStyle.fill
              ..color = c);
    void line(Offset a, Offset b, double width, Color c) => canvas.drawLine(
        a,
        b,
        brush
          ..color = c
          ..strokeWidth = width
          ..style = PaintingStyle.stroke);
    void star(double x, double y, double r) {
      fill(
          Path()
            ..moveTo(x, y - r)
            ..quadraticBezierTo(x + 1, y - 1, x + r * .8, y)
            ..quadraticBezierTo(x + 1, y + 1, x, y + r)
            ..quadraticBezierTo(x - 1, y + 1, x - r * .8, y)
            ..quadraticBezierTo(x - 1, y - 1, x, y - r),
          _gold);
    }

    const snow = Color(0xfff8fbff),
        aqua = Color(0xff72e7dc),
        iris = Color(0xffb2b5ff);
    oval(77, 78, 126, 126, const Color(0x20ffffff));
    oval(77, 141, 101, 13, const Color(0x33111a41));
    star(20, 43, 10);
    star(142, 76, 8);
    star(111, 13, 5);
    oval(12, 97, 5, 5, aqua);
    oval(131, 30, 6, 6, aqua);
    // Silhouette, ventre et ailes.
    oval(78, 94, 90, 91, _ink);
    oval(78, 104, 64, 65, aqua);
    for (final x in [61.0, 76.0, 91.0]) {
      line(Offset(x - 3, 100), Offset(x, 103), 3, _jade);
      line(Offset(x, 103), Offset(x + 3, 100), 3, _jade);
    }
    for (final right in [false, true]) {
      canvas.save();
      if (right) {
        canvas.translate(156, 0);
        canvas.scale(-1, 1);
      }
      fill(
          Path()
            ..moveTo(48, 82)
            ..quadraticBezierTo(20, 90, 22, 123)
            ..quadraticBezierTo(49, 118, 48, 82),
          const Color(0xff303b81));
      fill(
          Path()
            ..moveTo(33, 63)
            ..lineTo(31, 32)
            ..lineTo(68, 50)
            ..close(),
          _ink);
      canvas.restore();
    }
    oval(78, 67, 98, 69, _ink);
    for (final x in [57.0, 99.0]) {
      oval(x, 69, 49, 48, snow);
      oval(x, 69, 42, 42, _gold);
      oval(x, 69, 36, 36, snow);
      if (badge == 'success') {
        canvas.drawArc(
            Rect.fromCenter(center: Offset(x, 73), width: 16, height: 14),
            3.38,
            2.66,
            false,
            brush
              ..strokeWidth = 4
              ..style = PaintingStyle.stroke
              ..color = _ink);
      } else {
        oval(x - 2, 69, 17, 21, _ink);
        oval(x - 5, 65, 6, 6, snow);
      }
    }
    fill(
        Path()
          ..moveTo(70, 80)
          ..lineTo(86, 80)
          ..lineTo(78, 91)
          ..close(),
        const Color(0xffff9343));
    // Mortier et pompon.
    fill(
        Path()
          ..moveTo(50, 26)
          ..lineTo(106, 26)
          ..lineTo(106, 46)
          ..quadraticBezierTo(77, 38, 50, 46)
          ..close(),
        const Color(0xff303b81));
    fill(
        Path()
          ..moveTo(21, 27)
          ..lineTo(76, 9)
          ..lineTo(134, 27)
          ..lineTo(76, 42)
          ..close(),
        _ink);
    line(const Offset(76, 26), const Offset(126, 33), 2.5, _gold);
    line(const Offset(126, 33), const Offset(126, 54), 2.5, _gold);
    oval(126, 55, 7, 12, _gold);
    if (badge == 'access') {
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(65, 99, 26, 25), const Radius.circular(12)),
          brush
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6
            ..color = snow);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(54, 110, 48, 33), const Radius.circular(7)),
          brush
            ..style = PaintingStyle.fill
            ..color = _gold);
      oval(78, 123, 8, 8, _ink);
      line(const Offset(78, 125), const Offset(78, 132), 4, _ink);
    } else if (badge == 'success') {
      oval(78, 122, 46, 46, _gold);
      oval(78, 122, 36, 36, const Color(0xffffa744));
      line(const Offset(67, 122), const Offset(75, 129), 5, snow);
      line(const Offset(75, 129), const Offset(89, 114), 5, snow);
      star(29, 134, 9);
      star(130, 110, 9);
    } else {
      for (final right in [false, true]) {
        canvas.save();
        if (right) {
          canvas.translate(156, 0);
          canvas.scale(-1, 1);
        }
        fill(
            Path()
              ..moveTo(30, 104)
              ..lineTo(78, 115)
              ..lineTo(78, 146)
              ..lineTo(30, 135)
              ..close(),
            iris);
        fill(
            Path()
              ..moveTo(35, 99)
              ..quadraticBezierTo(60, 99, 78, 112)
              ..lineTo(78, 142)
              ..quadraticBezierTo(59, 131, 35, 130)
              ..close(),
            snow);
        for (final y in [110.0, 118.0])
          line(Offset(44, y), Offset(68, y + 5), 2.5, iris);
        oval(33, 118, 13, 21, _ink);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_Scholar oldDelegate) => oldDelegate.badge != badge;
}

class _StudyBanner extends StatelessWidget {
  const _StudyBanner(this.title, this.description,
      {this.badge = 'book', this.eyebrow, this.child});
  final String title, description, badge;
  final String? eyebrow;
  final Widget? child;
  @override
  Widget build(BuildContext context) {
    final teal = badge == 'success';
    return Container(
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: teal
                    ? const [Color(0xff06595f), _jade]
                    : const [Color(0xff282360), _indigo])),
        padding: const EdgeInsets.all(19),
        child: LayoutBuilder(builder: (context, space) {
          final compact = space.maxWidth < 218 ||
              MediaQuery.textScalerOf(context).scale(16) > 23;
          final side = compact
              ? 80.0
              : (space.maxWidth * .36).clamp(92.0, 148.0).toDouble();
          final art = ExcludeSemantics(
              child: TweenAnimationBuilder<double>(
                  duration: _motion(context, 460),
                  curve: Curves.easeOutCubic,
                  tween: Tween(begin: 0.0, end: 1.0),
                  builder: (context, t, child) => Transform.translate(
                      offset: Offset(0, 10 * (1 - t)),
                      child:
                          Transform.rotate(angle: (t - 1) * .12, child: child)),
                  child: RepaintBoundary(
                      child: CustomPaint(
                          size: Size.square(side), painter: _Scholar(badge)))));
          final heading =
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (eyebrow != null) ...[
              Text(eyebrow!,
                  style: const TextStyle(
                      color: _gold,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w800,
                      fontSize: 11)),
              const SizedBox(height: 7)
            ],
            Text(title,
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: space.maxWidth > 380 ? 26 : 21,
                    letterSpacing: -.5,
                    height: 1.18,
                    color: Colors.white)),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 7),
              Text(description,
                  style: const TextStyle(
                      color: Color(0xfff3f3ff), height: 1.4, fontSize: 14))
            ]
          ]);
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (compact) ...[Center(child: art), heading] else
                  Row(children: [
                    Expanded(child: heading),
                    const SizedBox(width: 6),
                    art
                  ]),
                if (child != null) ...[const SizedBox(height: 14), child!]
              ]);
        }));
  }
}

/// Commande principale avec état d’attente et retour tactile natif.
class _Continue extends StatelessWidget {
  const _Continue(this.label, this.onPressed,
      {this.onDark = false, this.loading = false});
  final String label;
  final VoidCallback? onPressed;
  final bool onDark, loading;
  @override
  Widget build(BuildContext context) => FilledButton(
      style: FilledButton.styleFrom(
          backgroundColor: onDark ? _gold : _indigo,
          foregroundColor: onDark ? _ink : Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
      onPressed: onPressed,
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Flexible(
            child: Text(label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 15))),
        const SizedBox(width: 10),
        if (loading)
          const SizedBox.square(
              dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
        else
          const Icon(Icons.arrow_forward_rounded, size: 20)
      ]));
}
