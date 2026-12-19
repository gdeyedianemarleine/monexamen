part of 'community_live.dart';

const _categories = {
  'lesson': 'Leçon',
  'exercise': 'Exercice',
  'exam': 'Devoir',
  'resource': 'Ressource'
};
const _editors = {113: 'lesson', 114: 'exercise', 115: 'exam', 116: 'resource'};

extension _Classroom on _SpaceState {
  Future<List<String>?> edit(String title, List<(String, int, String)> fields,
      {String? help, String submit = 'Valider'}) async {
    final stamp = generation;
    final values = fields.map((f) => f.$3).toList();
    final result = await showDialog<List<String>>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, update) => AlertDialog(
                    title: Text(title),
                    content: SingleChildScrollView(
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                      if (help != null) Text(help),
                      for (final (i, f) in fields.indexed)
                        Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: TextFormField(
                                initialValue: f.$3,
                                maxLength: f.$2,
                                enableIMEPersonalizedLearning: false,
                                autocorrect: false,
                                enableSuggestions: false,
                                minLines: f.$2 > 100 ? 4 : 1,
                                maxLines: f.$2 > 100 ? 9 : 1,
                                decoration: InputDecoration(
                                    labelText: f.$1, alignLabelWithHint: true),
                                onChanged: (v) =>
                                    update(() => values[i] = v.trim())))
                    ])),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Annuler')),
                      FilledButton(
                          onPressed: values.any((v) => v.isEmpty)
                              ? null
                              : () => Navigator.pop(ctx, values),
                          child: Text(submit))
                    ])));
    return mounted && generation == stamp ? result : null;
  }

  void openClass(_Json group, int n) {
    if (page != n) switchTo(n);
    classId = group['id'];
    requestWork('work', classId!);
  }

  Future<void> publish(_Json group, String category, [_Json? template]) async {
    final accepts = ['exercise', 'exam'].contains(category);
    final values = await edit(
        '${_categories[category]} · ${group["name"]}',
        [
          ('Titre', 80, template == null ? '' : template['title'] as String),
          (
            switch (category) {
              'resource' => 'Source, licence et description',
              'lesson' => 'Objectif, explication et exemple',
              _ => 'Énoncé, consignes et barème'
            },
            1500,
            template == null ? '' : work!['prompt'] as String
          ),
          if (accepts) ('Délai en jours • 0 sans limite', 3, '0')
        ],
        help:
            'Texte accessible aux membres de cette classe. Respectez les droits d’auteur et évitez les données personnelles.',
        submit: 'Prévisualiser');
    if (values == null || !mounted) return;
    final days = accepts ? int.tryParse(values.last) : 0;
    if (days == null || days < 0 || days > 366) {
      missionToast(context, 'Délai entier de 0 à 366 jours attendu.');
      return;
    }
    final due = days == 0
        ? 0
        : DateTime.now()
                .toUtc()
                .add(Duration(days: days))
                .millisecondsSinceEpoch ~/
            1000;
    if (await agree('Publier dans ${group['school']} · ${group['name']} ?',
        '${values[0]}\n\n${values[1]}${due == 0 ? '' : '\n\nÉchéance · ${utc(due)}'}')) {
      await requestWork('publishTask', group['id'], {
        'title': values[0],
        'prompt': values[1],
        'category': category,
        'due': due
      });
    }
  }

  String utc(int value) =>
      time(DateTime.fromMillisecondsSinceEpoch(value * 1000, isUtc: true));
  Future<bool> agree(String title, String body) async {
    final stamp = generation;
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: Text(title),
                content: SingleChildScrollView(child: Text(body)),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Annuler')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Confirmer'))
                ]));
    return mounted && stamp == generation && ok == true;
  }

  Future<void> grade(_Json paper) async {
    final values = await edit('Corriger la copie',
        [('Note entière sur 20', 2, ''), ('Commentaire pédagogique', 1500, '')],
        help:
            '${paper['answer']}\n\nNote et commentaire définitifs, visibles de l’élève et de l’équipe.',
        submit: 'Transmettre');
    if (values == null || !mounted) return;
    final score = int.tryParse(values[0]);
    if (score == null || score < 0 || score > 20) {
      missionToast(context, 'Note entière de 0 à 20 attendue.');
      return;
    }
    await requestWork(
        'gradePaper', paper['id'], {'score': score, 'note': values[1]});
  }

  Widget paperPanel(_Json p, bool teacher, int n) => panel([
        heading(teacher ? 'Copie $n' : 'Ma copie'),
        Text('Remise le ${utc(p["submitted"])}'),
        SelectableText(p['answer']),
        if (p['score'] != null) ...[
          actions([stat('Note', '${p['score']} / 20')]),
          SelectableText(p['note']),
          Text('Correction du ${utc(p["graded"])}'),
        ] else if (teacher)
          btn('Corriger cette copie', () => grade(p), main: true)
        else
          const Text('En attente de correction.'),
        if (teacher && page != 118) Text('Élève · ${p['alias']}'),
      ]);

  bool closed(_Json t) =>
      t['closed'] == 1 ||
      (t['due'] != 0 &&
          DateTime.now().millisecondsSinceEpoch ~/ 1000 >= t['due']);
  bool gradedTask(_Json task) =>
      ['exam', 'exercise'].contains(task['category']);
  List<Widget> details(_Json group, _Json task, bool teacher) {
    final papers = (work!['papers'] as List).cast<_Json>();
    final canEdit =
        teacher && (task['mine'] == true || group['role'] == 'owner');
    final accepts = gradedTask(task);
    final id = task['id'] as String;
    return [
      panel([
        heading(task['title']),
        Text('${_categories[task['category']]} · ${utc(task['created'])}'),
        SelectableText(work!['prompt']),
        if (task['due'] != 0) Text('Échéance · ${utc(task['due'])}'),
        if (closed(task)) const Text('Remises closes.'),
        if (!teacher && accepts && papers.isEmpty && !closed(task))
          btn('Rendre ma copie', () async {
            final v = await edit('Ma copie', [('Réponse', 1500, '')],
                help:
                    'Une seule remise définitive. Votre réponse sera visible du responsable et des enseignants de la classe. Évitez les renseignements personnels.',
                submit: 'Remettre');
            if (v != null)
              await requestWork('submitPaper', id, {'answer': v.first});
          }, main: true),
        if (teacher)
          actions([
            btn('Dupliquer', () => publish(group, task['category'], task)),
            if (canEdit && accepts && !closed(task))
              btn('Clôturer', () async {
                if (await agree('Clôturer ce travail ?',
                    'Les élèves ne pourront plus déposer de copie.'))
                  await requestWork('closeTask', id);
              }),
            if (canEdit)
              btn('Supprimer', () async {
                if (await agree('Supprimer cette activité ?',
                    'Les copies et corrections associées seront également effacées.'))
                  await requestWork('deleteTask', id);
              }, danger: true),
          ]),
        btn('Retour à la liste', () => requestWork('work', group['id'])),
      ]),
      if (teacher && accepts && papers.isEmpty)
        panel([const Text('Aucune copie remise.')]),
      for (final (index, paper) in papers.indexed)
        paperPanel(paper, teacher, index + 1),
    ];
  }

  List<Widget> teachingPages(List<_Json> classes) {
    final groups =
        classes.where((c) => start != 111 || c['role'] != 'student').toList();
    final group = groups.where((c) => c['id'] == classId).firstOrNull;
    if (page == 120)
      return [
        panel([
          heading('Mes habilitations'),
          const Text(
              'Les responsabilités sont attribuées par classe. Elles ne valent pas certification professionnelle.'),
          for (final g in groups)
            Text('${g["school"]} · ${g["name"]} · ${role(g["role"])}'),
          btn('Gérer mes adhésions', () => switchTo(121))
        ])
      ];
    if (page == 117) return [const _Review()];
    if (group == null)
      return [
        panel([
          heading('Choisissez une classe'),
          if (groups.isEmpty)
            const Text(
                'Aucune classe accessible pour cette activité. Créez une classe ou demandez un code correspondant à votre rôle.'),
          btn('Créer ou rejoindre une classe', () => switchTo(122))
        ]),
        for (final g in groups)
          panel([
            heading('${g["school"]} · ${g["name"]}'),
            Text(role(g['role'])),
            btn('Ouvrir', () => openClass(g, page), main: true)
          ])
      ];
    final teacher = group['role'] != 'student';
    final tasks = (work?['tasks'] as List? ?? []).cast<_Json>();
    final current =
        tasks.where((task) => task['id'] == work?['selected']).firstOrNull;
    final category = _editors[page];
    final shown = tasks.where((task) => switch (page) {
          118 || 126 || 119 => gradedTask(task),
          112 => task['category'] == 'lesson',
          _ => category == null || category == task['category']
        });
    final submitted = tasks.fold<int>(0, (v, t) => v + (t['submitted'] as int));
    final graded = tasks.fold<int>(0, (v, t) => v + (t['graded'] as int));
    return [
      panel([
        heading('${group["school"]} · ${group["name"]}'),
        Text(role(group['role'])),
        actions([
          btn('Changer de classe', resetClass),
          btn(
              'Actualiser les travaux',
              () => requestWork(current == null ? 'work' : 'taskView',
                  current?['id'] ?? group['id']))
        ])
      ]),
      if (work != null)
        if (current != null)
          ...details(group, current, teacher)
        else ...[
          if (category != null)
            panel([
              btn('Créer · ${_categories[category]}',
                  () => publish(group, category),
                  main: true)
            ])
          else if (page == 111 || page == 119 || page == 126 || page == 118)
            panel([
              heading(teacher ? 'Suivi des copies' : 'Mes remises'),
              actions([
                stat('Remises', submitted),
                stat('Corrigées', graded),
                stat('À corriger', submitted - graded)
              ]),
              if (page == 119)
                const Text(
                    'Taux de correction des copies reçues. Ouvrez un travail pour examiner les réponses.'),
              if (page == 111)
                actions([
                  for (final n in [113, 114, 115, 118])
                    btn(_teaching[n]!, () => openClass(group, n))
                ]),
              if (page == 118)
                const Text(
                    'Les pseudonymes sont masqués dans cet onglet. Le texte libre peut contenir des éléments identifiants.'),
            ]),
          if (shown.isEmpty)
            panel([const Text('Aucune activité dans cette sélection.')]),
          for (final t in shown)
            panel([
              heading(t['title']),
              Text('${_categories[t['category']]} · ${utc(t['created'])}'),
              if (gradedTask(t)) ...[
                Text(teacher
                    ? '${t['graded']} corrigées sur ${t['submitted']} remises'
                    : t['graded'] > 0
                        ? 'Corrigée'
                        : t['submitted'] > 0
                            ? 'Remise'
                            : 'Aucune remise'),
                if (page == 119 && t['submitted'] > 0)
                  LinearProgressIndicator(value: t['graded'] / t['submitted']),
                if (closed(t))
                  const Text('Remises closes.')
                else if (t['due'] != 0)
                  Text('Échéance · ${utc(t['due'])}'),
              ],
              btn('Consulter', () => requestWork('taskView', t['id']))
            ]),
        ]
    ];
  }
}
