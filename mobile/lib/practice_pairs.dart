part of 'practice.dart';

typedef _Pair = ({String prompt, String answer, String chapter});

/// Ambiguous cards cannot be marked fairly. Keep only one-to-one pairs.
List<_Pair> _collectPairs(List<Map<String, dynamic>> rows, String subject) {
  final cards = <_Pair>[];
  final byQuestion = <String, Set<String>>{},
      byAnswer = <String, Set<String>>{};
  for (final row in rows) {
    final doc = row['content'] ?? row;
    if (doc is! Map ||
        (subject != 'Toutes les matières' && doc['subject'] != subject) ||
        doc['blocks'] is! List) continue;
    for (final block in (doc['blocks'] as List).whereType<Map>()) {
      final data = block['data'];
      if (block['type'] != 'card' || data is! Map) continue;
      final q = _value(data['text']), a = _value(data['answer']);
      if (q.isEmpty || a.isEmpty) continue;
      if (!(byQuestion[q] ??= {}).add(a)) continue;
      (byAnswer[a] ??= {}).add(q);
      cards.add((prompt: q, answer: a, chapter: _value(doc['title'])));
    }
  }
  return cards
      .where((c) =>
          byQuestion[c.prompt]!.length == 1 && byAnswer[c.answer]!.length == 1)
      .toList();
}

/// Les duos en accès direct, ou null sans assez de fiches.
Widget? pairGame(List<Map<String, dynamic>> rows, String subject) {
  final cards = _collectPairs(rows, subject);
  return cards.length < 2 ? null : _PairGame(cards: cards, subject: subject);
}

extension _PairEntry on _PracticeState {
  Widget _pairEntry() => _box([
        const Row(children: [
          Icon(Icons.extension_rounded, color: _purple),
          SizedBox(width: 10),
          Expanded(child: Text('Les duos', style: _h))
        ]),
        const SizedBox(height: 8),
        Text(
            'Associe les questions de tes fiches aux bonnes réponses. Seul le premier essai compte pour chaque paire. Le score rejoint tes jeux.',
            style: _body),
        _space,
        _cta('Associer ${math.min(4, _cards.length)} paires', () {
          Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) =>
                  _PairGame(cards: _cards, subject: widget.subject)));
        }, icon: Icons.extension_outlined)
      ], color: const Color(0xffecfbf7));
}

class _PairGame extends StatefulWidget {
  const _PairGame({required this.cards, required this.subject});
  final List<_Pair> cards;
  final String subject;
  @override
  State<_PairGame> createState() => _PairGameState();
}

class _PairGameState extends State<_PairGame> with _Pace {
  final _owner = account.id, _track = study.label;
  final _solved = <_Pair>{}, _missed = <_Pair>{};
  final _scroll = ScrollController();
  late List<_Pair> _deck, _answers;
  _Pair? _selected, _attempt;
  bool _expired = false;
  _Save _save = _Save.pending;
  int get _score => _solved.length - _missed.where(_solved.contains).length;
  bool get _done => _solved.length == _deck.length;
  @override
  void initState() {
    super.initState();
    account.addListener(_check);
    study.addListener(_check);
    _deal();
  }

  void _check() {
    if (mounted &&
        (_owner != account.id ||
            (_track.isNotEmpty && _track != study.label))) {
      setState(() => _expired = true);
    }
  }

  @override
  void dispose() {
    account.removeListener(_check);
    study.removeListener(_check);
    release();
    _scroll.dispose();
    super.dispose();
  }

  void _deal() {
    _deck = (List.of(widget.cards)..shuffle()).take(4).toList();
    _answers = List.of(_deck)..shuffle();
    _solved.clear();
    _missed.clear();
    _selected = null;
    _attempt = null;
    _save = _Save.pending;
  }

  void _top() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _match(_Pair candidate) async {
    final current = _selected;
    if (held) return;
    hold();
    if (_expired || current == null || _done || _solved.contains(current))
      return;
    setState(() {
      _attempt = candidate;
      if (candidate == current) {
        _solved.add(current);
      } else {
        _missed.add(current);
      }
    });
    _top();
    if (!_done) return;
    try {
      await study.record('Jeux', widget.subject, _score, _deck.length);
      if (mounted) setState(() => _save = _Save.done);
    } catch (_) {
      if (mounted) setState(() => _save = _Save.failed);
    }
  }

