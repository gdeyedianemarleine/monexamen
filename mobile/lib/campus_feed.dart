import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';

part 'campus_feed_art.dart';

const _ink = Color(0xff181626);
const _violet = Color(0xff6746f6);
const _muted = Color(0xff655f72);
const _ring = SweepGradient(colors: [
  Color(0xffee336b),
  Color(0xffff9350),
  Color(0xffffbc58),
  Color(0xffff486d),
  Color(0xff9941ef),
  Color(0xffee336b),
]);

typedef _Row = Map<String, dynamic>;

/// The caller owns routing, the selected academic profile and content visibility.
class CampusFeed extends StatefulWidget {
  const CampusFeed(
      {super.key,
      this.resumeId,
      required this.rows,
      required this.onOpen,
      required this.onLesson,
      required this.onSubject,
      required this.exam,
      required this.series,
      this.library});
  final String? resumeId;

  /// Présentoir des livres, fourni par le campus.
  final Widget? library;
  final List<_Row> rows;
  final ValueChanged<String> onOpen, onSubject;
  final ValueChanged<_Row> onLesson;
  final String exam, series;
  @override
  State<CampusFeed> createState() => _CampusFeedState();
}

String _field(_Row row, String key) {
  final content = row['content'];
  final value = content is Map ? content[key] : row[key];
  return value is String ? value.trim() : '';
}

String _short(String name) => switch (name) {
      'Mathématiques' => 'Maths',
      'Physique-Chimie' => 'Physique',
      'Sciences de la Vie et de la Terre' => 'SVT',
      'Histoire-Géographie' => 'Histoire-Géo',
      'Éducation musicale' => 'Musique',
      'Arts plastiques' => 'Arts',
      'Philosophie' => 'Philo',
      _ => name,
    };

const _tools = [
  ('Exercices', Icons.edit_note_rounded, Color(0xff6746f6)),
  ('Devoirs', Icons.assignment_outlined, Color(0xff067968)),
  ('Interrogations', Icons.timer_outlined, Color(0xffd12c67)),
  ('Jeux', Icons.sports_esports_outlined, Color(0xffb35107)),
  ('Labo', Icons.science_outlined, Color(0xff1a67d2)),
  ('Annales', Icons.auto_stories_outlined, Color(0xff6040ce)),
  ('Outils', Icons.widgets_outlined, Color(0xffa53289)),
  ('Progression', Icons.insights_rounded, Color(0xff0c7b8e)),
];

class _CampusFeedState extends State<CampusFeed> {
  int index = 0;

