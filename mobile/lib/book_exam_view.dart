part of 'book_exam.dart';

const _berry = Color(0xffb01e4f);
const _amber = Color(0xff8d4904);
const _strong = TextStyle(fontWeight: FontWeight.w700, height: 1.35);
const _lead = TextStyle(fontSize: 18, height: 1.42);
const _gap = SizedBox(height: 14);
const _near = SizedBox(height: 8);

String _count(int n, String word) => '$n $word${n > 1 ? 's' : ''}';

String _spoken(int left) {
  if (left < 60) return 'Temps restant : moins d’une minute';
  return 'Temps restant : ${formatMinutes((left / 60).ceil())}';
}

String _of(String subject) =>
    RegExp('^[aeiouyàâéèêëîïôœùûh]', caseSensitive: false).hasMatch(subject)
        ? 'd’$subject'
        : 'de $subject';

String _digits(int left) {
  String two(int n) => n.toString().padLeft(2, '0');
  final h = left ~/ 3600, m = left ~/ 60 % 60, s = left % 60;
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

class _Box extends StatelessWidget {
  const _Box(this.children, {this.tint});
  final List<Widget> children;
  final Color? tint;
  @override
  Widget build(BuildContext context) => Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: tint ?? Theme.of(context).colorScheme.surface,
          border:
              Border.all(color: Theme.of(context).colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(20)),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: children));
}

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleLarge));
}

/// Choix unique ou multiple. L’icône et la sémantique doublent la couleur.
class _Pick extends StatelessWidget {
  const _Pick(
      {super.key,
      required this.label,
      required this.selected,
      required this.onTap,
      this.detail,
      this.many = false,
      this.wide = true,
      this.spoken});
  final String label;
  final String? detail, spoken;
  final bool selected, many, wide;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final words = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              style: selected ? _strong : const TextStyle(height: 1.35)),
          if (detail != null)
            Text(detail!,
                style: TextStyle(
                    fontSize: 13, height: 1.35, color: cs.onSurfaceVariant)),
        ]);
    return Padding(
        padding: EdgeInsets.only(bottom: wide ? 8 : 0),
        child: Semantics(
            container: true,
            label: spoken,
            checked: selected,
            inMutuallyExclusiveGroup: !many,
            child: Material(
                color: selected ? cs.primaryContainer : cs.surface,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                        color: selected ? cs.primary : cs.outlineVariant,
                        width: selected ? 2 : 1)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                    onTap: onTap,
                    child: ConstrainedBox(
                        constraints:
                            const BoxConstraints(minHeight: 48, minWidth: 48),
                        child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            child: Row(
                                mainAxisSize:
                                    wide ? MainAxisSize.max : MainAxisSize.min,
                                children: [
                                  Icon(
                                      many
                                          ? selected
                                              ? Icons.check_box_rounded
                                              : Icons
                                                  .check_box_outline_blank_rounded
                                          : selected
                                              ? Icons.radio_button_checked
                                              : Icons.radio_button_unchecked,
                                      size: 22,
                                      color: selected
                                          ? cs.primary
                                          : cs.onSurfaceVariant),
                                  const SizedBox(width: 9),
                                  if (wide)
                                    Expanded(
                                        child: ExcludeSemantics(
                                            excluding: spoken != null,
                                            child: words))
                                  else
                                    Flexible(
                                        child: ExcludeSemantics(
                                            excluding: spoken != null,
                                            child: words)),
                                ])))))));
  }
}

