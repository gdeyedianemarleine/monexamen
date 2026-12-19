import 'package:flutter/material.dart';
import 'lab3d_model.dart';
import 'lab3d_scenario.dart';
import 'lab3d_painter.dart';
import 'lab3d_assistant.dart';

const _night = Color(0xff0b0d20),
    _panel = Color(0xff171a35),
    _violet = Color(0xff6746f6),
    _mint = Color(0xff72f3d4),
    _muted = Color(0xffbec3e4);

class Lab3D extends StatefulWidget {
  final String? initialModel;
  const Lab3D({super.key, this.initialModel});
  @override
  State<Lab3D> createState() => _LabState();
}

class _LabState extends State<Lab3D> with SingleTickerProviderStateMixin {
  late final AnimationController clock = AnimationController(
      vsync: this, value: p.scene == LabScene.orbit ? 0.78 : 0.39);
  late LabPhysics p = LabPhysics(LabScene.from(widget.initialModel));
  final coachKey = GlobalKey();
  final sceneKey = GlobalKey();
  LabScenario? scenario;
  bool? prediction;
  void clearScenario() {
    scenario = null;
    prediction = null;
    reveal = false;
    response = null;
  }

  Future<void> generate(BuildContext localContext) async {
    FocusScope.of(context).unfocus();
    setState(() => clock.stop());
    final result = await showModalBottomSheet<LabScenario>(
        context: localContext,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => ScenarioPicker(p.scene));
    if (!mounted || result == null) return;
    setState(() {
      clearScenario();
      update(result.start);
      scenario = result;
      resetCamera();
      clock.value = p.scene == LabScene.orbit ? 0.78 : 0.39;
      rate = 1;
    });
    final target = sceneKey.currentContext;
    if (target != null) Scrollable.ensureVisible(target);
  }

