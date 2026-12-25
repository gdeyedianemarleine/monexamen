import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'capsules_pen.dart';
import 'capsules_scenes_culture.dart';
import 'capsules_scenes_maths.dart';
import 'capsules_scenes_sciences.dart';

export 'capsules_pen.dart' show CapsuleSpec;

/// Toutes les capsules embarquées, dans l’ordre de la galerie.
final List<CapsuleSpec> capsules = _arrange();

List<CapsuleSpec> _arrange() {
  final all = [...mathsCapsules, ...sciencesCapsules, ...cultureCapsules];
  const first = ['tir', 'tangente', 'proportion'];
  return [
    for (final id in first) all.firstWhere((c) => c.id == id),
    for (final c in all)
      if (!first.contains(c.id)) c
  ];
}

CapsuleSpec? capsuleById(String id) {
  for (final capsule in capsules) {
    if (capsule.id == id) return capsule;
  }
  return null;
}

/// Capsule associée à une leçon par son titre exact, sa matière et, s’il est
/// présent, son niveau. Renvoie null quand aucune animation ne traite la notion.
Widget? capsuleForLesson(Map<String, dynamic> doc) {
  for (final capsule in capsules) {
    if (doc['subject'] == capsule.subject &&
        (doc['level'] == null || doc['level'] == capsule.level) &&
        capsule.lessons.contains(doc['title'])) {
      return CapsuleView(capsule, key: ValueKey('capsule-${capsule.id}'));
    }
  }
  return null;
}

/// Lecteur d’une capsule. À placer dans une page qui défile.
class CapsuleView extends StatefulWidget {
  const CapsuleView(this.capsule, {super.key});
  final CapsuleSpec capsule;
  @override
  State<CapsuleView> createState() => _CapsuleViewState();
}

class _CapsuleViewState extends State<CapsuleView>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController clock = AnimationController(
      vsync: this,
      animationBehavior: AnimationBehavior.preserve,
      duration: Duration(seconds: widget.capsule.seconds));
  bool reduced = false;
  int stage = 0;

  /// Sans animation, chaque étape montre son état final.
  static const _settled = 1 - 1e-6;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    clock.addListener(_followStage);
    clock.addStatusListener((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final before = reduced;
    reduced = MediaQuery.disableAnimationsOf(context);
    // Un onglet ou une page masqués arrêtent la lecture au lieu de la laisser filer.
    final visible = TickerMode.of(context) && Visibility.of(context);
    if (reduced || !visible) clock.stop();
    if (reduced && !before) {
      clock.value = stage == 3 ? 1 : (stage + _settled) / 4;
    }
  }

  @override
  void didUpdateWidget(CapsuleView old) {
    super.didUpdateWidget(old);
    if (old.capsule.id != widget.capsule.id) {
      clock.stop();
      clock.duration = Duration(seconds: widget.capsule.seconds);
      show(0);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && clock.isAnimating) {
      clock.stop();
      setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    clock.dispose();
    super.dispose();
  }

  void _followStage() {
    final next = math.min(3, (clock.value * 4).floor());
    if (next != stage) setState(() => stage = next);
  }

  void show(int target) => setState(() => clock.value = !reduced
      ? target / 4
      : target == 3
          ? 1
          : (target + _settled) / 4);

  void play() {
    if (reduced) {
      show(stage == 3 ? 0 : stage + 1);
      return;
    }
    setState(() {
      if (clock.isAnimating) {
        clock.stop();
      } else {
        if (clock.isCompleted) clock.reset();
        clock.forward();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.capsule;
    return Container(
        decoration: BoxDecoration(
            color: capsuleNight, borderRadius: BorderRadius.circular(24)),
        padding: const EdgeInsets.all(16),
        child: DefaultTextStyle(
            style: DefaultTextStyle.of(context).style.copyWith(
                fontSize: 16,
                height: 1.35,
                color: Colors.white,
                decoration: TextDecoration.none),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('${c.level}   •   Étape ${stage + 1} sur 4',
                      style: const TextStyle(
                          color: mint, fontWeight: FontWeight.bold)),
                  Semantics(
                      header: true,
                      child: Text(c.title,
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.w800))),
                  const SizedBox(height: 10),
                  CapsuleScene(c, clock: clock),
                  const SizedBox(height: 8),
                  AnimatedBuilder(
                      animation: clock,
                      builder: (_, __) => Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(c.measure(clock.value * 4),
                                    style: const TextStyle(
                                        color: gold,
                                        fontWeight: FontWeight.bold,
                                        fontFeatures: [
                                          FontFeature.tabularFigures()
                                        ])),
                                Slider(
                                    value: clock.value,
                                    activeColor: mint,
                                    inactiveColor: faint,
                                    semanticFormatterCallback: (v) =>
                                        'Étape ${math.min(4, (v * 4).floor() + 1)} sur 4',
                                    onChanged: (v) =>
                                        setState(() => clock.value = v)),
                              ])),
                  Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: [
                        _step('Étape précédente', Icons.skip_previous,
                            stage == 0 ? null : () => show(stage - 1)),
                        FilledButton(
                            onPressed: play,
                            child: Text(reduced
                                ? (stage == 3 ? 'Rejouer' : 'Pas à pas')
                                : clock.isAnimating
                                    ? 'Pause'
                                    : clock.isCompleted
                                        ? 'Rejouer'
                                        : 'Lire')),
                        _step('Étape suivante', Icons.skip_next,
                            stage == 3 ? null : () => show(stage + 1)),
                      ]),
                  const SizedBox(height: 10),
                  Semantics(liveRegion: true, child: Text(c.captions[stage])),
                ])));
  }

  Widget _step(String tip, IconData icon, VoidCallback? onPressed) =>
      IconButton(
          color: Colors.white,
          disabledColor: const Color(0xff6f78ad),
          tooltip: tip,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: onPressed,
          icon: Icon(icon));
}

