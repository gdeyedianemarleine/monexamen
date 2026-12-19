part of 'community.dart';

extension OfflineFamily on _CommunityState {
  List<Widget> familyLocal() => [
        box(
            'À regarder ensemble',
            switch (id) {
              102 =>
                'Quelles matières ont été travaillées ? Comparez les points obtenus aux points possibles dans chaque matière.',
              103 =>
                'Repérez les formes d’entraînement les plus utilisées. Chaque résultat enregistré compte pour un essai.',
              104 =>
                'Repérez les jours avec une activité enregistrée. Une lecture sans résultat ne figure pas ici.',
              105 =>
                'Comparez les deux derniers essais dans la même matière et le même type d’activité. Les questions peuvent différer.',
              106 =>
                'Choisissez une réussite récente et expliquez à voix haute la méthode utilisée.',
              107 =>
                'Retenez une seule piste de travail parmi les derniers essais à reprendre.',
              108 =>
                'Isolez les épreuves blanches des autres activités pour préparer le prochain essai.',
              109 =>
                'Fixez ensemble un nombre de jours de pratique sur les sept derniers jours, aujourd’hui compris. Ce choix reste temporaire.',
              _ =>
                'L’élève choisit une activité puis la personne qui l’accompagne choisit une question. Les réponses restent orales.',
            }),
        ListenableBuilder(
          listenable: study,
          builder: (_, child) => _FamilyPanel(
            key: ValueKey((id, study.exam, study.series, study.results)),
            page: id,
            go: widget.go,
          ),
        ),
        nav(id == 110 ? 101 : id + 1, familyLabels[id == 110 ? 101 : id + 1]),
        nav(7, 'Choisir mon parcours'),
      ];
}

typedef _FamilyEntry = ({
  String subject,
  String kind,
  int score,
  int total,
  DateTime? day
});

List<_FamilyEntry> _familyEntries() {
  final rows = <_FamilyEntry>[];
  for (final r in study.results) {
    if (r['exam'] != study.exam || r['series'] != study.series) continue;
    final subject = r['subject'],
        kind = r['kind'],
        score = r['score'],
        total = r['total'];
    if (subject is! String ||
        subject.trim().isEmpty ||
        kind is! String ||
        kind.trim().isEmpty ||
        score is! int ||
        total is! int ||
        total <= 0 ||
        score < 0 ||
        score > total) continue;
    final date = DateTime.tryParse('${r["date"]}')?.toLocal();
    rows.add((
      subject: subject,
      kind: kind,
      score: score,
      total: total,
      day: date == null ? null : DateUtils.dateOnly(date)
    ));
  }
  // Study stores attempts newest first, including attempts on the same day.
  return rows;
}

class _FamilyPanel extends StatefulWidget {
  const _FamilyPanel({super.key, required this.page, required this.go});
  final int page;
  final ValueChanged<int> go;

  @override
  State<_FamilyPanel> createState() => _FamilyPanelState();
}