  Widget _tile(String label, VoidCallback onTap, {bool wrong = false}) =>
      Padding(
          padding: const EdgeInsets.only(top: 10),
          child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.all(16),
                  backgroundColor:
                      wrong ? const Color(0xfffff0f4) : Colors.white,
                  side: BorderSide(color: wrong ? _berry : _edge),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16))),
              onPressed: onTap,
              child: wrong
                  ? Row(children: [
                      Expanded(child: Text(label, style: _bold)),
                      const Icon(Icons.close,
                          color: _berry, semanticLabel: 'Déjà essayée')
                    ])
                  : Text(label, style: _bold)));
  Widget _pair(_Pair card) => Card(
      color: const Color(0xffe5f8ef),
      elevation: 0,
      child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                _missed.contains(card)
                    ? 'Après correction · ${card.chapter}'
                    : 'Du premier coup · ${card.chapter}',
                style: _bold.copyWith(color: _green)),
            const SizedBox(height: 8),
            Text(card.prompt, style: _bold),
            const SizedBox(height: 6),
            Text(card.answer, style: _body)
          ])));
  @override
  Widget build(BuildContext context) {
    final q = _selected;
    return LeaveGuard(
        active:
            !_expired && !_done && (_solved.isNotEmpty || _missed.isNotEmpty),
        message: 'Tes paires seront perdues et aucun score ne sera enregistré.',
        child: _board(q));
  }

  Widget _board(_Pair? q) {
    return Scaffold(
        backgroundColor: const Color(0xfff8f8fd),
        appBar: AppBar(title: const Text('Les duos')),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: ListView(
                        controller: _scroll,
                        padding: const EdgeInsets.all(18),
                        children: [
                          if (_expired)
                            const Text('Session terminée', style: _h)
                          else ...[
                            Text(widget.subject,
                                style: _bold.copyWith(color: _purple)),
                            const SizedBox(height: 6),
                            Text(
                                '${_solved.length} / ${_deck.length} paires retrouvées',
                                style: _h),
                            _space,
                            TweenAnimationBuilder<double>(
                                tween: Tween(
                                    begin: 0,
                                    end: _solved.length / _deck.length),
                                duration: Duration(
                                    milliseconds:
                                        MediaQuery.disableAnimationsOf(context)
                                            ? 0
                                            : 350),
                                builder: (_, v, __) => LinearProgressIndicator(
                                    value: v,
                                    color: _green,
                                    minHeight: 8,
                                    borderRadius: BorderRadius.circular(8))),
                            _space,
                            if (_done) ...[
                              Text('$_score / ${_deck.length} du premier coup',
                                  style: _h),
                              const SizedBox(height: 8),
                              Semantics(
                                  liveRegion: true,
                                  child: Text(
                                      switch (_save) {
                                        _Save.done => offline
                                            ? 'Bilan enregistré sur cet appareil.'
                                            : 'Bilan enregistré.',
                                        _Save.failed =>
                                          'Enregistrement non confirmé. Consulte le corrigé avant de quitter.',
                                        _Save.pending =>
                                          'Enregistrement du bilan…'
                                      },
                                      style: _body)),
                              _space,
                              FilledButton(
                                  onPressed: _save == _Save.pending
                                      ? null
                                      : () {
                                          setState(_deal);
                                          _top();
                                        },
                                  child: const Text('Mélanger et rejouer')),
                              _space,
                              const Text('Les associations à retenir',
                                  style: _h),
                              for (final card in _deck) _pair(card)
                            ] else if (q == null || _solved.contains(q)) ...[
                              if (q != null)
                                Semantics(
                                    liveRegion: true,
                                    child: _Enter(
                                        key: ValueKey(q), child: _pair(q))),
                              _space,
                              const Text('Choisis une question', style: _h),
                              for (final card in _deck)
                                if (!_solved.contains(card))
                                  _tile(card.prompt, () {
                                    setState(() {
                                      _selected = card;
                                      _attempt = null;
                                    });
                                    _top();
                                  })
                            ] else ...[
                              Text(q.prompt, style: _h),
                              _space,
                              Semantics(
                                  liveRegion: true,
                                  child: Text(
                                      _attempt == null
                                          ? 'Quelle réponse va avec cette question ?'
                                          : 'Essaie encore. Repense à la fiche « ${q.chapter} ».',
                                      style: _body)),
                              for (final card in _answers)
                                _tile(card.answer, () => _match(card),
                                    wrong: _attempt == card),
                              _space,
                              TextButton(
                                  onPressed: () {
                                    setState(() {
                                      _selected = null;
                                      _attempt = null;
                                    });
                                    _top();
                                  },
                                  child: const Text('Changer de question'))
                            ]
                          ]
                        ])))));
  }
}
