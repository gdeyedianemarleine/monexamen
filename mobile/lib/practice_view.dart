part of 'practice.dart';

String _clock(int seconds) =>
    '${(seconds ~/ 60).toString().padLeft(2, "0")}:${(seconds % 60).toString().padLeft(2, "0")}';
String _count(int n, String word) => '$n $word${n > 1 ? "s" : ""}';

const _h = TextStyle(
    fontSize: 21,
    fontWeight: FontWeight.w800,
    height: 1.24,
    letterSpacing: -.5,
    color: _ink);
const _body = TextStyle(fontSize: 15, height: 1.4, color: _muted);
const _bold = TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _ink);
const _space = SizedBox(height: 16);

extension _PracticeViews on _PracticeState {
  Duration _motion(int ms) =>
      Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : ms);

  Widget _box(List<Widget> children,
          {Color color = Colors.white,
          EdgeInsets padding = const EdgeInsets.all(18)}) =>
      Container(
          padding: padding,
          decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: color == Colors.white ? _edge : color)),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children));

  Widget _pill(String label,
          {Color color = _purple, Color background = _soft, IconData? icon}) =>
      Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
              color: background, borderRadius: BorderRadius.circular(18)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 5)
            ],
            Flexible(
                child: Text(label,
                    style: _bold.copyWith(color: color, fontSize: 13)))
          ]));

  Widget _cta(String text, VoidCallback? action,
      {IconData icon = Icons.arrow_forward_rounded, bool secondary = false}) {
    final style = FilledButton.styleFrom(
        minimumSize: const Size(48, 54),
        backgroundColor: secondary ? _soft : _purple,
        foregroundColor: secondary ? _purple : Colors.white,
        textStyle: _bold.copyWith(fontSize: 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)));
    return FilledButton(
        onPressed: action,
        style: style,
        child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: Text(text, textAlign: TextAlign.center)),
              const SizedBox(width: 9),
              Icon(icon, size: 20),
            ]));
  }

  Widget _layout() {
    final active = _stage == _Stage.doing || _stage == _Stage.review;
    final remaining = _duration - _elapsed;
    return Scaffold(
        backgroundColor: const Color(0xfff8f8fd),
        appBar: AppBar(
            backgroundColor: Colors.white,
            foregroundColor: _ink,
            surfaceTintColor: Colors.white,
            title: Text(widget.kind, style: _h.copyWith(fontSize: 19)),
            actions: [
              if (active && !_sessionEnded)
                Padding(
                    padding: const EdgeInsets.only(right: 14),
                    child: _pill(_clock(_timed ? remaining : _elapsed),
                        icon: Icons.timer_outlined,
                        color: _timed && remaining <= 10 ? _berry : _ink,
                        background: _timed && remaining <= 10
                            ? const Color(0xffffe2eb)
                            : _soft)),
            ]),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: ListView(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(16, 20, 16, 42),
                        children: [
                          if (_sessionEnded)
                            _box([
                              const Text('Session terminée', style: _h),
                              _space,
                              const Text(
                                  'Rouvre tes activités depuis ton compte.',
                                  style: _body)
                            ])
                          else if (_bank.isEmpty && _game && _cards.length >= 2)
                            _pairEntry()
                          else if (_bank.isEmpty)
                            _box([
                              Icon(_mode.icon, size: 56, color: _purple),
                              _space,
                              Text('Aucune question disponible',
                                  style: _h, textAlign: TextAlign.center),
                              _space,
                              Text(
                                  'Les cours disponibles en ${widget.subject} ne contiennent pas encore de question à corriger automatiquement.',
                                  style: _body,
                                  textAlign: TextAlign.center)
                            ])
                          else
                            ...switch (_stage) {
                              _Stage.setup => _setup(),
                              _Stage.doing => _doing(),
                              _Stage.review => _reviewPage(),
                              _Stage.result => _result(),
                            }
                        ])))));
  }

  Widget _cover(String title, String subtitle, {bool result = false}) {
    return Container(
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: result || _mode == _Mode.timed
                    ? const [Color(0xffb61765), Color(0xffd4364c), _orange]
                    : const [Color(0xff4324c2), _purple, Color(0xff9667ff)])),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          Positioned(
              right: -74,
              top: -64,
              child: Container(
                  width: 210,
                  height: 210,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: Colors.white.withAlpha(24), width: 32)))),
          Positioned(
              right: 22,
              top: 20,
              child: Transform.rotate(
                  angle: .15,
                  child: Icon(
                      result ? Icons.workspace_premium_rounded : _mode.icon,
                      color: Colors.white.withAlpha(215),
                      size: 54))),
          Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                        padding: const EdgeInsets.only(right: 60),
                        child: Text(widget.subject,
                            style: _bold.copyWith(color: Colors.white))),
                    const SizedBox(height: 29),
                    Text(title,
                        style: _h.copyWith(color: Colors.white, fontSize: 28)),
                    const SizedBox(height: 8),
                    Text(subtitle,
                        style: _body.copyWith(
                            color: Colors.white, fontWeight: FontWeight.w600)),
                  ]))
        ]));
  }

  List<Widget> _setup() {
    final topics =
        _bank.map((q) => q.lesson).where((s) => s.isNotEmpty).toSet().toList();
    final size = _pool.length, count = math.min(size, _limit);
    final choices = <int>{
      for (final n in [5, 10, 15, 20]) math.min(n, size)
    };
    return [
      if (_game) ...[
        if (_cards.length >= 2) ...[_pairEntry(), _space],
        const _Flight(fraction: 0, stars: 0, streak: 0),
        _space,
        Text(_mode.title, style: _h),
        const SizedBox(height: 6),
        Text(_mode.intro, style: _body),
      ] else
        _cover(_mode.title, _mode.intro),
      _space,
      _box([
        Row(children: [
          const Icon(Icons.tune_rounded, color: _purple),
          const SizedBox(width: 9),
          Expanded(child: Text('Ta série', style: _h))
        ]),
        _space,
        if (topics.length > 1) ...[
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _lesson ?? '',
            decoration: const InputDecoration(
                labelText: 'Chapitre', border: OutlineInputBorder()),
            items: [
              const DropdownMenuItem(
                  value: '', child: Text('Tous les chapitres')),
              for (final topic in topics)
                DropdownMenuItem(
                    value: topic,
                    child: Text(topic,
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => _change(() => _lesson = v == '' ? null : v),
          ),
          _space,
        ] else if (topics.isNotEmpty) ...[
          Text(topics.single, style: _body),
          _space
        ],
        Text('Nombre de questions', style: _bold),
        const SizedBox(height: 6),
        Wrap(spacing: 9, runSpacing: 6, children: [
          for (final n in choices)
            _chip('$n', count == n, () => _change(() => _limit = n)),
        ]),
        if (_timed) ...[
          _space,
          const Text('Temps par question, à répartir librement', style: _bold),
          const SizedBox(height: 6),
          Wrap(spacing: 9, runSpacing: 6, children: [
            for (final n in [30, 45, 60, 90])
              _chip('$n s', _secondsEach == n,
                  () => _change(() => _secondsEach = n)),
          ]),
        ],
        const Divider(height: 30, color: _edge),
        Wrap(spacing: 6, runSpacing: 8, children: [
          _pill(_count(count, 'question'), icon: Icons.layers_outlined),
          _pill(_timed ? _clock(count * _secondsEach) : 'Temps libre',
              icon: Icons.schedule_rounded),
        ]),
        _space,
        _cta(_game ? 'Décoller' : 'Commencer', () => _start(), icon: _mode.icon)
      ]),
      _space,
      Text(
          _game
              ? 'Une bonne réponse rapporte 1 étoile, puis 2 et enfin 3 par réponse consécutive. Une erreur remet la série à zéro. Les étoiles ne changent pas ta note.'
              : 'Les points suivent le barème de chaque question. Le bilan est enregistré à la fin de la série.',
          style: _body,
          textAlign: TextAlign.center),
    ];
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
      showCheckmark: false,
      selected: selected,
      onSelected: (_) => onTap(),
      label: Text(label),
      backgroundColor: Colors.white,
      selectedColor: _purple,
      side: BorderSide(color: selected ? _purple : _edge),
      labelStyle: _bold.copyWith(color: selected ? Colors.white : _ink));

  List<Widget> _doing() {
    final q = _question, i = _index, last = i == _round.length - 1;
    final amount =
        (_instant ? _locked.length : _answers.length) / _round.length;
    final hinted = _hints.contains(i);
    final hasHint = q.hint.isNotEmpty ||
        (_game && (q.options.length != 2 || q.feedback.isNotEmpty));
    final skip = hinted && _game && q.options.length > 2
        ? q.options.firstWhere((o) => o != q.answer)
        : null;
    return [
      if (_game) ...[
        _Flight(fraction: amount, stars: _stars, streak: _streak),
        _space
      ],
      Row(children: [
        Expanded(
            child: Text('Question ${i + 1} / ${_round.length}', style: _bold)),
        _pill(_count(q.points, 'point'), color: _purple)
      ]),
      const SizedBox(height: 9),
      TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: amount),
          duration: _motion(350),
          builder: (_, v, child) => LinearProgressIndicator(
              value: v,
              minHeight: 7,
              borderRadius: BorderRadius.circular(14),
              backgroundColor: const Color(0xffe6e2fa),
              color: _purple)),
      _space,
      KeyedSubtree(
          key: ValueKey(i),
          child: _box([
            if (q.lesson.isNotEmpty) ...[
              Text(q.lesson, style: _bold.copyWith(color: _purple)),
              const SizedBox(height: 10)
            ],
            Text(q.prompt, style: _h),
            _space,
            if (q.options.isEmpty)
              TextField(
                  controller: _input,
                  readOnly: _checked,
                  onChanged: _answer,
                  onSubmitted: (_) {
                    if (_instant) _check();
                  },
                  textInputAction: TextInputAction.done,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(
                      labelText: 'Ta réponse', border: OutlineInputBorder())),
            for (final (j, option) in q.options.indexed)
              if (option != skip) _option(j, option, q),
            if (_instant && !_checked && hasHint) ...[
              if (!hinted)
                Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                        icon: const Icon(Icons.lightbulb_outline_rounded),
                        label: Text(_game ? 'Indice · 1 ★' : 'Voir un rappel'),
                        onPressed: _game && _stars < 1
                            ? null
                            : () {
                                _change(() {
                                  _hints.add(i);
                                  if (_game) _stars--;
                                  if (_game &&
                                      q.options.length > 2 &&
                                      _answers[i] ==
                                          q.options
                                              .firstWhere((o) => o != q.answer))
                                    _answers.remove(i);
                                });
                              }))
              else
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                        _game
                            ? (skip != null
                                ? 'Une mauvaise piste a été retirée.'
                                : q.options.isEmpty
                                    ? 'L’initiale est « ${q.answer.characters.first} ».'
                                    : q.hint.isNotEmpty
                                        ? q.hint
                                        : q.feedback)
                            : q.hint,
                        style: _body)),
            ],
            if (_checked) ...[
              _space,
              _explanation(i, q, includeResponse: false),
            ],
          ])),
      _space,
      if (_instant)
        _cta(
            _checked
                ? (last ? 'Voir mon bilan' : 'Question suivante')
                : _game
                    ? 'Envoyer'
                    : 'Vérifier',
            _checked
                ? _next
                : _answered
                    ? _check
                    : null,
            icon: _checked
                ? Icons.arrow_forward_rounded
                : Icons.check_circle_outline)
      else ...[
        _cta(
            last
                ? 'Relire ma copie'
                : _answered
                    ? 'Question suivante'
                    : 'Passer cette question',
            _next),
        const SizedBox(height: 8),
        Wrap(alignment: WrapAlignment.spaceBetween, children: [
          if (i > 0)
            TextButton.icon(
                icon: const Icon(Icons.arrow_back),
                label: const Text('Précédente'),
                onPressed: () => _move(i - 1)),
          if (!last)
            TextButton.icon(
                icon: const Icon(Icons.grid_view_rounded),
                label: const Text('Ma copie'),
                onPressed: _review),
        ]),
      ],
    ];
  }

  Widget _option(int j, String option, PracticeQuestion q) {
    final selected = _answers[_index] == option;
    final correct = _checked && q.correct(option),
        wrong = _checked && selected && !correct;
    final highlighted = correct || wrong || selected;
    final color = correct
        ? _green
        : wrong
            ? _berry
            : _purple;
    return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Semantics(
            selected: selected,
            button: true,
            child: Material(
                color: Colors.transparent,
                child: InkWell(
                    onTap: _checked ? null : () => _answer(option),
                    borderRadius: BorderRadius.circular(16),
                    child: AnimatedContainer(
                        duration: _motion(175),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                            color: highlighted
                                ? color.withAlpha(17)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                                color: highlighted ? color : _edge,
                                width: 1.6)),
                        child: Row(children: [
                          CircleAvatar(
                              radius: 16,
                              backgroundColor: highlighted ? color : _soft,
                              child: correct || wrong
                                  ? Icon(correct ? Icons.check : Icons.close,
                                      color: Colors.white, size: 18)
                                  : Text(String.fromCharCode(65 + j),
                                      style: _bold.copyWith(
                                          color: highlighted
                                              ? Colors.white
                                              : _purple))),
                          const SizedBox(width: 12),
                          Expanded(
                              child: Text(option,
                                  style: _body.copyWith(
                                      color: _ink,
                                      fontWeight: selected
                                          ? FontWeight.bold
                                          : FontWeight.w500))),
                        ]))))));
  }

  Widget _explanation(int i, PracticeQuestion q,
      {bool includeResponse = true}) {
    final own = _answers[i], ok = q.correct(own);
    final color = ok ? _green : _berry;
    return Semantics(
        liveRegion: !includeResponse,
        child: _box([
          Row(children: [
            Icon(ok ? Icons.check_circle : Icons.menu_book_rounded,
                color: color, size: 21),
            const SizedBox(width: 8),
            Expanded(
                child: Text(
                    ok
                        ? 'Bien joué !'
                        : own == null
                            ? 'Sans réponse'
                            : 'À revoir',
                    style: _bold.copyWith(color: color)))
          ]),
          const SizedBox(height: 8),
          if (includeResponse && own != null && !ok)
            Text('Ta réponse · $own', style: _body),
          Text('Réponse · ${q.answer}', style: _bold),
          if (q.feedback.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(q.feedback, style: _body.copyWith(color: _ink))
          ],
          if (includeResponse &&
              !ok &&
              q.hint.isNotEmpty &&
              q.hint != q.feedback) ...[
            const Divider(height: 24),
            Text('À retenir', style: _bold.copyWith(color: _purple)),
            const SizedBox(height: 4),
            Text(q.hint, style: _body)
          ],
        ], color: ok ? const Color(0xffe5f8ef) : const Color(0xfffff0f4)));
  }

  List<Widget> _reviewPage() {
    final missing = _round.length - _answers.length;
    return [
      _cover(
          'Ma copie',
          missing == 0
              ? 'Toutes tes réponses sont prêtes.'
              : 'Il reste ${_count(missing, "question")} sans réponse.'),
      _space,
      _box([
        Text('Relire mes réponses', style: _h),
        const SizedBox(height: 8),
        Text(
            _timed
                ? 'Le chronomètre continue pendant la relecture.'
                : 'Sélectionne une question pour la modifier.',
            style: _body),
        for (final (i, q) in _round.indexed)
          ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${i + 1}. ${q.prompt}',
                  maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(_answers[i] ?? 'Sans réponse',
                  style: _bold.copyWith(
                      color: _answers.containsKey(i) ? _green : _berry)),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => _move(i)),
      ]),
      _space,
      _cta(missing == 0 ? 'Rendre ma copie' : 'Rendre malgré les blancs',
          () => _finish(),
          icon: Icons.task_alt),
      TextButton(
          onPressed: () => _move(_index), child: const Text('Poursuivre')),
    ];
  }

  List<Widget> _result() {
    final errors = _errors;
    final count = _round.length - errors.length;
    final lessons =
        errors.map((e) => e.lesson).where((s) => s.isNotEmpty).toSet();
    return [
      if (_game) ...[
        _Flight(fraction: 1, stars: _stars, streak: _best, finished: true),
        _space,
      ],
      _cover('$_score / $_total points',
          '${_expired ? "Temps écoulé. " : ""}$count sur ${_round.length} · ${_clock(_elapsed)}\n${errors.isEmpty ? "Toutes tes réponses sont justes !" : "Retrouve ci-dessous les explications pour progresser."}',
          result: true),
      const SizedBox(height: 12),
      Semantics(
          liveRegion: true,
          child: Text(
              switch (_save) {
                _Save.pending => 'Enregistrement du bilan…',
                _Save.done => offline
                    ? 'Bilan enregistré sur cet appareil.'
                    : 'Bilan enregistré.',
                _Save.failed =>
                  'Enregistrement non confirmé. Consulte le corrigé avant de quitter.',
              },
              style: _body,
              textAlign: TextAlign.center)),
      _space,
      if (errors.isNotEmpty) ...[
        _box([
          Text('Ta prochaine révision', style: _h),
          const SizedBox(height: 8),
          for (final title in lessons)
            Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('•  $title', style: _body)),
          const SizedBox(height: 8),
          _cta('Revoir mes erreurs (${errors.length})',
              _save == _Save.pending ? null : () => _start(errors),
              icon: Icons.refresh),
        ]),
        _space,
      ],
      _cta(
          _game ? 'Nouvelle partie' : 'Nouvelle série',
          _save == _Save.pending
              ? null
              : () {
                  _top();
                  _change(() => _stage = _Stage.setup);
                },
          icon: Icons.replay_rounded,
          secondary: errors.isNotEmpty),
      const SizedBox(height: 24),
      const Text('Corrigé détaillé', style: _h),
      _space,
      for (final (i, q) in _round.indexed) ...[
        _box([
          Text('${i + 1}. ${q.lesson}', style: _bold.copyWith(color: _purple)),
          const SizedBox(height: 6),
          Text(q.prompt, style: _bold.copyWith(fontSize: 16)),
          _space,
          _explanation(i, q),
        ]),
        _space,
      ]
    ];
  }
}