class _FamilyPanelState extends State<_FamilyPanel>
    with WidgetsBindingObserver {
  bool visible = false;
  int days = 7;
  int? goal;
  int selected = 0;
  int prompt = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && visible) _toggle();
  }

  void _toggle() => setState(() {
        visible = !visible;
        days = 7;
        goal = null;
        selected = prompt = 0;
      });

  String _date(DateTime? day) =>
      day == null ? 'Date absente' : '${day.day}/${day.month}/${day.year}';

  String _score(_FamilyEntry r) => '${r.score} / ${r.total}';
  String _label(_FamilyEntry r) => '${r.subject} · ${r.kind}';

  Widget _meter(String label, int n, int max) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: n / max, minHeight: 7),
          Text('$n / $max · ${(100 * n / max).round()} %'),
        ],
      );

  List<Widget> _details(List<_FamilyEntry> rows) {
    final page = widget.page;
    if (rows.isEmpty && page != 109) {
      return [
        const Text('Aucun résultat enregistré pour ce parcours.'),
        TextButton(
            onPressed: () => widget.go(page == 108 ? 61 : 53),
            child: Text(page == 108
                ? 'Préparer une épreuve'
                : 'Explorer les matières')),
      ];
    }
    final bySubject = <String, List<_FamilyEntry>>{};
    final byKind = <String, int>{};
    final byActivity = <(String, String), List<_FamilyEntry>>{};
    final daily = <DateTime, int>{};
    for (final r in rows) {
      (bySubject[r.subject] ??= []).add(r);
      (byActivity[(r.subject, r.kind)] ??= []).add(r);
      byKind[r.kind] = (byKind[r.kind] ?? 0) + 1;
      if (r.day != null) daily[r.day!] = (daily[r.day!] ?? 0) + 1;
    }
    if (page == 102) {
      return [
        const Text(
            'Points cumulés sur les essais conservés. Les activités les plus longues pèsent davantage.'),
        for (final entry in bySubject.entries)
          _meter(entry.key, entry.value.fold<int>(0, (s, r) => s + r.score),
              entry.value.fold<int>(0, (s, r) => s + r.total)),
      ];
    }
    if (page == 103) {
      return [
        const Text('Part des essais par activité, indépendamment de la note.'),
        for (final entry in byKind.entries)
          _meter(entry.key, entry.value, rows.length),
      ];
    }
    if (page == 104 || page == 109) {
      final today = DateUtils.dateOnly(DateTime.now());
      final window = [
        for (var i = 0; i < days; i++) DateUtils.addDaysToDate(today, -i)
      ];
      final active = window.where(daily.containsKey).toList();
      return [
        if (page == 104)
          Wrap(spacing: 8, children: [
            for (final n in [7, 30])
              ChoiceChip(
                  label: Text('$n jours'),
                  selected: n == days,
                  onSelected: (_) => setState(() => days = n)),
          ]),
        Text(
            'Du ${_date(window.last)} au ${_date(today)} · ${active.length} jour(s) avec résultat sur $days.'),
        if (daily.values.fold<int>(0, (s, n) => s + n) < rows.length)
          const Text(
              'Les résultats sans date exploitable sont exclus du calendrier.'),
        if (page == 104)
          for (final d in active) Text('${_date(d)} · ${daily[d]} essai(s)'),
        if (page == 109) ...[
          const Text(
              'Combien de jours avec un résultat souhaitez-vous atteindre ?'),
          Wrap(spacing: 6, children: [
            for (var n = 1; n <= 7; n++)
              ChoiceChip(
                  label: Text('$n'),
                  selected: goal == n,
                  onSelected: (_) => setState(() => goal = n)),
          ]),
          if (goal != null)
            Text(active.length >= goal!
                ? 'Objectif atteint sur cette période.'
                : 'Écart avec l’objectif choisi · ${goal! - active.length} jour(s).'),
          TextButton(
              onPressed: () => widget.go(53),
              child: const Text('Choisir une matière')),
        ],
      ];
    }
    if (page == 105) {
      final pairs = byActivity.values.where((a) => a.length >= 2);
      return [
        if (pairs.isEmpty)
          const Text(
              'Il faut deux essais de même type dans une matière pour les comparer.'),
        for (final a in pairs) _change(a[1], a.first),
      ];
    }
    if (page == 106 || page == 107) {
      final strong = page == 106;
      final picks = byActivity.values
          .map((a) => a.first)
          .where((r) => (r.score * 5 >= r.total * 4) == strong)
          .toList();
      picks.sort((a, b) => (a.score * b.total).compareTo(b.score * a.total));
      return [
        Text(
            'Dernier essai par matière et activité. Seuil de discussion indicatif · ${strong ? '80 % ou plus' : 'moins de 80 %'}.'),
        if (picks.isEmpty)
          Text(strong
              ? 'Aucun dernier essai à ce seuil. Quelle étape as-tu mieux comprise ?'
              : 'Aucun dernier essai sous ce seuil. Quelle méthode veux-tu consolider ?'),
        for (final r in (strong ? picks.reversed : picks).take(3))
          _meter('${_label(r)} · ${_date(r.day)}', r.score, r.total),
        if (picks.isNotEmpty)
          Text(strong
              ? 'Peux-tu donner un exemple différent en utilisant la même méthode ?'
              : 'Reprends un exemple du cours, cache la solution, puis explique chaque étape.'),
        if (!strong)
          TextButton(
              onPressed: () => widget.go(53),
              child: const Text('Revoir un cours')),
      ];
    }
    if (page == 108) {
      final exams = rows.where((r) => r.kind == 'Examens blancs').take(5);
      return [
        Text(exams.isEmpty
            ? 'Aucun examen blanc enregistré.'
            : 'Cinq dernières épreuves au maximum.'),
        for (final r in exams)
          _meter('${r.subject} · ${_date(r.day)}', r.score, r.total),
        TextButton(
            onPressed: () => widget.go(61),
            child: const Text('Préparer une épreuve')),
      ];
    }
    const questions = [
      'Quelle étape pourrais-tu me montrer sans regarder le cours ?',
      'À quel moment aurais-tu aimé recevoir un indice ?',
      'Comment puis-je t’aider pendant ta prochaine séance ?',
    ];
    final recent = rows.take(5).toList();
    return [
      const Text('Choisis un essai parmi les cinq derniers.'),
      for (final (i, r) in recent.indexed)
        ChoiceChip(
            label: Text('${_label(r)} · ${_date(r.day)} · ${_score(r)}'),
            selected: selected == i,
            onSelected: (_) => setState(() => selected = i)),
      Text('${_label(recent[selected])}\n${questions[prompt]}',
          style: Theme.of(context).textTheme.titleMedium),
      OutlinedButton(
          onPressed: () =>
              setState(() => prompt = (prompt + 1) % questions.length),
          child: const Text('Autre question')),
    ];
  }

  Widget _change(_FamilyEntry before, _FamilyEntry now) {
    final diff =
        (100 * (now.score / now.total - before.score / before.total)).round();
    return Text(
        '${_label(now)}\n${_date(before.day)} · ${_score(before)} → ${_date(now.day)} · ${_score(now)}\n'
        'Écart arrondi · ${diff > 0 ? '+' : ''}$diff point(s) de pourcentage');
  }

  @override
  Widget build(BuildContext context) {
    if (study.exam.isEmpty) return const Text('Choisis d’abord ton parcours.');
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                      'Seul le parcours sélectionné sera visible. Montre cet écran si tu le souhaites.'),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                      onPressed: _toggle,
                      icon: Icon(visible
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined),
                      label: Text(
                          visible ? 'Masquer le bilan' : 'Afficher mon bilan')),
                  if (visible) ...[
                    const SizedBox(height: 12),
                    Text(study.label,
                        style: Theme.of(context).textTheme.titleMedium),
                    for (final item in _details(_familyEntries()))
                      Padding(
                          padding: const EdgeInsets.only(top: 12), child: item),
                  ]
                ])));
  }
}
