part of 'campus.dart';

class _Explore extends StatefulWidget {
  const _Explore(
      {super.key,
      required this.rows,
      required this.initialSubject,
      required this.kind,
      required this.saved,
      required this.recent,
      required this.onKind,
      required this.onStart,
      required this.onLesson,
      required this.onFavorite,
      required this.reload,
      required this.change,
      required this.open});
  final List<_Row> rows;
  final List<String> saved, recent;
  final String initialSubject, kind;
  final void Function(String, String) onKind;
  final void Function(List<_Row>, String) onStart;
  final ValueChanged<_Row> onLesson, onFavorite;
  final VoidCallback reload, change;
  final ValueChanged<String> open;
  @override
  State<_Explore> createState() => _ExploreState();
}

class _ExploreState extends State<_Explore> {
  late String subject = widget.initialSubject;
  String query = '', order = 'Programme';
  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  String plain(String value) => stripAccents(value)
      .replaceAll(RegExp('[’‘ʼ`´]'), "'")
      .replaceAll(RegExp('[−–—‑-]'), ' ')
      .replaceAll(RegExp(r'[\s\u00a0\u202f]+'), ' ')
      .trim();

  /// Chaque mot saisi doit figurer dans la fiche, quel que soit l’ordre.
  bool matches(String text) => query.split(' ').every(text.contains);
  @override
  Widget build(BuildContext context) {
    final categories = widget.rows
        .map((r) => r['content']['subject'] as String)
        // La matière choisie reste proposée même si le catalogue se renouvelle.
        .followedBy([if (subject.isNotEmpty) subject])
        .toSet()
        .toList()
      ..sort((a, b) => plain(a).compareTo(plain(b)));
    final index = _kinds.indexOf(widget.kind);
    final lesson = index == 0;
    final list = widget.rows.where((r) {
      final c = r['content'];
      if (subject.isNotEmpty && subject != c['subject']) return false;
      if (!lesson &&
          !(c['blocks'] as List)
              .any((b) => ['choice', 'boolean', 'gap'].contains(b['type'])))
        return false;
      if (order == 'Favoris' && !widget.saved.contains(r['id'].toString()))
        return false;
      if (order == 'Récents' && !widget.recent.contains(r['id'].toString()))
        return false;
      return matches(plain([
        c['title'],
        c['subject'],
        c['skill'],
        r['ref']?['topic']
      ].whereType<String>().join(' ')));
    }).toList();
    if (order == 'A – Z')
      list.sort((a, b) =>
          plain(a['content']['title']).compareTo(plain(b['content']['title'])));
    if (order == 'Récents')
      list.sort((a, b) => widget.recent
          .indexOf(a['id'].toString())
          .compareTo(widget.recent.indexOf(b['id'].toString())));
    final label = subject.isEmpty ? 'Toutes les matières' : subject;
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(
          child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.kind != 'Jeux')
                      TextButton.icon(
                          onPressed: () => widget.open('Bibliothèque'),
                          style: TextButton.styleFrom(
                              padding: const EdgeInsets.only(right: 10)),
                          icon: const Icon(Icons.arrow_back_rounded, size: 20),
                          label: const Text('Revenir à la bibliothèque')),
                    Row(children: [
                      Expanded(
                          child: Text(widget.kind == 'Cours' ? 'Leçons' : 'Explorer',
                              style:
                                  Theme.of(context).textTheme.headlineSmall)),
                      TextButton.icon(
                          onPressed: widget.change,
                          icon: const Icon(Icons.school_outlined),
                          label: Text(study.label)),
                      IconButton(
                          onPressed: widget.reload,
                          tooltip: 'Actualiser',
                          icon: const Icon(Icons.refresh))
                    ]),
                    const SizedBox(height: 12),
                    if (widget.kind == 'Jeux')
                      _GamesBanner(onTap: () => widget.onStart(list, label)),
                    TextField(
                        controller: search,
                        decoration: InputDecoration(
                            hintText: 'Une notion, une matière…',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: query.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Effacer',
                                    icon: const Icon(Icons.clear),
                                    onPressed: () {
                                      search.clear();
                                      setState(() => query = '');
                                    })),
                        onChanged: (v) => setState(() => query = plain(v))),
                    const SizedBox(height: 12),
                    Wrap(spacing: 7, runSpacing: 2, children: [
                      for (var i = 0; i < _kinds.length; i++)
                        ChoiceChip(
                            showCheckmark: false,
                            selectedColor: ink,
                            labelStyle: TextStyle(
                                color: index == i ? Colors.white : ink,
                                fontWeight: FontWeight.w600),
                            avatar: Icon(_icons[i],
                                size: 18,
                                color: index == i ? Colors.white : ink),
                            label: Text(_kinds[i]),
                            selected: index == i,
                            onSelected: (_) =>
                                widget.onKind(_kinds[i], subject))
                    ]),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                        initialValue: subject,
                        isExpanded: true,
                        decoration: const InputDecoration(
                            labelText: 'Matière', isDense: true),
                        items: [
                          for (final s in ['', ...categories])
                            DropdownMenuItem(
                                value: s,
                                child: Text(s == '' ? 'Toutes les matières' : s,
                                    overflow: TextOverflow.ellipsis))
                        ],
                        onChanged: (s) => setState(() => subject = s ?? '')),
                    if (study.exam == 'BAC')
                      Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                              [
                                'B',
                                'F',
                                'F1',
                                'F2',
                                'F3',
                                'F4',
                                'G1',
                                'G2',
                                'GC2'
                              ].contains(study.series)
                                  ? 'Appuis communs et révisions complémentaires. La couverture de la série reste partielle.'
                                  : 'Les révisions incluent des appuis communs à plusieurs séries.',
                              style: Theme.of(context).textTheme.bodySmall)),
                    if (!lesson && list.isNotEmpty)
                      Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                  onPressed: () => widget.onStart(list, label),
                                  icon: Icon(_icons[index]),
                                  label: Text([
                                    '',
                                    'S’entraîner',
                                    'Composer un devoir',
                                    'Lancer une interrogation',
                                    'Choisir un jeu'
                                  ][index])))),
                    Row(children: [
                      Expanded(
                          child: Text(
                              list.length.toString() +
                                  (lesson
                                      ? ' cours'
                                      : list.length < 2
                                          ? ' thème'
                                          : ' thèmes'),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800))),
                      Flexible(
                          flex: 2,
                          child: TextButton.icon(
                            onPressed: () => widget.open('Ateliers'),
                            style: TextButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 5)),
                            icon: const Icon(Icons.bolt_rounded, size: 19),
                            label: const Text('Ateliers',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w700)),
                          )),
                      PopupMenuButton<String>(
                          tooltip: 'Trier les activités',
                          initialValue: order,
                          onSelected: (v) => setState(() => order = v),
                          itemBuilder: (_) => [
                                for (final mode in [
                                  'Programme',
                                  'A – Z',
                                  'Favoris',
                                  'Récents'
                                ])
                                  PopupMenuItem(value: mode, child: Text(mode))
                              ],
                          child: MediaQuery.sizeOf(context).width < 580
                              ? const SizedBox.square(
                                  dimension: 48, child: Icon(Icons.sort))
                              : Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  child: Row(children: [
                                    const Icon(Icons.sort, size: 20),
                                    const SizedBox(width: 6),
                                    Text(order)
                                  ])))
                    ]),
                    if (list.isEmpty)
                      Center(
                          child: Column(children: [
                        const SizedBox(height: 22),
                        const Icon(Icons.travel_explore, size: 40, color: iris),
                        const Text('Aucun résultat pour ces filtres.'),
                        TextButton(
                            onPressed: () => widget.open('Annales'),
                            child: const Text('Consulter les annales'))
                      ]))
                  ]))),
      SliverList.builder(
          itemCount: list.length,
          itemBuilder: (context, i) {
            final row = list[i], doc = row['content'];
            final bookmark = widget.saved.contains(row['id'].toString());
            return Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Material(
                    color: mist,
                    borderRadius: BorderRadius.circular(20),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                        contentPadding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
                        leading: CircleAvatar(
                            backgroundColor: Colors.white,
                            foregroundColor: iris,
                            child: Icon(_icons[index])),
                        title: Text(doc['title'],
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text([
                          doc['subject'],
                          if (row['reserved'] == true) 'Pass',
                          if (row['ref']?['status'] == 'appui') 'Appui',
                          if (row['series'] != null)
                            study.series == 'GC2'
                                ? 'Transversal GC2'
                                : study.label
                        ].join(' · ')),
                        trailing: IconButton(
                            tooltip: bookmark
                                ? 'Retirer des favoris'
                                : 'Ajouter aux favoris',
                            icon: Icon(
                                bookmark
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                                color: iris),
                            onPressed: () => widget.onFavorite(row)),
                        onTap: () => lesson
                            ? widget.onLesson(row)
                            : widget.onStart([row], doc['subject']))));
          }),
    ]);
  }
}

class _GamesBanner extends StatelessWidget {
  const _GamesBanner({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Semantics(
          button: true,
          child: Material(
              color: ink,
              borderRadius: BorderRadius.circular(22),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                  onTap: onTap,
                  child: const Padding(
                      padding: EdgeInsets.all(16),
                      child: Row(children: [
                        Icon(Icons.sports_esports_rounded,
                            color: sun, size: 36),
                        SizedBox(width: 14),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text('Entrer dans la salle de jeux',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800)),
                              SizedBox(height: 3),
                              Text(
                                  'Mémo, mot mystère, calcul éclair, balance : huit façons de réviser en jouant.',
                                  style: TextStyle(
                                      color: Color(0xffdedaf0), height: 1.35))
                            ])),
                        SizedBox(width: 8),
                        Icon(Icons.arrow_forward_rounded, color: Colors.white)
                      ]))))));
}
