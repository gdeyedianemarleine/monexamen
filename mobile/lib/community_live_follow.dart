part of 'community_live.dart';

extension _Follow on _SpaceState {
  String csv(List<_Json> people) {
    final lines = ['pseudonyme;tentatives;bonnes_reponses;bilans;simulations'];
    for (final p in people) {
      final r = p['report'];
      if (r == null) continue;
      final alias = p['alias'].toString();
      final safe = alias.startsWith('-') ? "'$alias" : alias;
      lines.add(
          '$safe;${r["attempts"]};${r["correct"]};${r["results"]};${r["exams"]}');
    }
    return lines.join('\n');
  }

  Widget export(List<_Json> people) => panel([
        heading('Rapport CSV'),
        const Text(
            'Dernières sauvegardes reçues. Conservez ce rapport en lieu sûr et effacez le presse-papiers après utilisation. Un retrait d’accès ne supprimera pas vos copies.'),
        Text(csv(people)),
        btn('Copier les données', () async {
          if (!await agree('Copier ce rapport ?',
              'Les données seront accessibles aux applications autorisées à lire le presse-papiers.'))
            return;
          try {
            final stamp = generation;
            final latest = await userRequest({'action': 'summary'});
            if (!mounted || stamp != generation) return;
            final accessible = <String, _Json>{
              for (final child in (latest['children'] as List).cast<_Json>())
                child['id']: child,
              for (final group in (latest['classes'] as List).cast<_Json>())
                if (group['role'] != 'student')
                  for (final member in pupils(group)) member['id']: member
            };
            final current = [
              for (final item in people)
                if (accessible.containsKey(item['id'])) accessible[item['id']]!
            ];
            if (current.length != people.length ||
                csv(current) != csv(people)) {
              missionToast(context,
                  'Les accès ou résultats ont changé. Relisez le rapport mis à jour.');
              await send();
              return;
            }
            await Clipboard.setData(ClipboardData(text: csv(current)));
            if (mounted) missionToast(context, 'Rapport copié.');
          } catch (_) {
            if (mounted)
              missionToast(context,
                  'Copie impossible. Vérifiez vos accès et actualisez.');
          }
        })
      ]);
  List<Widget> followPages(List<_Json> parents, List<_Json> children) {
    final goals = rows('goals');
    final people = [...parents, ...children];
    switch (page) {
      case 104:
        return [
          panel([
            heading('Rapport des enfants associés'),
            const Text(_SpaceState.reportsInfo),
            if (children.isEmpty) btn('Associer un enfant', () => switchTo(102))
          ]),
          if (children.isNotEmpty) export(children)
        ];
      case 105:
        final alerts = <Widget>[];
        for (final c in children) {
          final r = c['report'];
          final int n = r['attempts'];
          final int score = r['correct'];
          final key = '${c["id"]}/$n/$score/$threshold';
          if ((n == 0 || score * 100 < n * threshold) &&
              !dismissed.contains(key)) {
            alerts.add(panel([
              heading(c['alias']),
              Text(n == 0
                  ? 'Aucune tentative dans la sauvegarde.'
                  : '$score bonnes réponses sur $n. Résultat inférieur à $threshold %.'),
              btn('Marquer comme lue', () => dismiss(key))
            ]));
          }
        }
        return [
          panel([
            heading('Alertes de réussite'),
            const Text(
                'Calcul sur le dernier bilan de chaque enfant. Seuil et acquittement conservés uniquement dans cet espace ouvert.'),
            DropdownButton<int>(
                value: threshold,
                isExpanded: true,
                items: [
                  for (int i = 10; i <= 100; i += 10)
                    DropdownMenuItem(value: i, child: Text('Seuil de $i %'))
                ],
                onChanged: (v) {
                  if (v != null) applyThreshold(v);
                }),
            if (alerts.isEmpty) const Text('Aucune alerte à lire.')
          ]),
          ...alerts
        ];
      case 106:
        return [
          panel([
            heading('Objectifs en famille'),
            const Text(
                'Un parent peut proposer un nombre total de tentatives à atteindre dans la sauvegarde. L’élève est libre de refuser.'),
            if (people.isEmpty) btn('Associer un compte', () => switchTo(102))
          ]),
          for (final p in people)
            goalPanel(p, goals.where((g) => g['link'] == p['id']).firstOrNull,
                parents.contains(p))
        ];
      case 107:
        return [
          panel([
            heading('Accès de la famille'),
            Text(
                '${children.length} enfant(s) associé(s). Un lien de suivi ne transfère aucun droit payant. Seul le pass de votre propre compte est disponible.'),
            btn('Mon pass individuel', () => widget.go(91))
          ])
        ];
      case 109:
        return [
          panel([
            heading('Périmètre du partage'),
            const Text(
                'Les parents associés voient votre ${_SpaceState.shareFields}. Les copies de classe, réponses détaillées et notes personnelles restent hors de ce rapport. Le partage familial porte sur tous les compteurs.'),
            for (final p in parents) Text('Accès accordé à ${p["alias"]}'),
            btn('Retirer un accès', () => switchTo(108)),
            btn('Mes données', () => widget.go(13))
          ])
        ];
      default:
        return [
          panel([
            heading(account.alias ?? 'Mon compte'),
            actions([
              stat('Enfants suivis', children.length),
              stat('Parents associés', parents.length)
            ]),
            btn('Mon profil', () => widget.go(12)),
            btn('Données et suppression', () => widget.go(13)),
            btn('Gérer mes liens', () => switchTo(108))
          ])
        ];
    }
  }

