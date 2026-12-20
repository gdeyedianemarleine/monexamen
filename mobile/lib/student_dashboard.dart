part of 'student.dart';

extension _Dashboard on _StudentState {
  List<(int, String, String)> get _inbox => [
        (21, 'Bienvenue', 'Cours disponibles'),
        if (!s.flags.contains('mute'))
          (15, 'Programme', 'Vérifie tes prochaines séances'),
        (38, 'Révision', 'Retrouve les notions à retravailler')
      ];

  Future<void> eraseAccount() async {
    String password = '';
    final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Supprimer définitivement ce compte ?'),
                content: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text(
                      'Le profil, les sessions, les liens, les classes créées, les tickets et la sauvegarde seront supprimés. Les autres appareils peuvent garder des copies locales. Les traces comptables restent conservées séparément.'),
                  TextField(
                      obscureText: true,
                      enableSuggestions: false,
                      autocorrect: false,
                      onChanged: (v) => password = v,
                      decoration: const InputDecoration(
                          labelText: 'Mot de passe actuel'))
                ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Annuler')),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Supprimer définitivement'))
                ]));
    if (confirm != true || !mounted || !s.current) return;
    busy = true;
    refresh(save: false);
    try {
      await account.erase(password);
      try {
        await s.erase();
      } catch (_) {
        if (mounted)
          notice(
              'Compte supprimé. Efface les données locales depuis les réglages de ton appareil.');
      }
      _activeSession = null;
      if (mounted) resetRoutes(0);
    } catch (_) {
      if (mounted) {
        busy = false;
        refresh(save: false);
        notice(
            'Suppression non confirmée. Vérifie le mot de passe et la connexion.');
      }
    } finally {
      password = '';
    }
  }

  List<Widget> dashboard() {
    final history = s.history.values.where(inTrack).toList();
    final attempts = s.attempts.where(attemptInTrack).toList();
    final scores = s.results
        .where((r) =>
            !scoped ||
            r.exam == study.exam &&
                (!offline ||
                    (r.series != null
                        ? r.series == study.series
                        : _courses.any((c) =>
                            c['level'] == r.exam &&
                            c['subject'] == r.subject &&
                            c['title'] == r.title))))
        .toList();
    final now = DateTime.now();
    final upcoming = s.agenda.keys.where((d) => d.isAfter(now)).toList()
      ..sort();
    switch (id) {
      case 11:
        final diagnostic = s.diagnostic.length == _pretest.length
            ? '${s.diagnostic.reduce((a, b) => a + b)} / ${_pretest.length}'
            : 'Niveau inconnu';
        final hits = attempts.where((a) => a.correct).length;
        final unread =
            _inbox.where((item) => !s.flags.contains('read${item.$1}')).length;
        return [
          _StudyBanner(
              'Bonjour ${s.name}',
              history.isEmpty
                  ? 'Choisis une matière pour commencer.'
                  : history.last.label,
              eyebrow: 'OBJECTIF  ·  ${s.profile}',
              child: _Continue('Reprendre mes révisions',
                  () => history.isEmpty ? go(21) : resume(history.last),
                  onDark: true)),
          _Stats(items: [
            (
              Icons.auto_awesome_rounded,
              '${hits * 10} XP',
              'Exercices',
              _indigo
            ),
            (Icons.task_alt_rounded, '${attempts.length}', 'Essais', _jade),
            (
              Icons.flag_rounded,
              diagnostic,
              'Diagnostic',
              const Color(0xff935412)
            ),
          ]),
          if (scores.isNotEmpty)
            _Shortcut(
                'Dernier quiz',
                '${scores.last.title} · ${scores.last.points}/${scores.last.max}',
                Icons.fact_check_outlined,
                _jade,
                () => go(16)),
          _Shortcut(
              'Ma prochaine séance',
              upcoming.isEmpty
                  ? 'Planifier ma semaine'
                  : '${_date(upcoming.first)} · ${TimeOfDay.fromDateTime(upcoming.first).format(context)} · ${s.agenda[upcoming.first]}',
              Icons.event_note_rounded,
              _indigo,
              () => go(15)),
          Row(children: [
            const Expanded(
                child: Text('Mes raccourcis',
                    style:
                        TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
            Badge.count(
                count: unread,
                isLabelVisible: unread > 0,
                child: IconButton(
                    tooltip: 'Boîte de réception',
                    onPressed: () => go(14),
                    icon: const Icon(Icons.notifications_none_rounded))),
          ]),
          LayoutBuilder(builder: (context, c) {
            final columns = MediaQuery.textScalerOf(context).scale(16) > 21 ||
                    c.maxWidth < 290
                ? 1
                : c.maxWidth > 580
                    ? 3
                    : 2;
            return Wrap(spacing: 10, runSpacing: 10, children: [
              for (final item in const [
                (16, Icons.insights_rounded),
                (17, Icons.track_changes_rounded),
                (152, Icons.science_outlined),
                (18, Icons.bookmarks_outlined),
                (19, Icons.history_rounded),
                (20, Icons.download_for_offline_outlined),
                (14, Icons.notifications_outlined),
                (13, Icons.tune_rounded)
              ])
                SizedBox(
                    width: (c.maxWidth - 10 * (columns - 1)) / columns,
                    child: _Shortcut(
                        item.$1 == 152 ? 'Laboratoire' : _titles[item.$1],
                        '',
                        item.$2,
                        item.$1.isOdd ? _indigo : _jade,
                        () => go(item.$1))),
            ]);
          }),
          action('Actualiser', refresh, secondary: true),
        ];
      case 12:
        return [
          Center(
              child: CircleAvatar(
                  radius: 32,
                  child: Text(s.value('alias').trim().isEmpty
                      ? 'M'
                      : s
                          .value('alias')
                          .trim()
                          .characters
                          .first
                          .toUpperCase()))),
          field('alias', 'Surnom sur cet appareil', live: true),
          const Text(
              'N’utilise pas ton nom complet. Le surnom n’affecte pas ton identifiant de connexion.'),
          if (!scoped && s.exam == 'BAC')
            choices('series', _series, label: 'Série'),
          action('Enregistrer mon profil', () => go(11)),
          link(7),
          link(13),
          if (account.id != null)
            action('Se déconnecter', busy ? null : logout, secondary: true)
          else
            link(3),
        ];
      case 13:
        return [
          check('dark', 'Mode sombre', after: persist),
          check('contrast', 'Contraste renforcé', after: persist),
          choices('language', ['Français'], label: 'Langue'),
          if (account.id == null)
            check(
                'rememberGuest',
                offline
                    ? 'Mémoriser aussi mes notes, mes essais et ma position dans les leçons'
                    : 'Mémoriser mes progrès et notes en mode invité sur cet appareil'),
          panel(
              'Confidentialité',
              offline
                  ? 'Cet appareil conserve ton parcours, les 200 derniers bilans de jeux et évaluations, les favoris et les 60 derniers cours consultés. Ces données locales ne sont pas chiffrées.'
                  : s.saveProgress
                      ? 'Progrès, notes et brouillons locaux sans chiffrement. Toute personne ayant accès au stockage de cet appareil pourrait les lire. Évite les données sensibles.'
                      : 'Seuls les réglages visuels, la visite et les copies demandées restent sur cet appareil.'),
          panel(
              'Qui peut voir mes données ?',
              offline
                  ? 'Les autres utilisateurs de cet appareil peuvent consulter ces informations. N’y inscris aucune donnée sensible. Aucun compte en ligne n’est nécessaire.'
                  : 'Utilise un pseudonyme. Les comptes, sauvegardes volontaires et tickets sont traités par Vercel et stockés sur Neon à Francfort. Une association famille ou classe peut partager les résultats sauvegardés. Vérifie le destinataire avant de donner un code et retire les accès inutiles. Évite toute information privée dans tes messages.'),
          if (account.id != null) progressControls(),
          if (account.id != null)
            action('Supprimer mon compte', busy ? null : eraseAccount,
                secondary: true),
          action('Effacer mes données élève locales', () async {
            final yes = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                        title: const Text('Effacer ce profil local ?'),
                        content: const Text(offline
                            ? 'Le parcours, les bilans, les favoris, les notes, l’agenda et les copies de cet espace seront effacés. Les brouillons du studio local sont gérés séparément.'
                            : 'Les résultats, notes, agenda et copies de cet espace seront supprimés. Le compte et sa sauvegarde distante restent sur le serveur.'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Annuler')),
                          TextButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Effacer')),
                        ]));
            if (yes != true || !mounted) return;
            try {
              await s.erase();
              if (mounted) {
                _activeSession = null;
                if (offline) study.clear();
                resetRoutes(offline ? 0 : 11);
              }
            } catch (_) {
              if (mounted) notice('Erreur lors de l’effacement local.');
            }
          }, secondary: true),
          action('Copier mes résultats', () async {
            await Clipboard.setData(ClipboardData(
                text: jsonEncode({
              'profil': s.profile,
              if (offline) 'bilans': study.results,
              'essais': [for (final a in s.attempts) a.summary],
              'quiz': [for (final result in s.results) result.json],
              'compositions': [for (final e in s.exams) e.grade]
            })));
            if (mounted) notice('Résultats copiés.');
          }),
          link(12, offline ? 'Mon profil' : 'Gérer ma session'),
        ];
      case 14:
        final unread =
            _inbox.where((item) => !s.flags.contains('read${item.$1}')).length;
        return [
          _StudyBanner(
              unread == 0
                  ? 'Tout est lu'
                  : unread == 1
                      ? '1 nouveauté'
                      : '$unread nouveautés',
              'Retrouve ici tes rappels dans l’application.',
              badge: unread == 0 ? 'success' : 'book'),
          Card(
              margin: EdgeInsets.zero,
              child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: check('mute', 'Masquer les rappels de séance'))),
          if (unread > 0)
            Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                    icon: const Icon(Icons.done_all_rounded),
                    label: const Text('Tout marquer comme lu'),
                    onPressed: () {
                      for (final item in _inbox) {
                        s.flags.add('read${item.$1}');
                      }
                      refresh();
                    })),
          for (final item in _inbox)
            _Shortcut(
                item.$2,
                '${s.flags.contains('read${item.$1}') ? 'Lu' : 'Nouveau'} · ${item.$3}',
                s.flags.contains('read${item.$1}')
                    ? Icons.drafts_outlined
                    : Icons.mark_email_unread_rounded,
                s.flags.contains('read${item.$1}')
                    ? const Color(0xff56627a)
                    : _indigo, () {
              s.flags.add('read${item.$1}');
              go(item.$1);
            }),
        ];
      case 15:
        final planned = DateTime.tryParse(draft['date'] ?? '') ??
            DateTime(now.year, now.month, now.day + 1, 18);
        return [
          for (final date in upcoming)
            tile(
                '${_date(date)} · ${TimeOfDay.fromDateTime(date).format(context)}',
                '${s.agenda[date]}${s.reminders.contains(date) ? ' · Rappel' : ''}',
                () async {
              final moved = await pickSlot(date);
              if (moved == null || moved == date || !mounted) return;
              if (s.agenda.containsKey(moved))
                return notice('Ce créneau est occupé.');
              s.agenda[moved] = s.agenda.remove(date)!;
              if (s.reminders.remove(date)) s.reminders.add(moved);
              refresh();
            }, icon: Icons.edit_calendar_outlined),
          field('session', 'Titre de la séance', local: true),
          field('length', 'Durée en minutes',
              local: true, number: true, initial: '30'),
          action(
              '${_date(planned)} · ${TimeOfDay.fromDateTime(planned).format(context)}',
              () async {
            final slot = await pickSlot(planned);
            if (slot != null) {
              draft['date'] = slot.toIso8601String();
              refresh();
            }
          }, secondary: true),
          check('remind', 'Marquer un rappel dans cet agenda'),
          action('Ajouter la séance', () {
            final minutes = int.tryParse(draft['length'] ?? '30') ?? 0;
            if ((draft['session'] ?? '').trim().isEmpty ||
                minutes < 1 ||
                minutes > 240 ||
                s.agenda.containsKey(planned) ||
                !planned.isAfter(DateTime.now()))
              return notice(
                  'Vérifie le titre, la durée et le créneau disponible.');
            s.agenda[planned] = '${draft['session']} · $minutes min';
            if (s.flags.contains('remind')) s.reminders.add(planned);
            refresh();
          }),
          link(17),
        ];
      case 16:
        final count = int.parse(s.value('period', '7'));
        final data = attempts
            .where((a) => now.difference(a.date).inDays < count)
            .toList();
        return [
          choices('period', ['7', '30', '90'], label: 'Période en jours'),
          if (live) ...[
            if (scores.isEmpty)
              const Text(
                  'À la fin de chaque leçon, enregistre ton résultat pour le retrouver ici.'),
            link(21, 'Ouvrir les leçons'),
            link(13, 'Gérer mes sauvegardes'),
          ] else if (data.isEmpty)
            _StudyBanner('Pas encore de résultats d’exercices',
                'Fais une première tentative pour voir ta progression.',
                child: _Continue('Commencer un exercice', () => go(31),
                    onDark: true))
          else
            _ProgressSummary(data),
          for (final subject in data.map((e) => e.item.subject).toSet())
            tile(subject,
                '${data.where((e) => e.item.subject == subject && e.correct).length} / ${data.where((e) => e.item.subject == subject).length} réponses justes',
                () {
              s.values['skill'] = subject;
              s.values.remove('offset');
              go(31);
            }),
          for (final result in scores.reversed
              .where((r) => now.difference(r.date).inDays < count))
            panel(result.title,
                '${result.subject} · ${result.exam} · ${_date(result.date)} · ${result.points}/${result.max}'),
          if (!live) ...[link(38), link(40), link(31)],
        ];
      case 17:
        return goalForm(15);
      case 18:
      case 39:
        final favorites = s.favorites.values
            .where(inTrack)
            .where((n) =>
                (id != 39 || n.id == 34 || n.id == 35) &&
                matches('favSearch', n.label))
            .toList();
        return [
          field('favSearch', 'Chercher dans mes favoris', live: true),
          if (favorites.isEmpty) const Text('Aucun favori correspondant.'),
          for (final n in favorites)
            Card(
                child: ListTile(
                    title: Text(n.label),
                    onTap: () => resume(n),
                    trailing: IconButton(
                        tooltip: 'Retirer',
                        icon: const Icon(Icons.bookmark_remove_outlined),
                        onPressed: () {
                          s.favorites.remove(n.key);
                          refresh();
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content: const Text('Favori retiré'),
                              action: SnackBarAction(
                                  label: 'Annuler',
                                  onPressed: () {
                                    s.favorites[n.key] = n;
                                    refresh();
                                  })));
                        }))),
          link(id == 39 ? 31 : 21),
        ];
      case 19:
        return [
          if (history.isEmpty)
            const Text('Aucune activité dans cette session.'),
          for (final n in history.reversed)
            tile(
                n.label,
                '${_date(n.date)} · ${TimeOfDay.fromDateTime(n.date).format(context)}',
                () => resume(n)),
          link(21),
        ];
      default:
        return [
          if (s.values.containsKey('offline') &&
              (!scoped || s.value('offline').startsWith('${study.label} · ')))
            panel(
                'Copie prête · ${utf8.encode(s.value('offline')).length} octets',
                s.value('offline'),
                child: action('Effacer la copie', () async {
                  final prefs = await SharedPreferences.getInstance();
                  if (await prefs.remove(s.archiveKey)) {
                    s.values.remove('offline');
                    refresh();
                  }
                }, secondary: true))
          else
            const Text('Aucune annale enregistrée sur cet appareil.'),
          link(48),
          link(151, 'Cours disponibles hors ligne'),
        ];
    }
  }

  Future<DateTime?> pickSlot(DateTime slot) async {
    final now = DateTime.now();
    final day = await showDatePicker(
        context: context,
        initialDate: slot,
        firstDate: now,
        lastDate: DateTime(now.year + 5));
    if (day == null || !mounted) return null;
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(slot));
    if (time == null || !mounted) return null;
    final result =
        DateTime(day.year, day.month, day.day, time.hour, time.minute);
    if (result.isBefore(DateTime.now())) {
      notice('Choisis une heure à venir.');
      return null;
    }
    return result;
  }
}

