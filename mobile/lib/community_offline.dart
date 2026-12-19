part of 'community.dart';

/// No remote identities, invented grades, simulated licenses or administrative
/// controls. Only the learner's current course of study is included on request.
extension _OfflineSpace on _CommunityState {
  String get localTitle => localName(id);
  String localName(int n) =>
      familyLabels[n] ??
      schoolLabels[n] ??
      auditLabels[n] ??
      reviewLabels[n] ??
      (n == 111 ? 'Studio local' : _titles[n - 101]);

  List<Widget> localSpace() {
    if (id == 101)
      return [
        box('En famille',
            'Aucun compte parent n’est associé à cet appareil. Pour faire le point ensemble, affichez les derniers résultats du parcours sélectionné. Aucun lien de suivi à distance ne sera créé.'),
        ListenableBuilder(
            listenable: study,
            builder: (context, _) => _LocalReport(
                key: ValueKey((study.label, study.results)),
                copy: copy,
                go: widget.go)),
        for (final n in familyLabels.keys.skip(1)) nav(n),
        nav(7, 'Choisir mon parcours'),
        nav(100, 'Aide hors ligne'),
      ];
    if (id <= 110) return familyLocal();
    if (id == 111)
      return [
        box('Mon atelier pédagogique',
            'Préparez une leçon et essayez-la en vue élève. Les brouillons sont conservés sur cet appareil, sans compte enseignant. La leçon de proportionnalité est un exemple modifiable.'),
        for (final n in [112, 113, 114, 115, 116]) nav(n),
        nav(117, 'Relire et copier un brouillon'),
        nav(121, 'Préparer une séance'),
      ];
    if (id <= 116) return teachers();
    if (id <= 120) {
      final course = get('selectedCourse', 'La proportionnalité');
      final blocks =
          rows('blocks/$course', ['Situation', 'Objectif', 'Exemple', 'Quiz']);
      final doc = document(course, blocks);
      final missing = [
        for (final key in ['title', 'skill', 'source'])
          if (doc[key].toString().trim().isEmpty)
            switch (key) {
              'title' => 'Titre',
              'skill' => 'Objectif',
              _ => 'Source'
            },
        if (blocks.isEmpty) 'Aucun bloc',
        for (final b in (doc['blocks'] as List).indexed)
          if ((b.$2['data']['text'] as String).trim().isEmpty)
            'Bloc ${b.$1 + 1} vide',
      ];
      final text = const JsonEncoder.withIndent('  ').convert(doc);
      if (id == 118)
        return [
          box('Source du brouillon', doc['source'].toString()),
          field('reviewRef/$course', 'Ouvrage, édition et page', '', 2),
          toggle('checkedRef/$course',
              'J’ai comparé la leçon avec cette référence'),
          field('reviewNotes/$course', 'Points à vérifier', '', 3),
          box('Notes de travail',
              'Ces notes restent sur cet appareil et ne valent pas validation institutionnelle.'),
          nav(113, 'Corriger le document'),
          nav(119),
        ];
      if (id == 119)
        return [
          box('Objectif à évaluer', doc['skill'].toString()),
          for (final block in doc['blocks'] as List)
            if (['choice', 'gap', 'practice'].contains(block['type']))
              box('Consigne', block['data']['text'].toString()),
          field(
              'reviewExpected/$course', 'Démarche et résultat attendus', '', 4),
          field('reviewErrors/$course', 'Erreurs à anticiper', '', 3),
          action(
              'Copier la fiche de correction',
              () => copy([
                    course,
                    get('reviewExpected/$course'),
                    get('reviewErrors/$course')
                  ].join('\n'))),
          nav(120),
        ];
      if (id == 120)
        return [
          box('Copie locale',
              'Le JSON contient les blocs du cours. Les notes de relecture restent séparées. Évitez les informations personnelles.'),
          ExpansionTile(
              title: const Text('Voir le document JSON'),
              children: [SelectableText(text)]),
          action('Copier le brouillon JSON', () => copy(text)),
          nav(117),
          nav(112, 'Choisir un autre brouillon'),
        ];
      return [
        box('Relecture personnelle',
            'Vérifiez les corrections, les unités et les sources dans le studio avant de partager un brouillon.'),
        box(
            'Contrôle des champs',
            missing.isEmpty
                ? '${doc["title"]} · ${blocks.length} blocs. Le contenu reste à vérifier.'
                : 'À compléter · ${missing.join(" · ")}'),
        nav(113, 'Modifier ou tester la leçon'),
        nav(118),
        nav(119),
        nav(120),
      ];
    }
    if (id <= 130) return schoolLocal();
    return auditLocal();
  }
}

class _LocalReport extends StatefulWidget {
  const _LocalReport({super.key, required this.copy, required this.go});
  final ValueChanged<String> copy;
  final ValueChanged<int> go;
  @override
  State<_LocalReport> createState() => _LocalReportState();
}

class _LocalReportState extends State<_LocalReport> {
  bool visible = false;
  @override
  Widget build(BuildContext context) {
    final recent = study.results
        .where((r) => r['exam'] == study.exam && r['series'] == study.series)
        .take(5);
    final summary = [
      'Bilan personnel · ${study.label}',
      for (final r in recent)
        '${r["subject"]} · ${r["kind"]} · ${r["score"]} / ${r["total"]}',
    ].join('\n');
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Résultats personnels',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  const Text(
                      'Les cinq derniers résultats au maximum seront visibles. Copiez le bilan uniquement si vous souhaitez le conserver dans le presse-papiers.'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                      onPressed: () => setState(() => visible = !visible),
                      icon: Icon(visible
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined),
                      label: Text(
                          visible ? 'Masquer le bilan' : 'Afficher mon bilan')),
                  if (visible) ...[
                    const SizedBox(height: 12),
                    if (recent.isEmpty) ...[
                      const Text('Aucun résultat enregistré pour ce parcours.'),
                      TextButton(
                          onPressed: () => widget.go(61),
                          child: const Text('Préparer une épreuve')),
                    ] else ...[
                      SelectableText(summary),
                      OutlinedButton(
                          onPressed: () => widget.copy(summary),
                          child: const Text('Copier le bilan')),
                    ]
                  ],
                ])));
  }
}
