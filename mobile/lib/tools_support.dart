part of 'tools.dart';

/// Keep unsent text out of SharedPreferences and the demonstration session.
class _SupportPanel extends StatefulWidget {
  const _SupportPanel({required this.panel});
  final _Panel panel;
  @override
  State<_SupportPanel> createState() => _SupportPanelState();
}

class _SupportTicket {
  _SupportTicket(Map<String, dynamic> data)
      : id = data['id'] as String,
        subject = data['subject'] as String,
        message = data['message'] as String,
        reply = data['reply'] as String,
        status = data['status'] as String,
        updated = DateTime.parse(data['updatedAt'] as String).toUtc() {
    if (id.isEmpty ||
        subject.isEmpty ||
        message.isEmpty ||
        !const ['open', 'closed'].contains(status)) {
      throw const FormatException();
    }
  }
  final String id, subject, message, reply, status;
  final DateTime updated;
}

class _SupportPanelState extends State<_SupportPanel> {
  final owner = account.id;
  final subject = TextEditingController();
  final message = TextEditingController();
  List<_SupportTicket>? tickets;
  bool busy = false, more = false;
  String? confirmDelete;
  String notice = '';
  bool error = false, needsLogin = false;

  @override
  void initState() {
    super.initState();
    if (owner != null) _request('list');
  }

  @override
  void dispose() {
    subject.dispose();
    message.dispose();
    super.dispose();
  }

