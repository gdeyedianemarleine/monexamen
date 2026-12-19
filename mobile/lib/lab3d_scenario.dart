import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'account.dart';
import 'api_config.dart' show offline;
import 'lab3d_model.dart';

class LabScenario {
  final LabPhysics start, end;
  final String context, goal, camera, light;
  final bool online;
  const LabScenario._(this.start, this.end, this.context, this.goal,
      this.camera, this.light, this.online);
  static const views = ['front', 'left', 'right'];
  static const lights = ['aube', 'azur', 'aurore'];
  static const goals = {
    'compare': 'Comparer deux essais',
    'target': 'Retrouver un réglage'
  };
  static const _values = {
    LabScene.projectile: (8, 16, 1, 19, 28, 1),
    LabScene.pendulum: (35, 95, 5, 115, 225, 5),
    LabScene.orbit: (400, 2000, 100, 3000, 16000, 500),
  };
  static const _contexts = {
    LabScene.projectile: [
      'La balle traverse un terrain virtuel sous les projecteurs.',
      'Une équipe simule la trajectoire de son ballon au stade.'
    ],
    LabScene.pendulum: [
      'Un atelier virtuel étudie le balancier d’une horloge.',
      'Un musée anime un pendule dans son hall des sciences.'
    ],
    LabScene.orbit: [
      'Un satellite observe le littoral depuis son orbite circulaire.',
      'Une mission spatiale étudie les nuages au-dessus des océans.'
    ],
  };
  factory LabScenario.local(LabScene scene, String goal, {Random? seed}) {
    final rng = seed ?? Random();
    T pick<T>(List<T> choices) => choices[rng.nextInt(choices.length)];
    int one(int lo, int hi, int step) =>
        lo + step * rng.nextInt((hi - lo) ~/ step + 1);
    final (l, m, i, n, h, j) = _values[scene]!;
    return LabScenario.parse({
      'scene': scene.name,
      'goal': goal,
      'low': one(l, m, i),
      'high': one(n, h, j),
      'angle': one(15, 65, 5),
      'descending': rng.nextBool(),
      'camera': pick(views),
      'light': pick(lights),
      'context': pick(_contexts[scene]!),
    }, scene, goal, online: false);
  }
  factory LabScenario.parse(Object? doc, LabScene scene, String goal,
      {bool online = true}) {
    if (doc is! Map ||
        doc.length != 9 ||
        doc['scene'] != scene.name ||
        doc['goal'] != goal ||
        !goals.containsKey(goal) ||
        !views.contains(doc['camera']) ||
        !lights.contains(doc['light']) ||
        doc['descending'] is! bool ||
        doc['context'] is! String ||
        !RegExp(r"^[A-Za-zÀ-ÖØ-öø-ÿŒœ][A-Za-zÀ-ÖØ-öø-ÿŒœ ’',-]{18,148}[.]$")
            .hasMatch(doc['context'])) {
      throw const FormatException();
    }
    final (l, m, i, n, h, j) = _values[scene]!;
    int read(String key, int min, int max, int step) {
      final value = doc[key];
      if (value is! int ||
          value < min ||
          value > max ||
          (value - min) % step != 0) throw const FormatException();
      return value;
    }

    final angle = read('angle', 15, 65, 5).toDouble();
    LabPhysics model(int v) =>
        LabPhysics(scene, v / (scene == LabScene.pendulum ? 100 : 1), angle);
    final low = model(read('low', l, m, i)),
        high = model(read('high', n, h, j));
    return LabScenario._(
        doc['descending'] ? high : low,
        doc['descending'] ? low : high,
        doc['context'],
        goal,
        doc['camera'],
        doc['light'],
        online);
  }
  String get label => start.stats.first.$1.toLowerCase();
  String get fixed =>
      '${start.scene.second.label} à ${start.scene.second.display(start.b)}';
  bool get increasing => end.a > start.a;
  String get task => goal == 'target'
      ? '$fixed. Ajuste le premier curseur pour obtenir une $label de ${end.stats.first.$2}.'
      : '$fixed. Que devient la $label quand la valeur de « ${start.scene.first.label} » passe de ${start.scene.first.display(start.a)} à ${start.scene.first.display(end.a)} ?';
  String get hint => goal == 'target'
      ? 'Essaie ${start.scene.first.display(end.a)}. $fixed.'
      : start.scene.explanation;
  bool reached(LabPhysics p) =>
      p.scene == end.scene && (p.a - end.a).abs() < 1e-7 && p.b == end.b;
  String get comparison =>
      'La $label passe de ${start.stats.first.$2} à ${end.stats.first.$2}. ${switch (start.scene) {
        LabScene.projectile =>
          'À angle fixe, la portée est proportionnelle au carré de la vitesse.',
        LabScene.pendulum =>
          'À amplitude fixe, la période varie comme la racine carrée de la longueur.',
        LabScene.orbit => 'La période augmente avec le rayon de l’orbite.',
      }}';
}