  @override
  void didUpdateWidget(CampusFeed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resumeId != widget.resumeId ||
        oldWidget.exam != widget.exam ||
        oldWidget.series != widget.series) index = 0;
  }

  @override
  Widget build(BuildContext context) {
    // Interleave disciplines without changing the order of lessons within one.
    final groups = <String, List<_Row>>{};
    for (final row in widget.rows) {
      final name = _field(row, 'subject');
      if (name.isNotEmpty && _field(row, 'title').isNotEmpty) {
        groups.putIfAbsent(name, () => []).add(row);
      }
    }
    final ordered = <_Row>[];
    final maxDepth =
        groups.values.fold<int>(0, (m, v) => math.max(m, v.length));
    for (var level = 0; level < maxDepth; level++) {
      for (final rows in groups.values) {
        if (level < rows.length) ordered.add(rows[level]);
      }
    }
    if (widget.resumeId != null) {
      final pos = ordered.indexWhere((r) => r['id'] == widget.resumeId);
      if (pos > 0) ordered.insert(0, ordered.removeAt(pos));
    }
    final featured = ordered.take(5).toList();
    final active = featured.isEmpty ? null : featured[index % featured.length];
    final lessons = ordered.where((row) => !identical(row, active)).toList();
    final profile = [widget.exam, widget.series]
        .where((s) => s.trim().isNotEmpty)
        .join(' · ');
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return Material(
        color: Colors.white,
        textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontFamilyFallback: ['DejaVu'],
            color: _ink,
            fontSize: 15),
        child: SafeArea(
            bottom: false,
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1112),
                    child: LayoutBuilder(builder: (context, box) {
                      final desktop = box.maxWidth >= 910 && scale < 1.35;
                      final margin = box.maxWidth < 430 ? 16.0 : 28.0;
                      final columns =
                          box.maxWidth >= 740 && scale < 1.45 ? 2 : 1;
                      final hero = _Feature(
                          row: active,
                          resume: widget.resumeId != null &&
                              active?['id'] == widget.resumeId,
                          profile: profile,
                          count: featured.length,
                          index: featured.isEmpty ? 0 : index % featured.length,
                          open: () => active == null
                              ? widget.onOpen('Labo')
                              : widget.onLesson(active),
                          move: (delta) => setState(
                              () => index = (index + delta) % featured.length));
                      final tools = _Tools(onOpen: widget.onOpen);
                      return CustomScrollView(slivers: [
                        SliverToBoxAdapter(
                            child: Padding(
                                padding:
                                    EdgeInsets.fromLTRB(margin, 8, margin, 6),
                                child: _Top(onOpen: widget.onOpen))),
                        if (groups.isNotEmpty)
                          SliverToBoxAdapter(
                              child: _Stories(
                                  subjects: groups.keys.toList(),
                                  margin: margin,
                                  onSubject: widget.onSubject)),
                        SliverPadding(
                            padding: EdgeInsets.symmetric(horizontal: margin),
                            sliver: SliverList.list(children: [
                              const SizedBox(height: 14),
                              if (desktop)
                                Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(flex: 6, child: hero),
                                      const SizedBox(width: 30),
                                      Expanded(
                                          flex: 4,
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const _Heading(
                                                    'Mes raccourcis'),
                                                const SizedBox(height: 14),
                                                tools
                                              ])),
                                    ])
                              else ...[
                                hero,
                                SizedBox(height: featured.length > 1 ? 6 : 18),
                                tools
                              ],
                              if (widget.library != null) ...[
                                const SizedBox(height: 20),
                                widget.library!,
                                const SizedBox(height: 12),
                              ],
                              const SizedBox(height: 15),
                              Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    _Heading(lessons.isEmpty
                                        ? 'Mes cours'
                                        : 'À découvrir'),
                                    TextButton(
                                        onPressed: () => widget.onOpen('Cours'),
                                        style: TextButton.styleFrom(
                                            foregroundColor: _violet),
                                        child: const Text('Tous les cours'))
                                  ]),
                              const SizedBox(height: 9),
                              if (ordered.isEmpty)
                                const Text(
                                    'Aucun cours disponible pour ce profil pour le moment.',
                                    style: TextStyle(color: _muted)),
                            ])),
                        SliverPadding(
                            padding: EdgeInsets.fromLTRB(margin, 0, margin, 30),
                            sliver: SliverList.builder(
                                itemCount: (lessons.length / columns).ceil(),
                                itemBuilder: (context, i) {
                                  final start = i * columns;
                                  return Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 18),
                                      child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            for (int j = 0;
                                                j < columns;
                                                j++) ...[
                                              if (j > 0)
                                                const SizedBox(width: 18),
                                              Expanded(
                                                  child: start + j >=
                                                          lessons.length
                                                      ? const SizedBox.shrink()
                                                      : _LessonCard(
                                                          row: lessons[
                                                              start + j],
                                                          onTap: () => widget
                                                              .onLesson(lessons[
                                                                  start + j]))),
                                            ]
                                          ]));
                                })),
                      ]);
                    })))));
  }
}

class _Heading extends StatelessWidget {
  final String title;
  const _Heading(this.title);
  @override
  Widget build(BuildContext context) => Semantics(
      header: true,
      child: Text(title,
          style: const TextStyle(
              fontWeight: FontWeight.w900, fontSize: 22, letterSpacing: -.8)));
}