class _Stats extends StatelessWidget {
  final List<(IconData, String, String, Color)> items;
  const _Stats({required this.items});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final wide =
            MediaQuery.textScalerOf(context).scale(16) > 21 || c.maxWidth < 285;
        final metrics = [
          for (final item in items)
            Container(
                width: wide ? c.maxWidth : (c.maxWidth - 16) / 3,
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 14),
                decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                        color: Theme.of(context)
                            .colorScheme
                            .outlineVariant
                            .withValues(alpha: .5))),
                child: Column(children: [
                  Icon(item.$1,
                      size: 23,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? _gold
                          : item.$4),
                  const SizedBox(height: 7),
                  Text(item.$2,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: item.$2.length < 9 ? 18 : 14,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(item.$3, style: const TextStyle(fontSize: 12))
                ]))
        ];
        if (wide) return Column(spacing: 8, children: metrics);
        return IntrinsicHeight(
            child: Row(
                spacing: 8,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: metrics));
      });
}

class _Shortcut extends StatelessWidget {
  const _Shortcut(this.title, this.detail, this.icon, this.tone, this.tap);
  final String title, detail;
  final IconData icon;
  final Color tone;
  final VoidCallback tap;
  @override
  Widget build(BuildContext context) {
    final compact = detail.isEmpty;
    final symbol = Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
            color: Color.alphaBlend(tone.withValues(alpha: .1), Colors.white),
            borderRadius: BorderRadius.circular(13)),
        child: Icon(icon, color: tone, size: 23));
    final text = Text(title,
        style: TextStyle(
            fontSize: compact ? 14 : 16, fontWeight: FontWeight.w700));
    return Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
            onTap: tap,
            child: Padding(
                padding: const EdgeInsets.all(14),
                child: compact
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  symbol,
                                  const Icon(Icons.north_east_rounded, size: 16)
                                ]),
                            const SizedBox(height: 10),
                            text
                          ])
                    : Row(children: [
                        symbol,
                        const SizedBox(width: 13),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              text,
                              const SizedBox(height: 3),
                              Text(detail,
                                  style: const TextStyle(
                                      fontSize: 14, height: 1.4))
                            ])),
                        const SizedBox(width: 8),
                        const Icon(Icons.chevron_right_rounded, size: 21)
                      ]))));
  }
}

class _ProgressSummary extends StatelessWidget {
  final List<_Attempt> attempts;
  const _ProgressSummary(this.attempts);
  @override
  Widget build(BuildContext context) {
    final hits = attempts.where((a) => a.correct).length;
    final ratio = hits / attempts.length;
    return Card(
        margin: EdgeInsets.zero,
        child: Padding(
            padding: const EdgeInsets.all(18),
            child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 18,
                runSpacing: 14,
                children: [
                  SizedBox.square(
                      dimension: 84,
                      child: Stack(alignment: Alignment.center, children: [
                        Positioned.fill(
                            child: TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0.0, end: ratio),
                                duration: _motion(context, 600),
                                curve: Curves.easeOutCubic,
                                builder: (context, t, _) =>
                                    CircularProgressIndicator(
                                        value: t,
                                        backgroundColor:
                                            const Color(0xffddecf1),
                                        strokeCap: StrokeCap.round,
                                        strokeWidth: 8,
                                        color: _jade))),
                        Text('${(ratio * 100).round()} %',
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 16))
                      ])),
                  ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 190),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Réussite',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 18)),
                            Text(
                                '$hits bonnes réponses sur ${attempts.length} essais'),
                          ]))
                ])));
  }
}