  Widget goalPanel(_Json person, _Json? goal, bool learner) {
    final id = person['id'];
    return panel([
      heading(person['alias']),
      if (goal == null) ...[
        if (learner)
          const Text('Pas de proposition.')
        else
          btn('Proposer un objectif', () async {
            final v =
                await edit('Objectif de tentatives', [('De 1 à 100', 3, '')]);
            if (v == null) return;
            await send(
                action: 'proposeGoal',
                args: {'id': id, 'target': int.tryParse(v.first) ?? 0});
          }),
      ] else ...[
        Text('${goal['target']} tentatives · ${switch (goal['state']) {
          'pending' => 'En attente',
          'accepted' => 'Accepté',
          _ => 'Refusé'
        }}'),
        if (!learner && goal['state'] == 'accepted')
          Text(
              'Bilan actuel · ${person["report"]["attempts"]} / ${goal["target"]}'),
        if (learner && goal['state'] == 'pending')
          actions([
            for (final accept in [true, false])
              btn(
                  accept ? 'Accepter' : 'Refuser',
                  () => send(
                      action: 'answerGoal', args: {'id': id, 'accept': accept}),
                  main: accept)
          ]),
        if (learner && goal['state'] == 'accepted')
          btn('Mettre à jour ma sauvegarde', () => widget.go(13)),
        btn(
            'Retirer l’objectif',
            () => confirm('Retirer cet objectif ?',
                'Il ne sera plus visible pour les deux comptes.', 'removeGoal',
                args: {'id': id}, remove: true))
      ]
    ]);
  }

  List<_Json> pupils(_Json group) => (group['members'] as List)
      .cast<_Json>()
      .where((p) => p['role'] == 'student')
      .toList();

  Future<void> checkList(_Json g) async {
    final values = await edit(
        'Comparer une liste', [('Un pseudonyme par ligne', 1500, '')],
        help:
            'Première colonne d’un CSV séparé par des points-virgules. Comparaison locale. Aucun compte ne sera inscrit.',
        submit: 'Comparer');
    if (values == null || !mounted) return;
    final roster =
        pupils(g).map((p) => p['alias'].toString().toLowerCase()).toSet();
    final labels = <String>{};
    final issues = <String>[];
    var known = 0;
    for (final (i, row) in values.first.split('\n').indexed) {
      final name = row.split(';').first.trim().toLowerCase();
      if (i == 0 && name == 'pseudonyme') continue;
      if (!RegExp(r'^[a-z0-9_-]{3,32}$').hasMatch(name)) {
        issues.add('Ligne ${i + 1} invalide');
        continue;
      }
      if (!labels.add(name)) {
        issues.add('Ligne ${i + 1} en double');
        continue;
      }
      if (roster.contains(name)) {
        known++;
      } else {
        issues.add('$name · absent de cet effectif');
      }
    }
    await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: Text('$known élève(s) déjà inscrits'),
                content: SingleChildScrollView(
                    child: Text(issues.isEmpty
                        ? 'Liste sans anomalie.'
                        : issues.join('\n'))),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Fermer'))
                ]));
  }

  List<Widget> settingsPages(List<_Json> classes) {
    final groups = classes
        .where((g) =>
            g['role'] == 'owner' || (page != 130 && g['role'] == 'teacher'))
        .toList();
    return [
      panel([
        heading(switch (page) {
          128 => 'Comparer les effectifs',
          129 => 'Capacité de classe',
          _ => 'Fiches d’établissement'
        }),
        Text(switch (page) {
          128 =>
            'Contrôlez une liste puis invitez chaque élève individuellement avec son accord.',
          129 =>
            'Chaque classe accepte 60 élèves et 5 enseignants invités. Aucune licence collective ne peut être affectée.',
          _ =>
            'Seul le responsable modifie les libellés de sa classe. Les autres classes restent inchangées.'
        }),
        if (page == 129) btn('Mon pass individuel', () => widget.go(91)),
        if (groups.isEmpty)
          btn('Créer ou rejoindre une classe', () => switchTo(122))
      ]),
      for (final g in groups)
        panel([
          heading('${g['school']} · ${g['name']}'),
          if (page == 130)
            btn('Modifier la fiche', () async {
              final v = await edit('Fiche de classe', [
                ('Établissement', 80, g['school'] as String),
                ('Classe', 80, g['name'] as String)
              ]);
              if (v != null)
                await confirm('Mettre à jour cette classe ?',
                    '${v[0]} · ${v[1]}', 'renameClass',
                    args: {'id': g['id'], 'school': v[0], 'name': v[1]});
            })
          else ...[
            actions([
              stat('Élèves', '${pupils(g).length} / 60'),
              stat('Enseignants',
                  '${(g["members"] as List).where((m) => m["role"] == "teacher").length} / 5')
            ]),
            if (page == 128) btn('Contrôler un CSV', () => checkList(g)),
            btn('Gérer les élèves', () => switchTo(123)),
          ]
        ])
    ];
  }
}