extension _BookExamView on _BookExamDeskState {
  Widget _page(BuildContext context) {
    final body = _ended
        ? [
            const _Box([
              _Title('Session terminée'),
              _near,
              Text('Rouvre les examens depuis ton profil.')
            ])
          ]
        : switch (_stage) {
            _Stage.setup => _setup(),
            _Stage.ready => _cover(),
            _Stage.doing => _question(),
            _Stage.plan => _overview(),
            _Stage.result => _corrected(),
          };
    final compose = !_ended &&
        _stage == _Stage.setup &&
        _draft == null &&
        _books.isNotEmpty;
    return PopScope(
        canPop: _stage != _Stage.ready || _ended,
        onPopInvokedWithResult: (done, _) {
          if (!done && _stage == _Stage.ready) _go(_Stage.setup);
        },
        child: LeaveGuard(
            active: _active,
            what: 'épreuve',
            message: _remember
                ? 'Ta copie reste mémorisée sur ce téléphone, mais le chronomètre continue de tourner.'
                : 'Ta copie n’est pas mémorisée : tes réponses seront perdues. Remets-la d’abord pour obtenir la correction.',
            child: Scaffold(
                appBar: AppBar(
                    title: Text(_active
                        ? _copy!.paper.subject
                        : _stage == _Stage.result && !_ended
                            ? 'Copie corrigée'
                            : 'Examens chronométrés')),
                bottomNavigationBar: compose
                    ? SafeArea(
                        child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                            child: Center(
                                heightFactor: 1,
                                child: ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 720),
                                    child: SizedBox(
                                        width: double.infinity,
                                        child: FilledButton(
                                            onPressed: _compose,
                                            child: const Text(
                                                'Composer mon épreuve')))))))
                    : null,
                body: SafeArea(
                    child: Center(
                        child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 720),
                            child: Column(children: [
                              if (_active) _time(),
                              Expanded(
                                  child: SingleChildScrollView(
                                      controller: _scroll,
                                      padding: const EdgeInsets.fromLTRB(
                                          16, 10, 16, 32),
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: body)))
                            ])))))));
  }

  Widget _time() => ValueListenableBuilder(
      valueListenable: _clock,
      builder: (context, left, _) {
        final cs = Theme.of(context).colorScheme;
        final total = _copy!.paper.minutes * 60;
        final alert = ExamAlert.at(left, total);
        final urgent = alert == ExamAlert.one || alert == ExamAlert.five;
        final color = urgent ? _berry : cs.primary;
        return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Column(children: [
              Row(children: [
                Icon(urgent ? Icons.timer_rounded : Icons.timer_outlined,
                    color: color),
                const SizedBox(width: 7),
                Text(_digits(left),
                    semanticsLabel: _spoken(left),
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: color,
                        fontFeatures: const [ui.FontFeature.tabularFigures()])),
                const SizedBox(width: 12),
                Expanded(
                    child: Semantics(
                        container: true,
                        liveRegion: true,
                        child: Text(
                            alert == ExamAlert.none
                                ? 'Épreuve en cours'
                                : alert.text,
                            textAlign: TextAlign.end,
                            style: TextStyle(
                                height: 1.2,
                                fontWeight: alert == ExamAlert.none
                                    ? FontWeight.normal
                                    : FontWeight.bold,
                                color: urgent ? _berry : cs.onSurface)))),
              ]),
              const SizedBox(height: 6),
              ExcludeSemantics(
                  child: LinearProgressIndicator(
                      value: left / total, minHeight: 5, color: color)),
            ]));
      });

  List<Widget> _setup() {
    if (_draft != null) return _resume(_draft!);
    if (_books.isEmpty) {
      final own = widget.books.where((b) => b.level == widget.level);
      final missing = widget.level == 'BAC' && widget.series.isEmpty;
      return [
        _Box([
          _Title(missing
              ? 'Choisis ta série'
              : own.isEmpty
                  ? 'Aucun livre pour le moment'
                  : 'Aucun chapitre pour la série ${widget.series}'),
          _near,
          Text(missing
              ? 'Indique ta série du BAC dans ton parcours. Les sujets suivent ton programme.'
              : own.isEmpty
                  ? 'Les sujets sont tirés des livres de révision. Aucun livre ${widget.level} n’est encore disponible dans l’application.'
                  : 'Les livres présents ne citent pas encore ta série. Tu peux t’entraîner avec les exercices et les annales.'),
        ])
      ];
    }
    final cs = Theme.of(context).colorScheme;
    return [
      if (_broken)
        const _Box([
          Text(
              'Ta copie précédente est illisible et n’a pas pu être reprise. Compose une nouvelle épreuve.')
        ]),
      _Box([
        const _Title('Matière'),
        if (_book == null) ...[
          _near,
          Text(
              'Aucun livre ${_of(widget.subject!)} pour ${_track(widget.level, widget.series)}. Choisis une autre matière.')
        ],
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final b in _books)
            _Pick(
                key: ValueKey('matiere ${b.subject}'),
                label: b.subject,
                wide: false,
                selected: b == _book,
                onTap: () => _selectBook(b))
        ])
      ]),
      _Box([
        const _Title('Format'),
        const SizedBox(height: 10),
        for (final f in ExamFormat.values)
          _Pick(
              label:
                  '${f.title} · ${formatMinutes(f == ExamFormat.mock ? _mock : f.minutes)}',
              detail: f.intro,
              selected: f == _format,
              onTap: () => _change(() => _format = f)),
        if (_format == ExamFormat.mock) ...[
          const Text('Durée de l’examen blanc', style: _strong),
          _near,
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in const [60, 90, 120, 180, 240])
              _Pick(
                  label: formatMinutes(m),
                  wide: false,
                  selected: m == _mock,
                  onTap: () => _change(() => _mock = m))
          ]),
          _near,
        ],
        Text(
            _format == ExamFormat.mock && _published != null
                ? 'Le format publié par la DPFC prévoit ${formatMinutes(_published!.minutes)}.${_published!.followable ? ' Avec une autre durée, le sujet ne suit pas sa structure.' : ''} Pour la durée exacte de ton épreuve, fie-toi à ta convocation.'
                : 'Ces durées sont des choix d’entraînement. Pour la durée exacte de ton épreuve, fie-toi à ta convocation.',
            style: TextStyle(height: 1.4, color: cs.onSurfaceVariant)),
      ]),
      if (_book != null)
        _Box([
          const _Title('Étendue'),
          const SizedBox(height: 10),
          _Pick(
              label: 'Tout le livre',
              detail: _count(_chapters.length, 'chapitre'),
              selected: _whole,
              onTap: () => _change(() => _whole = true)),
          _Pick(
              label: 'Choisir mes chapitres',
              selected: !_whole,
              onTap: () => _change(() => _whole = false)),
          if (!_whole) ...[
            _near,
            for (final c in _chapters)
              _Pick(
                  key: ValueKey('chapitre ${c.id}'),
                  label: c.title,
                  detail: c.theme,
                  many: true,
                  selected: _chosen.contains(c.id),
                  onTap: () => _change(() {
                        if (!_chosen.remove(c.id)) _chosen.add(c.id);
                      })),
          ]
        ]),
    ];
  }

  static String _track(String level, String series) =>
      series.isEmpty ? level : '$level $series';

  List<Widget> _resume(ExamCopy copy) {
    final left = copy.left(_now), p = copy.paper;
    return [
      _Box([
        const _Title('Une épreuve est en cours'),
        _near,
        Text('${p.format.title} · ${p.subject} · ${p.scope}', style: _strong),
        const SizedBox(height: 4),
        Text(left == 0
            ? 'Le temps est écoulé. Ta copie sera remise avec les réponses mémorisées.'
            : '${_spoken(left)}. ${_count(p.questions.length - copy.blanks, 'réponse')} sur ${p.questions.length}.'),
        _gap,
        SizedBox(
            width: double.infinity,
            child: FilledButton(
                onPressed: () => _begin(copy),
                child: Text(
                    left == 0 ? 'Corriger ma copie' : 'Reprendre l’épreuve'))),
        _near,
        SizedBox(
            width: double.infinity,
            child: OutlinedButton(
                onPressed: _drop, child: const Text('Abandonner l’épreuve'))),
      ])
    ];
  }

  Widget _line(String name, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: MergeSemantics(
          child: Wrap(spacing: 8, children: [
        Text('$name :', style: _strong),
        Text(value, style: const TextStyle(height: 1.35)),
      ])));

  Widget _structure(PublishedFormat f, bool guided) => _Box([
        const _Title('Structure de l’épreuve'),
        _near,
        _line('Durée publiée', formatMinutes(f.minutes)),
        _line('Coefficient',
            f.coefficient == null ? 'non précisé' : '${f.coefficient}'),
        const Divider(height: 26),
        for (final part in f.parts)
          _line(part.name, '${part.nature}, ${part.points} points'),
        const Divider(height: 26),
        Text(
            guided
                ? 'Ton sujet suit ces exercices et ces points avec les questions des livres.'
                : f.followable
                    ? 'Ta durée ou tes chapitres ne permettent pas de suivre cette structure. Ton sujet contient des questions courtes, puis une partie rédigée.'
                    : 'Ton sujet ne suit pas cette structure. Il contient des questions courtes, puis une partie rédigée.',
            style: const TextStyle(height: 1.45)),
        if (f.missing.isNotEmpty && (guided || !f.followable)) ...[
          _near,
          const Text('Ce que cet entraînement ne contient pas', style: _strong),
          const SizedBox(height: 4),
          Text(f.missing, style: const TextStyle(height: 1.45)),
        ],
      ]);

  List<Widget> _cover() {
    final p = _paper!, cs = Theme.of(context).colorScheme;
    final published = p.format == ExamFormat.mock ? _published : null;
    final short = p.unitsOf(written: false), long = p.unitsOf(written: true);
    return [
      _Box([
        Text('Entraînement MISSION',
            style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        _Title(p.format.title),
        const SizedBox(height: 4),
        Text(
            published == null
                ? 'Ce sujet n’est pas un sujet officiel.'
                : 'Inspiré du format publié par la DPFC. Ce sujet n’est pas un sujet officiel.',
            style: TextStyle(color: cs.onSurfaceVariant)),
        const Divider(height: 26),
        _line('Niveau', p.level),
        if (p.series.isNotEmpty) _line('Série', p.series),
        _line('Matière', p.subject),
        _line('Étendue', p.scope),
        _line('Durée', formatMinutes(p.minutes)),
        _line('Barème', '20 points'),
        const Divider(height: 26),
        if (p.automatic > 0)
          _line('Questions courtes',
              '${p.automatic}, corrigées automatiquement, ${unitsPoints(short)}'),
        if (p.written > 0)
          _line('Partie rédigée',
              '${_count(p.written, 'question')} que tu noteras avec le corrigé, ${unitsPoints(long)}'),
      ]),
      if (published != null) _structure(published, p.guided),
      if (p.short)
        _Box(tint: const Color(0xfffff6e2), [
          const Text('Sujet plus court que prévu', style: _strong),
          const SizedBox(height: 4),
          Text(
              'Ce choix donne ${_count(p.questions.length, 'question')}, soit environ ${formatMinutes(math.max(1, p.work))} de travail. Ajoute des chapitres ou prends un format plus court pour t’entraîner au bon rythme.'),
        ]),
      _Box([
        const Text('Avant de commencer', style: _strong),
        const SizedBox(height: 6),
        const Text(
            'Prépare une feuille et un stylo. Réponds dans l’ordre que tu veux. Le chronomètre ne s’arrête pas, même si tu quittes l’application. À zéro, ta copie est remise.',
            style: TextStyle(height: 1.45)),
        const SizedBox(height: 10),
        Text(
            _remember
                ? 'Ta copie est mémorisée sur ce téléphone jusqu’à la remise.'
                : 'Ta copie n’est pas mémorisée. Si l’application se ferme, elle est perdue.',
            style: const TextStyle(height: 1.45)),
        if (offline && !_remember && _owner == null) ...[
          const SizedBox(height: 4),
          TextButton.icon(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: _enableSaving,
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const Text('Activer la reprise')),
        ]
      ]),
      FilledButton(
          onPressed: () => _begin(ExamCopy(p, _now)),
          child: const Text('Commencer l’épreuve')),
      _near,
      OutlinedButton(
          onPressed: () => _go(_Stage.setup),
          child: const Text('Modifier la composition')),
    ];
  }

  List<Widget> _question() {
    final copy = _copy!, i = copy.index, all = copy.paper.questions;
    final q = all[i], options = q.card.options;
    final flagged = copy.flags.contains(i);
    return [
      Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Semantics(
                header: true,
                child: Text(
                    'Question ${i + 1} sur ${all.length} · ${unitsPoints(q.units)}',
                    style: _strong)),
            TextButton.icon(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: _plan,
                icon: const Icon(Icons.grid_view_rounded),
                label: const Text('Voir le plan')),
          ]),
      if (q.part.isNotEmpty)
        Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(q.part, style: const TextStyle(height: 1.35))),
      if (q.context.isNotEmpty)
        _Box(tint: const Color(0xfff1eeff), [
          const Text('Situation', style: _strong),
          const SizedBox(height: 4),
          Text(q.context, style: const TextStyle(height: 1.45))
        ]),
      _Box([
        Text(q.card.prompt, style: _lead),
        _gap,
        if (options.isNotEmpty)
          for (final o in options)
            _Pick(
                key: ValueKey('option $i $o'),
                label: o,
                selected: copy.answers[i] == o,
                onTap: () => _answer(o))
        else
          TextField(
              key: ValueKey('réponse $i'),
              controller: _input,
              onChanged: _answer,
              autocorrect: false,
              enableSuggestions: false,
              minLines: q.written ? 5 : 1,
              maxLines: q.written ? 12 : 1,
              decoration: InputDecoration(
                  labelText: 'Ta réponse',
                  alignLabelWithHint: true,
                  helperText: q.written
                      ? null
                      : 'Écris seulement le mot ou le nombre demandé.',
                  helperMaxLines: 3)),
        if (q.written) ...[
          const SizedBox(height: 12),
          _Pick(
              label: 'J’ai rédigé sur ma feuille',
              many: true,
              selected: copy.onPaper.contains(i),
              onTap: () => _toggle(copy.onPaper)),
        ],
        if (options.isNotEmpty && copy.answered(i))
          TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => _answer(''),
              child: const Text('Effacer ma réponse')),
        const Divider(height: 26),
        _Pick(
            label: 'Marquer à revoir',
            many: true,
            selected: flagged,
            onTap: () => _toggle(copy.flags)),
      ]),
      Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 10,
          runSpacing: 10,
          children: [
            if (i > 0)
              OutlinedButton(
                  onPressed: () => _move(i - 1),
                  child: const Text('Revenir en arrière')),
            if (i + 1 < all.length)
              FilledButton(
                  onPressed: () => _move(i + 1),
                  child: const Text('Passer à la suivante'))
            else
              FilledButton(
                  onPressed: _plan, child: const Text('Relire ma copie')),
          ]),
    ];
  }

  List<Widget> _overview() {
    final copy = _copy!, all = copy.paper.questions;
    final cs = Theme.of(context).colorScheme;
    return [
      _Box([
        const _Title('Plan de la copie'),
        _near,
        Text(
            '${_count(all.length - copy.blanks, 'réponse')} · ${copy.blanks} vide${copy.blanks > 1 ? 's' : ''} · ${copy.flags.length} à revoir',
            style: _strong),
        _gap,
        for (final part in {for (final q in all) q.part}) ...[
          if (part.isNotEmpty) ...[Text(part, style: _strong), _near],
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (i, q) in all.indexed)
              if (q.part == part)
                _tile(i, q, copy.answered(i), copy.flags.contains(i))
          ]),
          if (part.isNotEmpty) _gap,
        ],
        _gap,
        Wrap(spacing: 14, runSpacing: 6, children: [
          for (final (icon, text) in const [
            (Icons.check_rounded, 'Répondue'),
            (Icons.flag_rounded, 'À revoir'),
            (Icons.remove_rounded, 'Vide'),
            (Icons.edit_note_rounded, 'À rédiger'),
          ])
            Text.rich(TextSpan(children: [
              WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Icon(icon, size: 18, color: cs.onSurfaceVariant)),
              TextSpan(text: ' $text')
            ]))
        ])
      ]),
      FilledButton(onPressed: _handIn, child: const Text('Remettre ma copie')),
      _near,
      OutlinedButton(
          onPressed: () => _move(copy.index),
          child: Text('Revenir à la question ${copy.index + 1}')),
    ];
  }

  Widget _tile(int i, ExamQuestion q, bool answered, bool flagged) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
        container: true,
        button: true,
        label: [
          'Question ${i + 1}',
          if (q.written) 'à rédiger',
          answered ? 'répondue' : 'vide',
          if (flagged) 'à revoir'
        ].join(', '),
        child: Material(
            color: answered ? cs.primaryContainer : cs.surface,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                    color: flagged ? _amber : cs.outlineVariant,
                    width: flagged ? 2 : 1)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
                onTap: () => _move(i),
                child: ExcludeSemantics(
                    child: ConstrainedBox(
                        constraints:
                            const BoxConstraints(minWidth: 62, minHeight: 58),
                        child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 6),
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text('${i + 1}', style: _strong),
                                  Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                            answered
                                                ? Icons.check_rounded
                                                : Icons.remove_rounded,
                                            size: 18),
                                        if (q.written)
                                          const Icon(Icons.edit_note_rounded,
                                              size: 18),
                                        if (flagged)
                                          const Icon(Icons.flag_rounded,
                                              size: 18, color: _amber),
                                      ])
                                ])))))));
  }

  List<Widget> _corrected() {
    final copy = _copy!, p = copy.paper;
    final cs = Theme.of(context).colorScheme;
    final missed = copy.missed;
    final waiting = copy.unmarked;
    return [
      _Box([
        Semantics(
            liveRegion: true,
            child: _Title(
                _expired ? 'Temps écoulé, copie remise' : 'Copie remise')),
        const SizedBox(height: 4),
        Text('${p.format.title} · ${p.subject} · ${p.scope}'),
        const Divider(height: 26),
        if (copy.automaticTotal > 0) ...[
          Text('${formatMark(copy.automaticMark)} / 20',
              style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: cs.primary)),
          Text(
              'Note automatique, sur les ${_count(p.automatic, 'question')} courte${p.automatic > 1 ? 's' : ''} seulement.'),
        ],
        if (p.written > 0) ...[
          _gap,
          const Text('Copie entière', style: _strong),
          const SizedBox(height: 4),
          Semantics(
              liveRegion: true,
              child: Text(
                  waiting > 0
                      ? 'Il te reste ${_count(waiting, 'réponse')} à noter dans la partie rédigée.'
                      : '${unitsMark(copy.total)} / 20, dont ${unitsMark(copy.writtenScore)} sur ${unitsMark(copy.writtenTotal)} pour la partie rédigée, auto-évaluée.',
                  style: const TextStyle(height: 1.4))),
        ],
        _gap,
        Text(
            switch (_save) {
              _Save.none =>
                'Ta note auto-évaluée n’est pas enregistrée dans ton parcours.',
              _Save.pending => 'Enregistrement du résultat…',
              _Save.done => p.written > 0
                  ? 'Résultat automatique enregistré dans ton parcours. La partie auto-évaluée n’y figure pas.'
                  : 'Résultat enregistré dans ton parcours.',
              _Save.failed =>
                'Enregistrement non confirmé. Vérifie ton historique.',
              _Save.foreign =>
                'Résultat non enregistré : ton parcours actuel est ${study.label}.',
            },
            style: TextStyle(height: 1.4, color: cs.onSurfaceVariant)),
        const SizedBox(height: 4),
        Text('Cette copie s’efface quand tu quittes la page.',
            style: TextStyle(height: 1.4, color: cs.onSurfaceVariant)),
      ]),
      _chapterMarks(copy),
      if (missed.isNotEmpty) ...[
        FilledButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) =>
                    Practice.retry(questions: missed, subject: p.subject))),
            child: Text('Refaire mes erreurs (${missed.length})')),
        _near,
      ],
      OutlinedButton(
          onPressed: _again, child: const Text('Composer une autre épreuve')),
      _gap,
      if (p.written > 0) ...[
        const _Title('Partie rédigée'),
        const SizedBox(height: 4),
        const Text(
            'Compare ta copie au corrigé, étape par étape, puis donne-toi des points avec honnêteté.'),
        const SizedBox(height: 10),
        for (final (i, q) in p.questions.indexed)
          if (q.written) _selfMark(copy, i, q),
      ],
      if (p.automatic > 0) ...[
        const _Title('Questions courtes'),
        const SizedBox(height: 10),
        for (final (i, q) in p.questions.indexed)
          if (!q.written) _checked(copy, i, q),
      ],
    ];
  }

  Widget _chapterMarks(ExamCopy copy) {
    final rows = copy.chapters, urgent = copy.urgent;
    return _Box([
      const _Title('Par chapitre'),
      if (copy.unmarked > 0) ...[
        const SizedBox(height: 4),
        const Text('Les réponses rédigées non notées ne comptent pas encore.'),
      ],
      const SizedBox(height: 10),
      for (final c in rows)
        Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.title, style: _strong),
              Text('${unitsMark(c.score)} sur ${unitsPoints(c.total)}'),
              const SizedBox(height: 5),
              ExcludeSemantics(
                  child: LinearProgressIndicator(value: c.score / c.total)),
            ])),
      if (urgent.isNotEmpty) ...[
        const Divider(height: 18),
        const Text('À relire en premier', style: _strong),
        const SizedBox(height: 4),
        for (final (i, c) in urgent.indexed)
          Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('${i + 1}. ${c.title}',
                  style: const TextStyle(height: 1.4))),
      ] else if (rows.isNotEmpty) ...[
        const Divider(height: 18),
        const Text('Tous tes chapitres sont au-dessus de 14 / 20.'),
      ]
    ]);
  }

  Widget _selfMark(ExamCopy copy, int i, ExamQuestion q) {
    final given = (copy.answers[i] ?? '').trim();
    final steps = {
      for (final part in const [0, 1, 2, 3, 4]) (q.units * part / 4).round()
    };
    final mine = copy.marks[i];
    return _Box([
      Text('Question ${i + 1} · ${unitsPoints(q.units)}', style: _strong),
      if (q.part.isNotEmpty) Text(q.part),
      Text(q.chapter,
          style:
              TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      _near,
      if (q.context.isNotEmpty &&
          (i == 0 || copy.paper.questions[i - 1].context != q.context)) ...[
        Text(q.context, style: const TextStyle(height: 1.4)),
        _near
      ],
      Text(q.card.prompt, style: _lead),
      _near,
      Text(given.isNotEmpty
          ? 'Ta réponse : $given'
          : copy.onPaper.contains(i)
              ? 'Ta réponse est sur ta feuille.'
              : 'Sans réponse. Si tu as rédigé sur ta feuille, donne-toi tes points.'),
      _gap,
      const Text('Corrigé',
          style: TextStyle(color: jade, fontWeight: FontWeight.bold)),
      for (final (n, s) in q.solution.indexed)
        Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(q.solution.length == 1 ? s : '${n + 1}. $s',
                style: const TextStyle(height: 1.4))),
      _gap,
      Text(mine == null
          ? 'Combien de points te donnes-tu ?'
          : 'Tu te donnes ${unitsMark(mine)} sur ${unitsMark(q.units)}.'),
      _near,
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final u in steps)
          _Pick(
              key: ValueKey('note $i $u'),
              label: unitsMark(u),
              spoken:
                  '${unitsMark(u)} sur ${unitsPoints(q.units)}, question ${i + 1}',
              wide: false,
              selected: mine == u,
              onTap: () => _change(() => copy.mark(i, u)))
      ])
    ]);
  }

  Widget _checked(ExamCopy copy, int i, ExamQuestion q) {
    final ok = copy.correct(i), blank = !copy.answered(i);
    final color = ok ? jade : _berry;
    final slip = q.card.accentSlip(copy.answers[i]);
    return _Box([
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(
            ok
                ? Icons.check_circle_rounded
                : blank
                    ? Icons.remove_circle_outline_rounded
                    : Icons.cancel_rounded,
            color: color),
        const SizedBox(width: 8),
        Expanded(
            child: Text(
                'Question ${i + 1} · ${ok ? 'Juste' : blank ? 'Sans réponse' : 'À revoir'} · ${ok ? unitsMark(q.units) : '0'} sur ${unitsMark(q.units)}',
                style: _strong.copyWith(color: color))),
      ]),
      if (q.part.isNotEmpty) ...[const SizedBox(height: 4), Text(q.part)],
      _near,
      Text(q.card.prompt, style: const TextStyle(fontSize: 16, height: 1.4)),
      _near,
      if (!blank) Text('Ta réponse : ${copy.answers[i]!.trim()}'),
      if (!ok || slip)
        Text('Réponse attendue : ${q.card.answer}', style: _strong),
      if (slip)
        Text(ok
            ? 'Réponse acceptée, mais attention aux accents.'
            : 'Tu y es presque : les accents comptent dans cette matière.'),
      if (q.card.feedback.isNotEmpty) ...[
        _near,
        Text(q.card.feedback, style: const TextStyle(height: 1.4))
      ],
    ]);
  }
}