class _Top extends StatelessWidget {
  final ValueChanged<String> onOpen;
  const _Top({required this.onOpen});

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
            child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(children: [
                      const CustomPaint(size: Size(35, 35), painter: _Mark()),
                      const SizedBox(width: 7),
                      const Text('MISSION',
                          style: TextStyle(
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1.2,
                              fontSize: 25)),
                    ])))),
        for (final action in const [
          ('Recherche', Icons.search_rounded),
          ('Agenda', Icons.calendar_today_outlined),
          ('Profil', Icons.person_outline_rounded)
        ])
          IconButton(
              tooltip: action.$1,
              onPressed: () => onOpen(action.$1),
              icon: action.$1 == 'Profil'
                  ? CircleAvatar(
                      radius: 18,
                      backgroundColor: const Color(0xffede8ff),
                      child: Icon(action.$2, color: _violet))
                  : Icon(action.$2,
                      size: action.$1 == 'Recherche' ? 27 : 22, color: _ink)),
      ]);
}

class _Stories extends StatefulWidget {
  final List<String> subjects;
  final ValueChanged<String> onSubject;
  final double margin;
  const _Stories(
      {required this.subjects, required this.onSubject, required this.margin});
  @override
  State<_Stories> createState() => _StoriesState();
}

class _StoriesState extends State<_Stories> {
  final controller = ScrollController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void scroll(int direction) {
    controller.animateTo(
        (controller.offset + direction * 300)
            .clamp(0.0, controller.position.maxScrollExtent),
        duration: Duration(
            milliseconds: MediaQuery.disableAnimationsOf(context) ? 1 : 300),
        curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final scale = MediaQuery.textScalerOf(context).scale(13);
        final width = math.max(83.0, scale * 6.7);
        final arrows = c.maxWidth > 680 &&
            widget.subjects.length * width + 2 * widget.margin > c.maxWidth;
        return SizedBox(
            height: 88 + scale * 1.6,
            child: Row(children: [
              if (arrows)
                IconButton(
                    tooltip: 'Matières précédentes',
                    onPressed: () => scroll(-1),
                    icon: const Icon(Icons.chevron_left)),
              Expanded(
                  child: ScrollConfiguration(
                      behavior: ScrollConfiguration.of(context)
                          .copyWith(dragDevices: {
                        ...ScrollConfiguration.of(context).dragDevices,
                        PointerDeviceKind.mouse,
                      }),
                      child: ListView.builder(
                          controller: controller,
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.symmetric(
                              horizontal: arrows ? 0 : widget.margin - 6),
                          itemCount: widget.subjects.length,
                          itemExtent: width,
                          itemBuilder: (context, i) {
                            final name = widget.subjects[i];
                            final art = _art(name);
                            return Semantics(
                                button: true,
                                label: name,
                                excludeSemantics: true,
                                onTap: () => widget.onSubject(name),
                                child: InkWell(
                                    borderRadius: BorderRadius.circular(18),
                                    onTap: () => widget.onSubject(name),
                                    child: Column(children: [
                                      const SizedBox(height: 5),
                                      Container(
                                          width: 72,
                                          height: 72,
                                          padding: const EdgeInsets.all(3),
                                          decoration: const BoxDecoration(
                                              shape: BoxShape.circle,
                                              gradient: _ring),
                                          child: DecoratedBox(
                                              decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: Color.lerp(
                                                      Colors.white,
                                                      art.$2,
                                                      .16),
                                                  border: Border.all(
                                                      color: Colors.white,
                                                      width: 3)),
                                              child: Padding(
                                                  padding:
                                                      const EdgeInsets.all(5),
                                                  child: CustomPaint(
                                                      painter: _Illustration(
                                                          art.$1))))),
                                      const SizedBox(height: 5),
                                      Text(_short(name),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600)),
                                    ])));
                          }))),
              if (arrows)
                IconButton(
                    tooltip: 'Matières suivantes',
                    onPressed: () => scroll(1),
                    icon: const Icon(Icons.chevron_right)),
            ]));
      });
}