/// The scenario picker never reads the local assistant's text field.
class ScenarioPicker extends StatefulWidget {
  final LabScene scene;
  const ScenarioPicker(this.scene, {super.key});
  @override
  State<ScenarioPicker> createState() => _ScenarioPickerState();
}

class _ScenarioPickerState extends State<ScenarioPicker> {
  String goal = 'compare';
  String? error;
  bool waiting = false;
  Future<void> online() async {
    if (offline) return;
    final owner = account.id;
    if (owner == null) {
      setState(() => error =
          'Connecte-toi pour utiliser la génération en ligne. Le mode local reste disponible.');
      return;
    }
    final approved = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Autoriser cet envoi ?'),
                scrollable: true,
                content: Text(
                    'Le serveur transmet à OpenAI, directement ou via Neon, la scène « ${widget.scene.title} » et l’objectif « ${LabScenario.goals[goal]} ». Ton nom, ton compte et tes commandes libres restent hors de cet envoi.\n\nLe serveur vérifie ton compte et compte les demandes. La réponse peut contenir une erreur. Si tu es mineur, demande d’abord l’accord de ton responsable légal. Tu peux choisir le mode local sans envoi.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Annuler')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Autoriser une fois'))
                ]));
    if (!mounted || approved != true || owner != account.id) return;
    setState(() {
      error = null;
      waiting = true;
    });
    try {
      final r = await account
          .labAi({'scene': widget.scene.name, 'goal': goal, 'consent': true});
      if (!mounted) return;
      if (r.statusCode != 200) {
        setState(() => error = switch (r.statusCode) {
              401 => 'Session expirée. Reconnecte-toi.',
              429 => 'Limite atteinte. Choisis le mode local.',
              503 => 'Génération en ligne indisponible. Choisis le mode local.',
              _ => 'Aucun scénario reçu. Le mode local reste disponible.',
            });
        return;
      }
      final value = jsonDecode(utf8.decode(r.bodyBytes));
      final result = LabScenario.parse(value['scenario'], widget.scene, goal);
      if (owner == account.id) Navigator.of(context).pop(result);
    } catch (_) {
      if (mounted)
        setState(() => error =
            'Scénario indisponible ou invalide. Réessaie en mode local.');
    } finally {
      if (mounted) setState(() => waiting = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
      child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Créer un scénario • ${widget.scene.title}',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            const Text(
                'Choisis un objectif. Le simulateur calculera les résultats des deux configurations.'),
            const SizedBox(height: 10),
            Wrap(spacing: 8, children: [
              for (final entry in LabScenario.goals.entries)
                ChoiceChip(
                    label: Text(entry.value),
                    selected: goal == entry.key,
                    onSelected: waiting
                        ? null
                        : (_) => setState(() => goal = entry.key))
            ]),
            const SizedBox(height: 14),
            FilledButton.icon(
                onPressed: waiting
                    ? null
                    : () => Navigator.pop(
                        context, LabScenario.local(widget.scene, goal)),
                icon: const Icon(Icons.shuffle),
                label: const Text('Générer hors ligne')),
            if (!offline)
              OutlinedButton.icon(
                  onPressed: waiting ? null : online,
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Générer avec l’IA en ligne')),
            if (waiting) const LinearProgressIndicator(),
            if (error != null)
              Semantics(
                  liveRegion: true,
                  child: Text(error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error))),
            const SizedBox(height: 8),
            const Text(offline
                ? 'Les paramètres et les réponses sont calculés sur cet appareil.'
                : 'Hors ligne, les paramètres sont tirés localement. En ligne, une IA propose le contexte et les réglages après ton accord.'),
          ])));
}