/// Dessin seul, animé par [clock] ou figé sur [still].
class CapsuleScene extends StatelessWidget {
  const CapsuleScene(this.capsule,
      {super.key, this.clock, this.still = 0, this.labels = true});
  final CapsuleSpec capsule;
  final Animation<double>? clock;
  final double still;
  final bool labels;
  @override
  Widget build(BuildContext context) => RepaintBoundary(
      child: AspectRatio(
          aspectRatio: 340 / capsule.height,
          child: Semantics(
              image: true,
              label: capsule.scene,
              child: CustomPaint(
                  painter: _CapsulePainter(capsule, clock, still, labels)))));
}

class _CapsulePainter extends CustomPainter {
  _CapsulePainter(this.capsule, this.clock, this.still, this.labels)
      : super(repaint: clock);
  final CapsuleSpec capsule;
  final Animation<double>? clock;
  final double still;
  final bool labels;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 340);
    canvas.clipRect(Rect.fromLTWH(0, 0, 340, capsule.height));
    capsule.paint(CapsulePen(canvas, labels: labels),
        clock == null ? still : clock!.value * 4);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CapsulePainter old) =>
      old.capsule != capsule ||
      old.clock != clock ||
      old.still != still ||
      old.labels != labels;
}

const _shortSubjects = {
  'Mathématiques': 'Maths',
  'Physique-Chimie': 'Physique',
  'Sciences de la Vie et de la Terre': 'SVT',
  'Histoire-Géographie': 'Histoire',
  'Éducation musicale': 'Musique',
  'Arts plastiques': 'Arts',
};

/// Galerie filtrable par niveau et par matière, suivie du lecteur.
class CapsuleGallery extends StatefulWidget {
  const CapsuleGallery({super.key});
  @override
  State<CapsuleGallery> createState() => _CapsuleGalleryState();
}

class _CapsuleGalleryState extends State<CapsuleGallery> {
  String level = '', subject = '', selected = capsules.first.id;