class _Feature extends StatelessWidget {
  final _Row? row;
  final VoidCallback open;
  final ValueChanged<int> move;
  final int count, index;
  final String profile;
  final bool resume;
  const _Feature(
      {required this.row,
      required this.open,
      required this.count,
      required this.index,
      required this.move,
      required this.resume,
      required this.profile});
  @override
  Widget build(BuildContext context) {
    final subject = row == null ? 'Labo' : _field(row!, 'subject');
    final title =
        row == null ? 'Explore le laboratoire' : _field(row!, 'title');
    final art = _art(subject);
    final reduced = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(builder: (context, c) {
      final large = c.maxWidth >= 490;
      final vertical =
          MediaQuery.textScalerOf(context).scale(16) > 21 || c.maxWidth < 280;
      final size = vertical ? 122.0 : math.min(207.0, c.maxWidth * .44);
      final picture = TweenAnimationBuilder<double>(
          key: ValueKey((subject, title)),
          tween: Tween(begin: reduced ? 1 : 0.82, end: 1),
          curve: Curves.easeOutBack,
          duration: Duration(milliseconds: reduced ? 0 : 480),
          builder: (context, v, child) =>
              Transform.scale(scale: v, child: child),
          child: CustomPaint(
              size: Size.square(size), painter: _Illustration(art.$1)));
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GestureDetector(
            onHorizontalDragEnd: count < 2
                ? null
                : (e) {
                    final v = e.primaryVelocity ?? 0;
                    if (v.abs() > 90) move(v < 0 ? 1 : -1);
                  },
            child: Semantics(
                button: true,
                label: '$subject · $title · $profile',
                onTap: open,
                excludeSemantics: true,
                child: Material(
                    borderRadius: BorderRadius.circular(25),
                    clipBehavior: Clip.antiAlias,
                    color: art.$2,
                    child: InkWell(
                        onTap: open,
                        child: Ink(
                            decoration: BoxDecoration(
                                gradient: LinearGradient(
                                    colors: [art.$2, art.$3],
                                    begin: Alignment.centerLeft,
                                    end: Alignment.topRight)),
                            child: Stack(
                                alignment: Alignment.centerLeft,
                                children: [
                                  const Positioned.fill(
                                      child: IgnorePointer(
                                          child:
                                              CustomPaint(painter: _Orbit()))),
                                  if (!vertical)
                                    Positioned(right: 5, child: picture),
                                  ConstrainedBox(
                                      constraints: BoxConstraints(
                                          minHeight: large ? 222 : 186),
                                      child: Padding(
                                          padding: EdgeInsets.fromLTRB(
                                              large ? 28 : 20,
                                              large ? 28 : 20,
                                              vertical ? 20 : size - 2,
                                              large ? 28 : 20),
                                          child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                if (vertical)
                                                  Center(child: picture),
                                                Text(
                                                    [_short(subject), profile]
                                                        .where(
                                                            (v) => v.isNotEmpty)
                                                        .join('  •  '),
                                                    style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w700)),
                                                const SizedBox(height: 12),
                                                Text(title,
                                                    maxLines:
                                                        vertical ? null : 4,
                                                    overflow: vertical
                                                        ? null
                                                        : TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                        color: Colors.white,
                                                        fontSize:
                                                            large ? 32 : 24,
                                                        height: 1.09,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        letterSpacing: -.65)),
                                                SizedBox(
                                                    height: large ? 30 : 21),
                                                DecoratedBox(
                                                    decoration: BoxDecoration(
                                                        color: Colors.white,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(30)),
                                                    child: Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                                horizontal: 12,
                                                                vertical: 10),
                                                        child: Row(
                                                            mainAxisSize:
                                                                MainAxisSize
                                                                    .min,
                                                            children: [
                                                              Icon(
                                                                  Icons
                                                                      .play_arrow_rounded,
                                                                  color: art.$2,
                                                                  size: 21),
                                                              const SizedBox(
                                                                  width: 3),
                                                              Flexible(
                                                                  child: Text(
                                                                      row ==
                                                                              null
                                                                          ? 'Explorer'
                                                                          : resume
                                                                              ? 'Reprendre'
                                                                              : 'Commencer',
                                                                      style: TextStyle(
                                                                          color: art
                                                                              .$2,
                                                                          fontWeight: FontWeight
                                                                              .w800,
                                                                          fontSize:
                                                                              14))),
                                                            ]))),
                                              ]))),
                                ])))))),
        if (count > 1)
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(
                onPressed: () => move(-1),
                tooltip: 'Cours précédent',
                icon: const Icon(Icons.chevron_left_rounded, color: _muted)),
            Semantics(
                label: 'Cours ${index + 1} sur $count',
                liveRegion: true,
                child: Row(children: [
                  for (int i = 0; i < count; i++)
                    AnimatedContainer(
                        duration: Duration(milliseconds: reduced ? 0 : 220),
                        width: i == index ? 21 : 7,
                        height: 7,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                            color:
                                i == index ? _violet : const Color(0xffdedbe9),
                            borderRadius: BorderRadius.circular(6))),
                ])),
            IconButton(
                onPressed: () => move(1),
                tooltip: 'Cours suivant',
                icon: const Icon(Icons.chevron_right_rounded, color: _muted)),
          ]),
      ]);
    });
  }
}