class _Review extends StatefulWidget {
  const _Review();
  @override
  State<_Review> createState() => _ReviewState();
}

class _ReviewState extends State<_Review> with WidgetsBindingObserver {
  final gateway = LessonGateway(Uri.parse(endpoint));
  final keyInput = TextEditingController();
  final note = TextEditingController();
  List<_Json> queue = [];
  String keyValue = '', message = '';
  bool busy = false;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void forget() {
    generation++;
    keyInput.clear();
    note.clear();
    keyValue = '';
    message = '';
    queue = [];
    busy = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.hidden || s == AppLifecycleState.paused)
      setState(forget);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    keyInput.dispose();
    note.dispose();
    keyValue = '';
    super.dispose();
  }

  Future<void> load([_Json? row, bool publish = false]) async {
    if (busy) return;
    final stamp = ++generation;
    final key = keyValue.isEmpty ? keyInput.text.trim() : keyValue;
    keyInput.clear();
    setState(() {
      busy = true;
      message = '';
    });
    try {
      if (row != null) {
        if (!publish && note.text.trim().isEmpty) {
          message = 'Précisez le motif du retour avant de continuer.';
          return;
        }
        final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
                    title: Text(publish
                        ? 'Approuver cette version ?'
                        : 'Renvoyer à l’auteur ?'),
                    content: Text(row['content']['title']),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Annuler')),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Confirmer'))
                    ]));
        if (!mounted || generation != stamp || ok != true) return;
        await gateway.change(key, publish ? 'publish' : 'return', row,
            note: note.text.trim());
        if (!mounted || generation != stamp) return;
        note.clear();
        message = 'Décision enregistrée.';
      }
      final data = await gateway.request(key);
      if (!mounted || generation != stamp) return;
      if (data['role'] != 'reviewer')
        throw const LessonFailure(403, 'Une clé de relecture est nécessaire.');
      keyValue = key;
      queue = (data['lessons'] as List)
          .cast<_Json>()
          .where((r) => r['state'] == 'pending')
          .toList();
    } catch (e) {
      if (!mounted || generation != stamp) return;
      forget();
      message = e is LessonFailure ? e.message : 'Réponse invalide.';
    } finally {
      if (mounted && generation == stamp)
        setState(() => busy = false);
      else if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) => Card(
      child: Padding(
          padding: const EdgeInsets.all(18),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text(
                'Catalogue éditorial · accès relecteur distinct des classes. Une approbation reste soumise aux conditions de diffusion du catalogue.'),
            if (keyValue.isEmpty) ...[
              TextField(
                  controller: keyInput,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  decoration:
                      const InputDecoration(labelText: 'Clé de relecture')),
              FilledButton(
                  onPressed: busy ? null : () => load(),
                  child: const Text('Charger les soumissions'))
            ] else ...[
              OutlinedButton(
                  onPressed: () => setState(forget),
                  child: const Text('Verrouiller')),
              Text('${queue.length} version(s) en attente'),
              if (queue.isNotEmpty) ...[
                Text(queue.first['content']['title'],
                    style: Theme.of(context).textTheme.titleMedium),
                SelectableText(const JsonEncoder.withIndent('  ')
                    .convert(queue.first['content'])),
                TextField(
                    controller: note,
                    maxLength: 500,
                    decoration:
                        const InputDecoration(labelText: 'Avis de relecture')),
                FilledButton(
                    onPressed: busy ? null : () => load(queue.first, true),
                    child: const Text('Approuver')),
                OutlinedButton(
                    onPressed: busy ? null : () => load(queue.first),
                    child: const Text('Renvoyer à l’auteur')),
                if (queue.length > 1)
                  TextButton(
                      onPressed: busy
                          ? null
                          : () => setState(() {
                                note.clear();
                                queue.add(queue.removeAt(0));
                              }),
                      child: const Text('Suivante'))
              ]
            ],
            if (busy) const Text('Relecture en cours…'),
            if (message.isNotEmpty) Text(message),
          ])));
}
