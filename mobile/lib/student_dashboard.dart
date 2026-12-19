part of 'student.dart';

extension _Dashboard on _StudentState {
  List<Widget> dashboard() {
    final now = DateTime.now();
    final upcoming = s.agenda.keys.where((d) => d.isAfter(now)).toList()
      ..sort();
    switch (id) {
      case 11:
        final diagnostic = s.diagnostic.length == _pretest.length
            ? '${s.diagnostic.reduce((a, b) => a + b)} / ${_pretest.length}'
            : 'Niveau inconnu';
        return [
          panel('Bonjour ${s.name}',
              'Diagnostic · $diagnostic\n${s.attempts.where((a) => a.correct).length * 10} XP · ${s.attempts.length} essais',
              icon: Icons.waving_hand_outlined,
              child: action(
                  'Reprendre mes révisions',
                  () => s.history.isEmpty
                      ? go(21)
                      : resume(s.history.values.last))),
          if (s.results.isNotEmpty)
            tile(
                'Dernier quiz',
                '${s.results.last.title} · ${s.results.last.points}/${s.results.last.max}',
                () => go(16)),
          tile(
              'Ma prochaine séance',
              upcoming.isEmpty
                  ? 'Planifier ma semaine'
                  : '${_date(upcoming.first)} · ${s.agenda[upcoming.first]}',
              () => go(15)),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final n in [14, 16, 17, 18, 19, 20, 13, 152])
              link(n, n == 152 ? 'Laboratoire' : _titles[n])
          ]),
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
          if (s.exam == 'BAC') choices('series', _series, label: 'Série'),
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
            check('rememberGuest',
                'Mémoriser mes progrès et notes en mode invité sur cet appareil'),
          panel(
              'Confidentialité',
              s.saveProgress
                  ? 'Progrès, notes et brouillons locaux sans chiffrement. Toute personne ayant accès au stockage de cet appareil pourrait les lire. Évite les données sensibles.'
                  : 'Seuls les réglages visuels, la visite et les copies demandées restent sur cet appareil.'),
          if (account.id != null) progressControls(),
          action('Effacer mes données élève locales', () async {
            final yes = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                        title: const Text('Effacer ce profil local ?'),
                        content: const Text(
                            'Les résultats, notes, agenda et copies de cet espace seront supprimés. Le compte et sa sauvegarde distante restent sur le serveur.'),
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
                resetRoutes(11);
              }
            } catch (_) {
              if (mounted) notice('Erreur lors de l’effacement local.');
            }
          }, secondary: true),
          action('Copier mes résultats', () async {
            await Clipboard.setData(ClipboardData(
                text: jsonEncode({
              'profil': s.profile,
              'essais': [for (final a in s.attempts) a.summary],
              'quiz': [for (final result in s.results) result.json],
              'compositions': [for (final e in s.exams) e.grade]
            })));
            if (mounted) notice('Résultats copiés.');
          }),
          link(12, 'Gérer ma session'),
        ];
      case 14:
        return [
          check('mute', 'Masquer les rappels de séance'),
          for (final notice in [
            (21, 'Bienvenue', 'Cours disponibles'),
            (15, 'Programme', 'Vérifie tes prochaines séances'),
            (38, 'Révision', 'Retrouve les notions à retravailler')
          ])
            if (notice.$1 != 15 || !s.flags.contains('mute'))
              tile(notice.$2,
                  '${s.flags.contains('read${notice.$1}') ? 'Lu' : 'Nouveau'} · ${_date(now)} · ${notice.$3}',
                  () {
                s.flags.add('read${notice.$1}');
                go(notice.$1);
              },
                  icon: s.flags.contains('read${notice.$1}')
                      ? Icons.drafts_outlined
                      : Icons.mail_outline),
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
        final data = s.attempts
            .where((a) => now.difference(a.date).inDays < count)
            .toList();
        return [
          choices('period', ['7', '30', '90'], label: 'Période en jours'),
          if (data.isEmpty)
            panel('Pas encore de résultats d’exercices',
                'Fais une première tentative pour voir ta progression.')
          else
            panel('Réussite',
                '${data.where((a) => a.correct).length} bonnes réponses sur ${data.length} essais',
                child: LinearProgressIndicator(
                    value: data.where((a) => a.correct).length / data.length)),
          for (final subject in data.map((e) => e.item.subject).toSet())
            tile(subject,
                '${data.where((e) => e.item.subject == subject && e.correct).length} / ${data.where((e) => e.item.subject == subject).length} réponses justes',
                () {
              s.values['skill'] = subject;
              s.values.remove('offset');
              go(31);
            }),
          for (final result in s.results.reversed
              .where((r) => now.difference(r.date).inDays < count))
            panel(result.title,
                '${result.subject} · ${result.exam} · ${_date(result.date)} · ${result.points}/${result.max}'),
          link(38),
          link(40),
          link(31),
        ];
      case 17:
        return goalForm(15);
      case 18:
      case 39:
        final favorites = s.favorites.values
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
          if (s.history.isEmpty)
            const Text('Aucune activité dans cette session.'),
          for (final n in s.history.values.toList().reversed)
            tile(
                n.label,
                '${_date(n.date)} · ${TimeOfDay.fromDateTime(n.date).format(context)}',
                () => resume(n)),
          link(21),
        ];
      default:
        return [
          if (s.values.containsKey('offline'))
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
