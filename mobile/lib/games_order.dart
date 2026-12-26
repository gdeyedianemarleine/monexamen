part of 'games.dart';

bool hasHistory(List<Map<String, dynamic>> rows) => rows.any((r) {
      final doc = r['content'] ?? r;
      return doc is Map && doc['subject'] == OrderTheme.history.subject;
    });

class OrderGame extends GameWidget {
  const OrderGame(
      {super.key, required super.rows, required super.subject, super.random});
  @override
  State<OrderGame> createState() => _OrderState();
}

/// Étiquettes à remettre dans l’ordre, manche après manche.
abstract class _SortState<T extends GameWidget> extends _GameState<T> {
  int get count => 4;
  final played = <(OrderRound, bool)>[];
  late OrderRound round;
  List<OrderItem> items = [];
  bool checked = false, tried = false, solved = false;

  OrderRound drawRound();

  /// Conseil affiché après un essai manqué.
  String get clue => round.lesson;

  @override
  void deal() {
    played.clear();
    _draw();
  }

  void _draw() {
    round = drawRound();
    do {
      items = List.of(round.items)..shuffle(rng);
    } while (_right(items));
    checked = tried = solved = false;
  }

  bool _right(List<OrderItem> list) =>
      [for (int i = 0; i < list.length; i++) placed(list, i)].every((v) => v);
  bool placed(List<OrderItem> list, int i) =>
      list[i].rank == round.items[i].rank;

  void move(int from, int to) {
    if (solved || ended || to < 0 || to >= items.length || from == to) return;
    setState(() {
      items.insert(to, items.removeAt(from));
      checked = false;
    });
  }

  void verify({bool reveal = false}) {
    if (solved || ended) return;
    final ok = _right(items);
    setState(() {
      if (!tried) played.add((round, ok && !reveal));
      tried = checked = true;
      if (reveal) items = List.of(round.items);
      solved = ok || reveal;
    });
    // La correction s’affiche au-dessus des étiquettes.
    top();
  }

  void next() {
    if (played.length == count) {
      finish();
      return;
    }
    top();
    setState(() {
      _draw();
      rewind();
    });
  }

  @override
  Widget board(BuildContext context) {
    final good = [
      for (int i = 0; i < items.length; i++)
        if (placed(items, i)) i
    ].length;
    return CustomScrollView(controller: scroll, slivers: [
      SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          sliver: SliverToBoxAdapter(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                progress(tried ? played.length - 1 : played.length, count,
                    unit: 'manche'),
                const SizedBox(height: 12),
                Text(round.instruction, style: _strong),
                if (checked && !solved)
                  _verdict(
                      false,
                      '${_some(good, 'étiquette')} bien placée${good < 2 ? '' : 's'} sur ${items.length}.',
                      [Text(clue, style: _text)]),
                if (solved) ...[
                  _verdict(
                      played.last.$2,
                      played.last.$2
                          ? 'Ordre exact du premier coup !'
                          : 'Voici le bon ordre.',
                      [Text(round.lesson, style: _text)]),
                  _action(
                      played.length == count
                          ? 'Voir mon bilan'
                          : 'Manche suivante',
                      next)
                ]
              ]))),
      SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverReorderableList(
              itemCount: items.length,
              onReorder: (from, to) => move(from, to > from ? to - 1 : to),
              proxyDecorator: (child, _, __) => Material(
                  elevation: 6,
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                  child: child),
              itemBuilder: (context, i) => _tile(items[i], i))),
      SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          sliver: SliverToBoxAdapter(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                if (!solved) ...[
                  _action('Vérifier l’ordre', verify,
                      icon: Icons.check_rounded),
                  if (tried)
                    _action('Voir la solution', () => verify(reveal: true),
                        icon: Icons.visibility_outlined, quiet: true)
                ]
              ])))
    ]);
  }

  Widget _tile(OrderItem item, int i) {
    final mark = checked || solved, ok = mark && placed(items, i);
    final state = !mark
        ? ''
        : ok
            ? 'Bien placée'
            : 'À déplacer';
    return Padding(
        key: ObjectKey(item),
        padding: const EdgeInsets.only(top: 8),
        child: Material(
            color: ok ? const Color(0xffeafaf5) : Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                    width: mark ? 1.5 : 1,
                    color: !mark
                        ? edge
                        : ok
                            ? jade
                            : _berry)),
            child: Row(children: [
              // La poignée glisse aussitôt ; un appui long suffit sur le texte,
              // pour laisser défiler la page.
              ReorderableDragStartListener(
                  index: i,
                  enabled: !solved,
                  child: Container(
                      width: 40,
                      height: 60,
                      color: Colors.transparent,
                      child: Icon(
                          mark
                              ? (ok
                                  ? Icons.check_rounded
                                  : Icons.swap_vert_rounded)
                              : Icons.drag_indicator_rounded,
                          size: 22,
                          color: mark ? (ok ? jade : _berry) : _quiet))),
              Expanded(
                  child: ReorderableDelayedDragStartListener(
                      index: i,
                      enabled: !solved,
                      child: Container(
                          constraints: const BoxConstraints(minHeight: 60),
                          color: Colors.transparent,
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.fromLTRB(0, 8, 8, 8),
                          child: Semantics(
                              label: 'Position ${i + 1}',
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(item.label, style: _strong),
                                    if (solved && item.detail.isNotEmpty)
                                      Text(item.detail, style: _text)
                                    else if (state.isNotEmpty)
                                      Text(state, style: _text)
                                  ]))))),
              if (!solved)
                for (final (up, icon, word) in [
                  (true, Icons.arrow_upward_rounded, 'Monter'),
                  (false, Icons.arrow_downward_rounded, 'Descendre')
                ])
                  IconButton(
                      constraints:
                          const BoxConstraints(minWidth: 48, minHeight: 48),
                      tooltip: '$word ${item.label}',
                      onPressed: (up ? i > 0 : i < items.length - 1)
                          ? () => move(i, up ? i - 1 : i + 1)
                          : null,
                      icon: Icon(icon))
            ])));
  }
}

class _OrderState extends _SortState<OrderGame> {
  late OrderTheme theme =
      hasHistory(widget.rows) && widget.subject == OrderTheme.history.subject
          ? OrderTheme.history
          : OrderTheme.numbers;

  @override
  _Art get art => _Art.order;
  @override
  String get name => 'L’ordre juste';
  @override
  String get rule =>
      'Déplace les étiquettes en les faisant glisser ou avec les flèches. Seule ta première vérification compte.';
  @override
  (int, int) get result => (played.where((e) => e.$2).length, played.length);
  @override
  String get recordSubject => theme.subject;
  @override
  String get advice => {for (final (r, _) in played) r.lesson}.join(' ');
  @override
  List<Learned> get learned => [
        for (final (r, ok) in played)
          Learned(
              ok,
              r.instruction,
              r.items.map((i) => i.label).join('  →  '),
              [
                for (final i in r.items)
                  if (i.detail.isNotEmpty)
                    theme == OrderTheme.numbers
                        ? i.detail
                        : '${i.label} : ${i.detail}'
              ].join('\n'))
      ];

  @override
  Widget options(BuildContext context) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Wrap(spacing: 8, children: [
        for (final t in OrderTheme.values)
          if (t != OrderTheme.history || hasHistory(widget.rows))
            ChoiceChip(
                label: Text(t.label),
                selected: t == theme,
                onSelected: (_) => setState(() => theme = t))
      ]));

  @override
  OrderRound drawRound() => drawOrder(rng, theme, study.exam, played.length);
}