  Future<void> _request(String action, {String? id}) async {
    if (busy || owner == null || account.id != owner) return;
    final title = subject.text.trim(), body = message.text.trim();
    if (action == 'create' &&
        (title.isEmpty ||
            title.runes.length > 100 ||
            body.isEmpty ||
            body.runes.length > 2000)) {
      setState(() {
        error = true;
        notice =
            'Indique un sujet de 1 à 100 caractères et un message de 1 à 2 000 caractères.';
      });
      return;
    }
    setState(() {
      busy = true;
      error = false;
      needsLogin = false;
      notice = '';
      confirmDelete = null;
    });
    try {
      final response = await account.support(body: {
        'action': action,
        if (action == 'create') ...{'subject': title, 'message': body},
        if (action == 'delete') 'id': id,
      });
      if (!mounted || owner != account.id) return;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        error = true;
        needsLogin = response.statusCode == 401 || response.statusCode == 403;
        if (needsLogin) {
          tickets = null;
          more = false;
        }
        notice = switch (response.statusCode) {
          401 ||
          403 =>
            'Session non reconnue. Reconnecte-toi pour accéder à tes demandes.',
          409 =>
            'Limite atteinte. Tu peux garder 5 demandes ouvertes et 50 au total. Attends une réponse ou supprime une ancienne demande.',
          429 => 'Trop de requêtes. Réessaie dans quelques instants.',
          404 => 'Demande introuvable. Actualise la liste.',
          400 || 422 => 'Demande refusée. Vérifie le sujet et le message.',
          _ => 'Service indisponible. Actualise la liste avant de réessayer.',
        };
        return;
      }
      final data =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      switch (action) {
        case 'list':
          final rows = (data['tickets'] as List)
              .map((t) => _SupportTicket(t as Map<String, dynamic>))
              .toList();
          more = data['more'] == true;
          tickets = rows;
        case 'create':
          final ticket = _SupportTicket(data['ticket'] as Map<String, dynamic>);
          if (tickets == null) more = true;
          tickets = [ticket, ...?tickets];
          subject.clear();
          message.clear();
          notice = 'Demande transmise à l’assistance.';
        case 'delete':
          if (data['deleted'] != true) throw const FormatException();
          tickets?.removeWhere((t) => t.id == id);
          notice = 'Demande supprimée.';
      }
    } catch (_) {
      if (!mounted || owner != account.id) return;
      error = true;
      notice = action == 'list'
          ? 'Impossible de charger tes demandes. Vérifie ta connexion puis actualise la liste.'
          : 'Opération non confirmée. Actualise la liste avant de réessayer.';
    } finally {
      if (mounted && owner == account.id) setState(() => busy = false);
    }
  }

  Widget _ticket(_SupportTicket ticket) {
    final p = widget.panel;
    final open = ticket.status == 'open';
    return Padding(
      key: ValueKey(ticket.id),
      padding: const EdgeInsets.only(top: 10),
      child: p.card([
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          title: Text(ticket.subject),
          subtitle: Text(
              '${open ? "En attente" : "Clôturée"} · ${_date(ticket.updated)}'),
          children: [
            p.text(ticket.message),
            if (ticket.reply.isNotEmpty) ...[
              const Divider(),
              p.title('Réponse de l’assistance'),
              p.text(ticket.reply),
            ],
            const SizedBox(height: 12),
            if (confirmDelete == ticket.id) ...[
              p.text('Supprimer définitivement cette demande et sa réponse ?'),
              p.row([
                p.button('Annuler', () => setState(() => confirmDelete = null)),
                p.button('Confirmer la suppression',
                    busy ? null : () => _request('delete', id: ticket.id)),
              ]),
            ] else
              p.button(
                  'Supprimer',
                  busy
                      ? null
                      : () => setState(() => confirmDelete = ticket.id)),
          ],
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.panel;
    if (owner == null) {
      return p.card([
        p.title('Tes demandes d’assistance'),
        p.text(
            'Connecte-toi avec ton compte élève pour poser une question et suivre son traitement.'),
        p.button('Se connecter', () => p.go(3), primary: true),
        p.button('Créer un compte', () => p.go(4)),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      p.card([
        p.title('Nouvelle demande'),
        p.text(
            'Le sujet et le message seront envoyés à l’équipe d’assistance. Ne donne ni mot de passe, ni code, ni coordonnées personnelles ou bancaires.'),
        TextField(
          key: const ValueKey('supportSubject'),
          controller: subject,
          enabled: !busy,
          maxLength: 100,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
              labelText: 'Sujet', hintText: 'Ex. Accès à un cours'),
        ),
        TextField(
          key: const ValueKey('supportMessage'),
          controller: message,
          enabled: !busy,
          maxLength: 2000,
          minLines: 3,
          maxLines: 7,
          decoration: const InputDecoration(
              labelText: 'Message',
              hintText: 'Explique ce qui se passe et sur quel écran.'),
        ),
        p.button('Envoyer ma demande', busy ? null : () => _request('create'),
            primary: true),
        if (busy) const LinearProgressIndicator(),
        if (needsLogin) p.button('Se reconnecter', () => p.go(3)),
        if (notice.isNotEmpty)
          Semantics(
              liveRegion: true,
              child: Text(notice,
                  style: TextStyle(
                      color:
                          error ? Theme.of(context).colorScheme.error : null))),
      ]),
      const SizedBox(height: 16),
      p.row([
        p.title('Mes demandes'),
        p.button('Actualiser', busy ? null : () => _request('list')),
      ]),
      if (tickets?.isEmpty == true && !more)
        p.text('Aucune demande pour le moment.'),
      if (more)
        p.text(
            'Liste partielle. Actualise pour consulter les dernières demandes.'),
      for (final ticket in tickets ?? <_SupportTicket>[]) _ticket(ticket),
    ]);
  }
}

extension _LocalHelp on _Panel {
  List<Widget> localHelp() {
    if (id == 91) {
      return [
        card([
          title('Bibliothèque de cet appareil'),
          text(
              'Tu peux utiliser les cours et activités inclus sans créer de compte. Cette édition ne permet ni achat ni renouvellement. Elle ne vérifie pas les abonnements en ligne et n’accorde aucun droit payant.'),
          link(151, 'Parcourir les cours'),
          link(61, 'Préparer une épreuve'),
          link(100, 'Consulter l’aide'),
        ]),
      ];
    }
    if (id == 92) {
      const choicesOfTime = ['15', '30', '45', '60'];
      final minutes = int.parse(getValue('localMinutes', '15'));
      final step = minutes ~/ 5;
      final plan =
          'Révision de $minutes min\nLecture · ${2 * step} min\nExercices · ${2 * step} min\nRelecture des erreurs · $step min';
      return [
        card([
          title('De combien de minutes disposes-tu ?'),
          choices('localMinutes', choicesOfTime),
          text(plan),
          button('Copier mon planning', () => copy(plan)),
          link(15, 'Ouvrir mon agenda'),
          link(151, 'Commencer la lecture'),
        ])
      ];
    }
    if (const [93, 94, 95, 98].contains(id)) {
      return [
        card([_LocalPractice(key: ValueKey((study.label, id)), panel: this)])
      ];
    }
    if (id == 96) {
      final totals = <String, (int, int, int)>{};
      for (final row in study.results) {
        if (row['exam'] != study.exam || row['series'] != study.series)
          continue;
        final name = row['subject'] as String;
        final previous = totals[name] ?? (0, 0, 0);
        totals[name] = (
          previous.$1 + (row['score'] as int),
          previous.$2 + (row['total'] as int),
          previous.$3 + 1
        );
      }
      return [
        card([
          title(study.label.isEmpty ? 'Mon parcours' : study.label),
          text(
              'Points obtenus sur les activités enregistrées de ce parcours, toutes catégories confondues. Ce bilan personnel ne constitue pas une moyenne scolaire.'),
          if (totals.isEmpty)
            text(
                'Aucun résultat enregistré. Termine une activité pour commencer ton bilan.'),
          for (final entry in totals.entries) ...[
            title(entry.key),
            text(
                '${entry.value.$1} / ${entry.value.$2} points · ${entry.value.$3} activité(s)'),
            if (entry.value.$2 > 0) progress(entry.value.$1 / entry.value.$2)
          ],
          link(93, 'Faire un quiz'),
          link(101, 'Préparer un bilan à partager'),
        ])
      ];
    }
    if (id == 97) {
      const tasks = [
        'J’ai choisi un sujet',
        'J’ai préparé mon matériel',
        'Je peux travailler au calme'
      ];
      final done = tasks.where((task) => flag(task)).length;
      return [
        card([
          title('Avant de composer · $done / ${tasks.length}'),
          progress(done / tasks.length),
          for (final task in tasks) toggle(task, task),
          link(41, 'Choisir une annale'),
          link(61, 'Composer un examen blanc'),
          button('Réinitialiser la liste', () {
            for (final task in tasks) {
              s.flags.remove(task);
            }
            update();
          }),
        ])
      ];
    }
    if (id == 99) {
      return [
        card([
          title('De quoi as-tu besoin ?'),
          choices('toolGoal', const ['Calculer', 'Explorer', 'Mémoriser']),
          ...switch (getValue('toolGoal', 'Calculer')) {
            'Explorer' => [
                link(86, 'Ouvrir le laboratoire'),
                link(87, 'Manipuler une simulation')
              ],
            'Mémoriser' => [
                link(81, 'Utiliser les cartes mémoire'),
                link(88, 'Ouvrir mon cahier')
              ],
            _ => [
                link(83, 'Chercher une formule'),
                link(84, 'Faire un calcul'),
                link(85, 'Tracer une courbe')
              ],
          }
        ])
      ];
    }
    return [
      card([
        title('Trouver une réponse'),
        text(
            'Aucun service de messagerie n’est relié à cette édition. Les conseils ci-dessous sont disponibles sans réseau.'),
        for (final item in const [
          (
            'Un cours manque',
            'Vérifie le niveau et la série sélectionnés. La bibliothèque comprend uniquement les contenus fournis avec cette édition.'
          ),
          (
            'Je veux revoir une erreur',
            'Après une épreuve, ouvre la correction pour comparer ta réponse et la solution. Tu peux copier une question et en parler à ton enseignant.'
          ),
          (
            'Je change d’appareil',
            'Aucun compte en ligne ne conserve ta progression. Avant de changer d’appareil ou d’effacer les données, copie ton bilan depuis l’espace famille.'
          ),
        ])
          ExpansionTile(
              key: PageStorageKey('help-${item.$1}'),
              tilePadding: EdgeInsets.zero,
              title: Text(item.$1),
              children: [text(item.$2)]),
        link(7, 'Vérifier mon parcours'),
        link(101, 'Préparer mon bilan'),
      ]),
      card([
        title('Préparer une demande d’aide'),
        text(
            'Décris le problème sans nom, mot de passe ni coordonnées. Le brouillon est temporaire. Tu peux le copier et choisir toi-même à qui le transmettre.'),
        input('localHelp', 'Écran et difficulté rencontrée',
            lines: 3, live: true),
        button(
            'Copier le brouillon',
            getValue('localHelp').trim().isEmpty
                ? null
                : () => copy(getValue('localHelp').trim()),
            primary: true),
        button('Effacer le brouillon', () {
          put('localHelp', '');
          report('Brouillon effacé.');
        }),
      ]),
    ];
  }
}

class _LocalPractice extends StatefulWidget {
  const _LocalPractice({super.key, required this.panel});
  final _Panel panel;
  @override
  State<_LocalPractice> createState() => _LocalPracticeState();
}

class _LocalPracticeState extends State<_LocalPractice> {
  late Future<List<_Doc>> data = offlineDocuments();
  String? selected;
  int position = 0;
  bool revealed = false;
  final points = [0, 0];

  @override
  Widget build(BuildContext context) {
    final p = widget.panel;
    return FutureBuilder<List<_Doc>>(
        future: data,
        builder: (_, snapshot) {
          if (snapshot.hasError)
            return p.button(
                'Réessayer de lire les cours locaux',
                () => setState(() {
                      data = offlineDocuments();
                    }));
          if (!snapshot.hasData) return const LinearProgressIndicator();
          final docs = snapshot.data!;
          final names = {for (final row in docs) row['subject'] as String}
              .toList()
            ..sort();
          if (names.isEmpty) return p.link(7, 'Choisir un autre parcours');
          final subject = selected ?? names.first;
          final rows = docs.where((r) => r['subject'] == subject).toList();
          final questions = PracticeQuestion.read(rows);
          final game = p.id == 94;
          final duel = p.id == 98;
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                p.title(
                    study.label.isEmpty ? 'Toutes les matières' : study.label),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                    initialValue: subject,
                    isExpanded: true,
                    decoration: const InputDecoration(
                        labelText: 'Matière', border: OutlineInputBorder()),
                    items: [
                      for (final n in names)
                        DropdownMenuItem(
                            value: n,
                            child: Text(n, overflow: TextOverflow.ellipsis))
                    ],
                    onChanged: (v) => setState(() {
                          selected = v;
                          reset();
                        })),
                const SizedBox(height: 12),
                if (questions.isEmpty)
                  p.text('Aucune question disponible dans cette matière.')
                else if (p.id == 93 || game) ...[
                  p.text(
                      '${rows.length} cours · ${questions.length} questions disponibles'),
                  p.text(game
                      ? 'Choisis un jeu et utilise les notions de cette matière pour progresser.'
                      : 'Vérifie tes réponses et consulte les explications à ton rythme.'),
                  const SizedBox(height: 12),
                  p.button(
                      game ? 'Choisir un jeu' : 'Lancer le quiz',
                      () => Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => Practice(
                              rows: rows,
                              subject: subject,
                              kind: game ? 'Jeux' : 'Exercices'))),
                      primary: true),
                ] else if (position >= questions.length) ...[
                  p.title('Série terminée'),
                  if (duel)
                    p.text('Joueur 1 · ${points[0]}   Joueur 2 · ${points[1]}'),
                  p.button('Recommencer', () => setState(reset)),
                ] else ...[
                  if (duel) ...[
                    p.title(
                        'Joueur 1 · ${points[0]}   Joueur 2 · ${points[1]}'),
                    p.text(
                        'À tour de rôle, répondez à voix haute sur le même appareil. Le partenaire vérifie la correction et attribue le point. Scores temporaires, sans classement.'),
                    p.title('Au tour du joueur ${position % 2 + 1}'),
                  ] else
                    p.text('Essaie de répondre sans regarder la correction.'),
                  const SizedBox(height: 12),
                  p.text(
                      '${position + 1} / ${questions.length} · ${questions[position].lesson}'),
                  p.title(questions[position].prompt),
                  for (final option in questions[position].options)
                    p.text('• $option'),
                  const SizedBox(height: 12),
                  if (!revealed)
                    p.button('Révéler la réponse',
                        () => setState(() => revealed = true),
                        primary: true)
                  else ...[
                    p.title(questions[position].answer),
                    p.text(questions[position].feedback),
                    if (duel)
                      p.button('Réponse juste · +1', () => next(true),
                          primary: true),
                    p.button(duel ? 'Pas de point' : 'Question suivante',
                        () => next(false)),
                  ],
                  if (position > 0 || revealed)
                    p.button('Repartir de zéro', () => setState(reset)),
                ]
              ]);
        });
  }

  void reset() {
    position = 0;
    revealed = false;
    points[0] = points[1] = 0;
  }

  void next(bool award) => setState(() {
        if (award) points[position % 2]++;
        position++;
        revealed = false;
      });
}