class _Tools extends StatelessWidget {
  final ValueChanged<String> onOpen;
  const _Tools({required this.onOpen});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final width = c.maxWidth;
        final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
        final columns = width >= 288 * scale
            ? 4
            : width >= 144 * scale
                ? 2
                : 1;
        return Wrap(runSpacing: 16, children: [
          for (final item in _tools)
            SizedBox(
                width: width / columns,
                child: InkWell(
                    onTap: () => onOpen(item.$1),
                    borderRadius: BorderRadius.circular(15),
                    child: Column(children: [
                      Container(
                          width: 51,
                          height: 51,
                          decoration: BoxDecoration(
                              color: item.$3.withValues(alpha: .10),
                              borderRadius: BorderRadius.circular(17)),
                          child: Icon(item.$2, color: item.$3, size: 27)),
                      const SizedBox(height: 6),
                      Text(item.$1 == 'Interrogations' ? 'Interros' : item.$1,
                          semanticsLabel: item.$1,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 12.0, fontWeight: FontWeight.w600)),
                    ]))),
        ]);
      });
}

class _LessonCard extends StatelessWidget {
  final _Row row;
  final VoidCallback onTap;
  const _LessonCard({required this.row, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final subject = _field(row, 'subject');
    final skill = _field(row, 'skill');
    final art = _art(subject);
    return Material(
        color: Color.lerp(Colors.white, art.$2, .055),
        borderRadius: BorderRadius.circular(21),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
            onTap: onTap,
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        CustomPaint(
                            size: const Size.square(58),
                            painter: _Illustration(art.$1)),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(subject,
                                  style: TextStyle(
                                      color: art.$2,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700)),
                              const SizedBox(height: 3),
                              Text(_field(row, 'title'),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 17,
                                      height: 1.2)),
                            ])),
                        Icon(Icons.arrow_outward_rounded,
                            color: art.$2, size: 21),
                      ]),
                      if (skill.isNotEmpty) ...[
                        const SizedBox(height: 11),
                        Text(skill,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Color(0xff514b60),
                                height: 1.35,
                                fontSize: 14))
                      ],
                    ]))));
  }
}