  Iterable<CapsuleSpec> get _inLevel =>
      capsules.where((c) => level.isEmpty || c.level == level);
  List<CapsuleSpec> get _shown =>
      _inLevel.where((c) => subject.isEmpty || c.subject == subject).toList();

  void filter({String? newLevel, String? newSubject}) => setState(() {
        level = newLevel ?? level;
        subject = newSubject ?? subject;
        if (!_inLevel.any((c) => c.subject == subject)) subject = '';
        if (!_shown.any((c) => c.id == selected)) selected = _shown.first.id;
      });

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, limits) {
        final wide = limits.maxWidth >= 860;
        final shown = _shown;
        final tiles = [for (final c in shown) _tile(context, c)];
        final player = CapsuleView(capsuleById(selected)!,
            key: ValueKey('capsule-$selected'));
        final filters =
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _chips(wide, [
            for (final value in const ['', 'BEPC', 'BAC'])
              ChoiceChip(
                  label: Text(value.isEmpty ? 'Tout niveau' : value),
                  selected: level == value,
                  onSelected: (_) => filter(newLevel: value))
          ]),
          const SizedBox(height: 4),
          _chips(wide, [
            for (final value in {'', ..._inLevel.map((c) => c.subject)})
              ChoiceChip(
                  tooltip: value.isEmpty ? null : value,
                  label: Text(value.isEmpty
                      ? 'Toute matière'
                      : _shortSubjects[value] ?? value),
                  selected: subject == value,
                  onSelected: (_) => filter(newSubject: value))
          ]),
          Semantics(
              liveRegion: true,
              child: Text(
                  '${shown.length} capsule${shown.length > 1 ? 's' : ''} hors ligne',
                  style: const TextStyle(fontWeight: FontWeight.w700))),
        ]);
        if (wide) {
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
                width: 372,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      filters,
                      const SizedBox(height: 10),
                      Wrap(spacing: 10, runSpacing: 10, children: tiles)
                    ])),
            const SizedBox(width: 24),
            Expanded(child: player)
          ]);
        }
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              filters,
              const SizedBox(height: 6),
              _strip(10, tiles),
              const SizedBox(height: 6),
              player
            ]);
      });

  Widget _chips(bool wide, List<Widget> children) => wide
      ? Wrap(spacing: 6, runSpacing: 4, children: children)
      : _strip(6, children);

  /// Rangée qui défile au doigt comme à la souris.
  Widget _strip(double gap, List<Widget> children) => ScrollConfiguration(
      behavior: ScrollConfiguration.of(context)
          .copyWith(dragDevices: PointerDeviceKind.values.toSet()),
      child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: gap,
              children: children)));

  Widget _tile(BuildContext context, CapsuleSpec c) {
    final active = c.id == selected;
    final cs = Theme.of(context).colorScheme;
    final subject = _shortSubjects[c.subject] ?? c.subject;
    return Semantics(
        button: true,
        selected: active,
        label: '${c.title}, ${c.level}, ${c.subject}',
        excludeSemantics: true,
        onTap: () => setState(() => selected = c.id),
        child: SizedBox(
            width: 117,
            child: Material(
                color: active ? cs.primaryContainer : cs.surface,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                        width: active ? 2.5 : 1,
                        color: active ? cs.primary : cs.outlineVariant)),
                child: InkWell(
                    onTap: () => setState(() => selected = c.id),
                    child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: ColoredBox(
                                      color: capsuleNight,
                                      child: SizedBox(
                                          width: double.infinity,
                                          height: 58,
                                          child: FittedBox(
                                              fit: BoxFit.contain,
                                              child: SizedBox(
                                                  width: 340,
                                                  child: CapsuleScene(c,
                                                      still: c.cover,
                                                      labels: false)))))),
                              const SizedBox(height: 6),
                              Text(c.short,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      height: 1.2)),
                              Text('${c.level} · $subject',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      height: 1.25,
                                      color: cs.onSurfaceVariant)),
                            ]))))));
  }
}