  Widget mission(LabScenario task) {
    final compare = task.goal == 'compare';
    final correct = compare ? prediction == task.increasing : task.reached(p);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
            child: title(
                correct ? Icons.check_circle_outline : Icons.flag_outlined,
                correct
                    ? 'Défi réussi !'
                    : task.online
                        ? 'Scénario IA • à vérifier'
                        : 'Scénario local')),
        icon('Quitter le scénario', Icons.close, clearScenario)
      ]),
      Text(task.context, style: const TextStyle(color: _muted)),
      const SizedBox(height: 8),
      Text(task.task),
      if (compare) ...[
        Wrap(spacing: 8, children: [
          for (final answer in [true, false])
            ChoiceChip(
                label: Text(answer ? 'Elle augmente' : 'Elle diminue'),
                selected: prediction == answer,
                onSelected: (_) => setState(() {
                      prediction = answer;
                      update(task.end);
                      clock.value = 0;
                    })),
        ]),
        if (prediction != null) ...[
          Semantics(
              liveRegion: true,
              child: Text(
                  '${correct ? 'Exact !' : 'Revois les deux essais.'} ${task.comparison}',
                  style: const TextStyle(color: _mint))),
          Wrap(spacing: 8, children: [
            for (final entry
                in {'Essai A': task.start, 'Essai B': task.end}.entries)
              OutlinedButton(
                  onPressed: () => setState(() {
                        update(entry.value);
                        clock.value = 0;
                      }),
                  child: Text(entry.key)),
          ]),
        ]
      ] else ...[
        if (correct)
          Text(task.comparison, style: const TextStyle(color: _mint)),
        if (reveal) Text(task.hint, style: const TextStyle(color: _mint)),
        TextButton(
            onPressed: () => setState(() => reveal = !reveal),
            child: Text(reveal ? 'Masquer l’indice' : 'Voir un indice')),
      ]
    ]);
  }

  final input = TextEditingController();
  double yaw = 0.36, pitch = 0.33, zoom = 1, scaleStart = 1, rate = 1;
  String? response;
  bool reveal = false;
  @override
  void initState() {
    super.initState();
    resetCamera();
  }

  @override
  void dispose() {
    clock.dispose();
    input.dispose();
    super.dispose();
  }

  bool get reduced => MediaQuery.disableAnimationsOf(context);
  void play() {
    if (reduced) {
      clock.value = clock.value >= 1 ? 0 : (clock.value + .1).clamp(0, 1);
      return;
    }
    clock.repeat(
        period: Duration(
            microseconds: (p.period / p.timeScale / rate * 1e6).round()));
  }

  void update(LabPhysics next) {
    final moving = clock.isAnimating;
    final changed = next.scene != p.scene;
    p = next;
    if (changed) {
      clearScenario();
      clock.value = p.scene == LabScene.orbit ? 0.78 : 0.39;
      resetCamera();
    }
    if (moving) play();
  }

  void resetCamera() {
    final azimuth = switch (scenario?.camera) {
      'left' => -0.54,
      'front' => 0.0,
      'right' => 0.54,
      _ => 0.36
    };
    yaw = p.scene == LabScene.orbit ? 3.14 - azimuth : azimuth;
    pitch = 0.33;
    zoom = 1;
  }

  void changeRate(double value) {
    rate = value;
    if (clock.isAnimating) play();
  }

  void reset() {
    clearScenario();
    clock.value = 0;
    rate = 1;
    update(LabPhysics(p.scene));
    resetCamera();
    reveal = false;
  }

  void command(String query) {
    final nlp = LabAssistant.instance;
    final intent = nlp.classify(query);
    FocusScope.of(context).unfocus();
    input.clear();
    setState(() {
      if (RegExp(r'[0-9]').hasMatch(query)) {
        final (result, message) = nlp.adjust(intent, query, p);
        if (result != null) update(result);
        response = message;
        return;
      }
      switch (intent) {
        case LabIntent.projectile || LabIntent.orbit || LabIntent.pendulum:
          clearScenario();
          update(LabPhysics(LabScene.from(intent.name)));
          response = 'Expérience sélectionnée • ${p.scene.title}';
        case LabIntent.play:
          play();
          response = reduced ? 'Avance d’un pas.' : 'Animation en cours.';
        case LabIntent.stop:
          clock.stop();
          response = 'Animation en pause.';
        case LabIntent.slow:
          changeRate(0.5);
          play();
          response = reduced ? 'Avance d’un pas.' : 'Lecture à mi-vitesse.';
        case LabIntent.reset:
          reset();
          response = 'Retour aux paramètres initiaux.';
        case LabIntent.explain:
          response = p.scene.explanation;
        case LabIntent.hint:
          response = scenario?.hint ?? p.scene.hint;
        default:
          response =
              'Essaie « pendule », « angle 45° », « lance », « pause », « formule » ou « indice ».';
      }
    });
  }

  Widget card(List<Widget> children) => Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
          color: _panel,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xff2b3051))),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: children));
  Widget title(IconData icon, String text) => Row(children: [
        Icon(icon, color: _mint, size: 21),
        const SizedBox(width: 10),
        Expanded(
            child: Text(text,
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)))
      ]);
  Widget icon(String label, IconData glyph, VoidCallback fn) => IconButton(
      tooltip: label, onPressed: () => setState(fn), icon: Icon(glyph));
  Widget selector() => Wrap(spacing: 8, runSpacing: 6, children: [
        for (final s in LabScene.values)
          ChoiceChip(
              selected: p.scene == s,
              showCheckmark: false,
              selectedColor: _violet,
              backgroundColor: _panel,
              avatar: Icon(
                  [
                    Icons.sports_baseball_outlined,
                    Icons.timelapse,
                    Icons.public
                  ][s.index],
                  size: 18,
                  color: Colors.white),
              label: Text(s.title,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600)),
              onSelected: (_) => setState(() {
                    clearScenario();
                    update(LabPhysics(s));
                    response = null;
                  })),
        Builder(
            builder: (local) => ActionChip(
                avatar: const Icon(Icons.auto_awesome_outlined,
                    size: 18, color: _mint),
                label: const Text('Créer un scénario'),
                onPressed: () => generate(local))),
      ]);
  Widget camera() => ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: ColoredBox(
          color: _panel,
          child: Column(children: [
            LayoutBuilder(
                builder: (context, bounds) => SizedBox(
                    width: double.infinity,
                    height: (bounds.maxWidth * 0.73).clamp(250.0, 430.0),
                    child: Stack(fit: StackFit.expand, children: [
                      Semantics(
                          label:
                              'Vue 3D • ${p.scene.title}. Glissez pour tourner, pincez pour zoomer.',
                          child: GestureDetector(
                              onScaleStart: (_) => scaleStart = zoom,
                              onScaleUpdate: (e) => setState(() {
                                    yaw += e.focalPointDelta.dx * 0.012;
                                    pitch =
                                        (pitch + e.focalPointDelta.dy * 0.01)
                                            .clamp(0.02, 1.4);
                                    zoom =
                                        (scaleStart * e.scale).clamp(0.65, 1.9);
                                  }),
                              child: RepaintBoundary(
                                  child: CustomPaint(
                                      painter: ExperimentPainter(
                                          p, clock, yaw, pitch, zoom,
                                          light: scenario?.light ?? 'azur'))))),
                      Positioned(
                          top: 8,
                          left: 14,
                          right: 6,
                          child: Row(children: [
                            const Icon(Icons.view_in_ar_rounded,
                                color: _mint, size: 19),
                            const SizedBox(width: 7),
                            Expanded(
                                child: AnimatedBuilder(
                                    animation: clock,
                                    builder: (_, child) {
                                      final time = clock.value * p.period;
                                      return Text(
                                          p.scene == LabScene.orbit
                                              ? '${fmt3(time / 60)} min'
                                              : '${fmt3(time, 2)} s',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: _mint));
                                    })),
                            icon('Recentrer la caméra',
                                Icons.center_focus_strong, resetCamera),
                          ])),
                      Positioned(
                          bottom: 3,
                          left: 5,
                          right: 5,
                          child: Row(children: [
                            icon('Rotation à gauche', Icons.rotate_left,
                                () => yaw -= 0.35),
                            icon('Rotation à droite', Icons.rotate_right,
                                () => yaw += 0.35),
                            const Spacer(),
                            icon('Zoom arrière', Icons.remove_circle_outline,
                                () => zoom = (zoom - 0.15).clamp(0.65, 1.9)),
                            icon('Zoom avant', Icons.add_circle_outline,
                                () => zoom = (zoom + 0.15).clamp(0.65, 1.9)),
                          ])),
                    ]))),
            Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                    p.scene == LabScene.orbit
                        ? 'Temps simulé • vitesse accélérée'
                        : '1 carreau au sol ≈ ${fmt3(p.grid, 2)} m',
                    style: const TextStyle(color: _muted, fontSize: 13))),
            AnimatedBuilder(
                animation: clock,
                builder: (_, child) => Slider(
                    value: clock.value,
                    activeColor: _mint,
                    semanticFormatterCallback: (x) =>
                        'Progression ${(x * 100).round()} %',
                    onChanged: (v) => setState(() => clock.value = v))),
            Padding(
                padding: const EdgeInsets.only(bottom: 10, left: 8, right: 8),
                child: Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    children: [
                      icon('Réinitialiser', Icons.replay, reset),
                      FilledButton.icon(
                          style: FilledButton.styleFrom(
                              backgroundColor: _violet,
                              foregroundColor: Colors.white),
                          onPressed: () => setState(() {
                                if (clock.isAnimating) {
                                  clock.stop();
                                } else {
                                  play();
                                }
                              }),
                          icon: Icon(clock.isAnimating
                              ? Icons.pause
                              : Icons.play_arrow),
                          label: Text(clock.isAnimating
                              ? 'Pause'
                              : reduced
                                  ? 'Pas à pas'
                                  : 'Lancer')),
                      if (!reduced)
                        TextButton(
                            onPressed: () => setState(() => changeRate(rate == 1
                                ? 0.5
                                : rate == 0.5
                                    ? 0.25
                                    : 1)),
                            child: Text(
                                '×${fmt3(rate * p.timeScale, rate == 0.25 && p.timeScale == 1 ? 2 : rate == 0.5 && p.timeScale == 1 ? 1 : 0)}',
                                style: const TextStyle(color: _mint))),
                    ])),
          ])));
  Widget measurements() => Wrap(
          spacing: 16,
          runSpacing: 10,
          alignment: WrapAlignment.spaceEvenly,
          children: [
            for (final (label, value) in p.stats)
              Column(children: [
                Text(label,
                    style: const TextStyle(color: _muted, fontSize: 13)),
                Text(value,
                    style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: _mint))
              ])
          ]);
  Widget dial(bool first) {
    final d = first ? p.scene.first : p.scene.second, x = first ? p.a : p.b;
    return Column(children: [
      Row(children: [
        Expanded(child: Text(d.label, style: const TextStyle(color: _muted))),
        Text(d.display(x),
            style: const TextStyle(color: _mint, fontWeight: FontWeight.bold))
      ]),
      Semantics(
          label: d.label,
          child: Slider(
              min: d.min,
              max: d.max,
              value: x,
              divisions: ((d.max - d.min) / d.step).round(),
              semanticFormatterCallback: d.display,
              label: d.display(x),
              onChanged: (v) => setState(() {
                    update(
                        LabPhysics(p.scene, first ? v : p.a, first ? p.b : v));
                    response = null;
                  }))),
    ]);
  }

  Widget coach() => card([
        title(Icons.auto_awesome_outlined, 'Assistant IA local'),
        const SizedBox(height: 8),
        const Text('Commandes en français • hors ligne',
            style: TextStyle(color: _muted)),
        const SizedBox(height: 12),
        TextField(
            key: coachKey,
            controller: input,
            maxLength: 100,
            onSubmitted: command,
            textInputAction: TextInputAction.send,
            decoration: InputDecoration(
                filled: true,
                fillColor: _night,
                counterText: '',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                hintText: 'Ex. angle 45°',
                suffixIcon: IconButton(
                    tooltip: 'Envoyer la commande',
                    icon: const Icon(Icons.arrow_upward_rounded, color: _mint),
                    onPressed: () => command(input.text)))),
        const SizedBox(height: 8),
        Wrap(spacing: 7, children: [
          for (final query in [
            switch (p.scene) {
              LabScene.projectile => 'Vitesse 18 m/s',
              LabScene.pendulum => 'Longueur 1 m',
              LabScene.orbit => 'Altitude 800 km'
            },
            'Indice',
            'Formule',
            'Ralentis'
          ])
            ActionChip(label: Text(query), onPressed: () => command(query))
        ]),
        if (response != null)
          Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Semantics(
                  liveRegion: true,
                  child: Text(response!,
                      style: const TextStyle(color: _mint, height: 1.5)))),
        ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Comment ça marche ?',
                style: TextStyle(fontSize: 14)),
            children: const [
              Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                      'Un classifieur compare tes mots et groupes de trois lettres à des exemples français pondérés par TF-IDF. Il reconnaît une commande à la fois. Les réponses utilisent les lois du modèle. Aucune donnée n’est envoyée.',
                      style: TextStyle(color: _muted)))
            ]),
      ]);
  Widget settings() => card([
        title(Icons.tune_rounded, 'Paramètres'),
        const SizedBox(height: 16),
        dial(true),
        dial(false),
        const Divider(),
        const SizedBox(height: 8),
        if (scenario != null)
          mission(scenario!)
        else ...[
          title(p.solved ? Icons.check_circle : Icons.flag_outlined,
              p.solved ? 'Défi réussi !' : 'Défi'),
          const SizedBox(height: 7),
          Text(p.scene.challenge),
          if (reveal)
            Padding(
                padding: const EdgeInsets.only(top: 8),
                child:
                    Text(p.scene.hint, style: const TextStyle(color: _mint))),
          Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                  onPressed: () => setState(() => reveal = !reveal),
                  child: Text(reveal ? 'Masquer l’indice' : 'Voir un indice'))),
        ],
      ]);
  @override
  Widget build(BuildContext context) {
    final theme = ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: const ColorScheme.dark(
            primary: Color(0xffbdaeff), secondary: _mint, surface: _panel),
        scaffoldBackgroundColor: _night,
        sliderTheme: const SliderThemeData(
            activeTrackColor: Color(0xff957cff), thumbColor: _mint));
    const gap = SizedBox(height: 16);
    return Theme(
        data: theme,
        child: Scaffold(
            appBar: AppBar(
                backgroundColor: _night,
                actions: [
                  IconButton(
                      color: _mint,
                      tooltip: 'Assistant IA',
                      icon: const Icon(Icons.auto_awesome_rounded),
                      onPressed: () {
                        final target = coachKey.currentContext;
                        if (target != null)
                          Scrollable.ensureVisible(target,
                              alignment: 0.4,
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 340));
                      })
                ],
                title: const Text('Laboratoire 3D',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            body: SafeArea(
                top: false,
                child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
                    child: Center(
                        child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1120),
                            child: LayoutBuilder(builder: (context, box) {
                              final wide = box.maxWidth >= 880;
                              final viewer = Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    KeyedSubtree(
                                        key: sceneKey, child: camera()),
                                    if (scenario != null)
                                      Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                              8, 10, 8, 0),
                                          child: Text(scenario!.task,
                                              style: const TextStyle(
                                                  color: _mint))),
                                    gap,
                                    measurements(),
                                    gap,
                                    const Text(
                                        'Glisse pour tourner • Pince pour zoomer',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                            color: _muted, fontSize: 13)),
                                  ]);
                              final actions = Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [settings(), gap, coach()]);
                              final law = card([
                                title(Icons.menu_book_outlined,
                                    'Modèle et limites'),
                                gap,
                                Text(
                                    '${p.scene.explanation}${p.scene == LabScene.orbit ? ' Globe illustratif, sans précision cartographique. La grille représente les parallèles et méridiens.' : ' g = 9,81 m/s².'} Les dimensions des objets sont illustratives.',
                                    style: const TextStyle(
                                        height: 1.5, color: _muted))
                              ]);
                              return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    selector(),
                                    gap,
                                    if (wide)
                                      Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                                flex: 3,
                                                child: Column(children: [
                                                  viewer,
                                                  gap,
                                                  law
                                                ])),
                                            const SizedBox(width: 18),
                                            Expanded(flex: 2, child: actions)
                                          ])
                                    else ...[viewer, gap, actions, gap, law]
                                  ]);
                            })))))));
  }
}
