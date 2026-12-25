import 'media_import.dart';
import 'design.dart';
// Interactive student workspaces. Private demonstration data is never posted.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'lab.dart';
import 'lab3d.dart';
import 'billing.dart';
import 'api_config.dart' show offline;
import 'help_labels.dart';
import 'campus_index.dart' show offlineLabels;
import 'family_labels.dart' show familyLabels;
import 'school_labels.dart' show schoolLabels;
import 'review_labels.dart' show reviewLabels;
import 'audit_labels.dart' show auditLabels;
import 'offline_catalog.dart' show offlineDocuments;
import 'speech_field.dart';
import 'account.dart' show account;
import 'answers.dart';
import 'practice.dart';
import 'study.dart' show study;
import 'catalog.dart' as catalog;

part 'tools_tutor.dart';
part 'tools_search.dart';
part 'tools_exam.dart';
part 'tools_challenge.dart';
part 'tools_workshop.dart';
part 'tools_pass.dart';
part 'tools_support.dart';

const _titles = [
  'Centre IA',
  'Dialogue guidé',
  'Spécialistes',
  'Photo',
  'Reconnaissance de texte',
  'Documents IA',
  'Assistant vocal',
  'Archives IA',
  'Sources IA',
  'Préférences IA',
  'Sessions blanches',
  'Calendrier des épreuves',
  'Inscription',
  'Consignes',
  'Épreuve en cours',
  'Plan des questions',
  'Remise de copie',
  'Résultats',
  'Correction de session',
  'Réclamation',
  'Classement national interne',
  'Classement régional',
  'Classement scolaire',
  'Classement par série',
  'Défis',
  'Badges',
  'Trophées',
  'Niveaux',
  'Statistiques des défis',
  'Récompenses',
  'Cartes mémoire',
  'Carte mentale',
  'Formulaire scientifique',
  'Calculatrice',
  'Courbes',
  'Laboratoire',
  'Simulation',
  'Cahier',
  'Orientation',
  'Recherche globale',
  'Mes droits',
  'Comparatif',
  'Paiement',
  'État du paiement',
  'Reçu',
  'Transactions',
  'Code promotionnel',
  'Invitation',
  'Renouvellement',
  'Aide commerciale',
];
const _groups = [
  'Professeur IA',
  'Examens blancs',
  'Défis et progression',
  'Ateliers',
  'Abonnements'
];
const _colors = [
  Color(0xff6426be),
  Color(0xff184dc3),
  Color(0xff006950),
  Color(0xff4338ca),
  Color(0xff254075)
];
const _icons = [
  Icons.auto_awesome,
  Icons.edit_calendar,
  Icons.emoji_events_outlined,
  Icons.science_outlined,
  Icons.wallet_outlined
];
const _messages = [
  'Recherche locale dans les cours • extraits à relire • aucun envoi',
  'Entraînement local • heure UTC d’Abidjan • hors classement',
  'Activités et résultats personnels • aucune publication',
  'Espace de pratique personnel',
  passDemo
      ? 'Simulation • montants fictifs • aucun débit ni droit réel'
      : 'Seul le statut vérifié par le serveur fait foi.',
];

/// Discard data from the previous learner when the active account changes.
Widget toolsScreen(int id, void Function(int) go) => ListenableBuilder(
    listenable: account,
    builder: (_, child) {
      if (_session.owner != account.id) _session = _Session(account.id);
      return _Workspace(key: ValueKey((account.id, id)), id: id, go: go);
    });

/// Active catalogue only. Never mix published content and the bundled pilot.
Widget courseWorkspace(int id, ValueChanged<int> go, List<_Doc> documents) {
  final owner = account.id;
  final label = study.label;
  final key = (owner, label, Object.hashAll(documents));
  return ListenableBuilder(
      listenable: Listenable.merge([account, study]),
      builder: (_, child) {
        if (owner != account.id || label != study.label) {
          return const Scaffold(
              body: Center(child: Text("Le parcours a changé.")));
        }
        if (_session.owner != owner) _session = _Session(owner);
        if (_session.liveKey != key) {
          _session.liveKey = key;
          final active =
              _session.connected = _Session(owner, connectedMode: true);
          final first =
              documents.isEmpty ? '' : documents.first['subject'] as String;
          active.values.addAll({
            'subject': first,
            'level': study.exam,
            'examLevel': study.exam,
            'examSubject': first
          });
        }
        return _Workspace(
            key: ValueKey((key, id)),
            id: id,
            go: go,
            documents: documents,
            session: _session.connected);
      });
}

class _Workspace extends StatefulWidget {
  const _Workspace(
      {super.key,
      required this.id,
      required this.go,
      this.documents,
      this.session});
  final List<_Doc>? documents;
  final _Session? session;
  final int id;
  final void Function(int) go;
  @override
  State<_Workspace> createState() => _Panel();
}

class _Session {
  _Session(this.owner, {this.connectedMode = false});
  final bool connectedMode;
  Object? liveKey;
  _Session? connected;
  final String? owner;
  String key(String item) => 'mission.tools.v2.${owner ?? "guest"}.$item';

  final Map<String, String> values = {};
  final Map<String, bool> flags = {};
  final tutor = _Tutor();
  late final exam = _Exam(key("exam"), memoryOnly: connectedMode);
  final challenges = _Challenges();
  final desk = _Desk();
  final pass = _Pass();
}

_Session _createSession() {
  account.addListener(() {
    if (_session.owner != account.id) _session = _Session(account.id);
  });
  return _Session(account.id);
}

_Session _session = _createSession();
void clearWorkspace(String? owner) {
  if (_session.owner == owner) _session = _Session(owner);
}

String _date(DateTime d) =>
    '${d.day.toString().padLeft(2, "0")}/${d.month.toString().padLeft(2, "0")}/${d.year}';
String _format(num n) {
  final fixed = n.toStringAsFixed(5);
  // Au-delà de 10^21, l’exposant ne doit pas perdre ses zéros.
  final text =
      fixed.contains('e') ? fixed : fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  return text == '-0' ? '0' : text.replaceAll('.', ',');
}

double? _number(String input) {
  final n = readNumber(input)?.toDouble() ??
      double.tryParse(input.trim().replaceAll(',', '.'));
  return n != null && n.isFinite ? n : null;
}

class _Panel extends State<_Workspace> {
  late final s = widget.session ?? _session;
  bool get connected => widget.documents != null;
  List<_Doc>? get library => widget.documents ?? _books;
  List<String> get subjects => connected
      ? {for (final doc in widget.documents!) doc['subject'] as String}.toList()
      : _subjects;
  void practice(_Doc document) {
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => Practice(
            rows: [document],
            kind: 'Exercices',
            subject: document['subject'])));
  }

  int get id => widget.id;
  int get group => (id - 51) ~/ 10;
  Color get accent => _colors[group];
  final editors = <String, TextEditingController>{};
  Timer? timer;
  String notice = '';
  void update() {
    if (mounted) setState(() {});
  }

  void go(int n) => widget.go(n);
  void report(String text) {
    notice = text;
    update();
  }

  String getValue(String k, [String initial = '']) => s.values[k] ?? initial;
  bool flag(String k, [bool initial = false]) => s.flags[k] ?? initial;
  void put(String k, String v) {
    s.values[k] = v;
    if (editors.containsKey(k)) editors[k]!.text = v;
    update();
  }

  @override
  void initState() {
    super.initState();
    if (!connected && (group == 0 || id == 90 || id == 61)) this.initSearch();
    if (group == 1 || (id >= 71 && id <= 74)) this.initExam();
    if (id == 88) this.restoreDesk();
    if (!offline && group == 4 && id != 100) this.restorePass();
  }

  @override
  void dispose() {
    timer?.cancel();
    for (final controller in editors.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Duration motion(int ms) => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : Duration(milliseconds: ms);
  Widget text(String value) =>
      Text(value, style: const TextStyle(fontSize: 16, height: 1.45));
  Widget title(String value) => Text(value,
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700));
  Widget row(List<Widget> children) => Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children);
  Widget card(List<Widget> items) => Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: accent.withAlpha(45))),
      child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final w in items) ...[
              if (w != items.first) const SizedBox(height: 12),
              w
            ]
          ])));
  Widget big(String value) => Text(value,
      style: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w800,
          color: Theme.of(context).colorScheme.primary));
  Widget button(String label, VoidCallback? action, {bool primary = false}) {
    const size = Size(48, 48);
    if (primary)
      return FilledButton(
          onPressed: action,
          style: FilledButton.styleFrom(
              backgroundColor: accent, minimumSize: size),
          child: Text(label, textAlign: TextAlign.center));
    return OutlinedButton(
        onPressed: action,
        style: OutlinedButton.styleFrom(minimumSize: size),
        child: Text(label, textAlign: TextAlign.center));
  }

  Widget link(int n, [String? label]) =>
      button(label ?? heading(n), () => go(n));
  Widget input(String key, String label,
      {int lines = 1,
      String initial = '',
      bool live = false,
      ValueChanged<String>? onChange,
      String? hint}) {
    final c = editors.putIfAbsent(
        key, () => TextEditingController(text: getValue(key, initial)));
    return TextField(
        key: ValueKey(key),
        controller: c,
        minLines: lines,
        maxLines: lines + 2,
        decoration: InputDecoration(
            border: const OutlineInputBorder(),
            labelText: label,
            floatingLabelBehavior: FloatingLabelBehavior.always,
            hintText: hint),
        onChanged: (v) {
          s.values[key] = v;
          onChange?.call(v);
          if (live) update();
        });
  }

  Widget choices(String key, List<String> values,
          {ValueChanged<String>? onChange}) =>
      row([
        for (final v in values)
          ChoiceChip(
              label: Text(v),
              selected: getValue(key, values.first) == v,
              onSelected: (_) {
                s.values[key] = v;
                onChange?.call(v);
                update();
              })
      ]);
  Widget toggle(String key, String label, {bool initial = false}) =>
      CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: flag(key, initial),
          title: Text(label),
          onChanged: (v) {
            s.flags[key] = v ?? false;
            update();
          });
  Widget progress(num value) => TweenAnimationBuilder<double>(
      duration: motion(400),
      tween: Tween(begin: 0.0, end: value.clamp(0, 1).toDouble()),
      builder: (_, v, child) => LinearProgressIndicator(
          value: v,
          minHeight: 9,
          borderRadius: BorderRadius.circular(8),
          color: accent));
  Future<void> copy(String value) async {
    try {
      await Clipboard.setData(ClipboardData(text: value));
      report('Copié dans le presse-papiers.');
    } catch (_) {
      report('Copie indisponible. Sélectionne le texte manuellement.');
    }
  }

  String heading(int index) => offline && index >= 71 && index <= 74
      ? const [
          'Mes records',
          'Mes disciplines',
          'Mes activités',
          'Mes parcours'
        ][index - 71]
      : offline && helpLabels.containsKey(index)
          ? helpLabels[index]!
          : offline && index == 57
              ? 'Question écrite'
              : offline && index == 70
                  ? 'Note de relecture'
                  : connected
                      ? switch (index) {
                          51 => 'Recherche dans mes cours',
                          54 => 'Photo d’un énoncé',
                          55 => 'Relire ma transcription',
                          56 => 'Analyse de texte',
                          58 => 'Archives du guide',
                          59 => 'Passages cités',
                          60 => 'Préférences du guide',
                          63 => 'Inscription personnelle',
                          70 => 'Signaler une question',
                          _ => _titles[index - 51]
                        }
                      : _titles[index - 51];

  @override
  Widget build(BuildContext context) {
    // A page below a pushed route may have stale answers when the learner returns.
    if (connected && ModalRoute.isCurrentOf(context) == true) {
      for (final entry in editors.entries) {
        final saved = s.values[entry.key] ?? '';
        if (entry.value.text != saved) entry.value.text = saved;
      }
    }
    final content = switch (group) {
      0 => this.tutorPages(),
      1 => this.examPages(),
      2 => this.challengePages(),
      3 => this.workshopPages(),
      4 when offline => this.localHelp(),
      4 when id == 100 => <Widget>[_SupportPanel(panel: this)],
      _ => this.passPages(),
    };
    return Scaffold(
      appBar: AppBar(
          leading: IconButton(
              onPressed: () => go(0),
              icon: const Icon(Icons.grid_view_rounded),
              tooltip: connected ? 'Accueil' : 'Index'),
          title: Text(offline && group == 4
              ? 'Accès et aide'
              : connected && group == 0
                  ? 'Guide de cours'
                  : _groups[group]),
          actions: [
            IconButton(
                tooltip: 'Rechercher',
                icon: const Icon(Icons.search),
                onPressed: () => go(90)),
          ]),
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: ListView(
                      key: PageStorageKey('tools-$id'),
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
                      children: [
                        Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                                gradient: LinearGradient(colors: [
                                  Color.lerp(accent, ink, .50)!,
                                  accent
                                ]),
                                borderRadius: BorderRadius.circular(22)),
                            child: DefaultTextStyle.merge(
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    height: 1.35),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(children: [
                                        Icon(
                                            id == 100
                                                ? Icons.support_agent
                                                : _icons[group],
                                            color: Colors.white),
                                        const SizedBox(width: 8),
                                        Expanded(
                                            child: Text(
                                                'E${id.toString().padLeft(3, "0")}   /   MISSION'))
                                      ]),
                                      const SizedBox(height: 12),
                                      Text(heading(id),
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 26)),
                                      const SizedBox(height: 8),
                                      Text(offline && group == 4
                                          ? 'Édition hors ligne · aucun achat ni envoi'
                                          : offline && id == 57
                                              ? 'Saisis ta question pour retrouver les passages de tes cours.'
                                              : id == 100
                                                  ? "Écris à l’assistance et retrouve ici les réponses de l’équipe."
                                                  : id == 57
                                                      ? 'Dictée facultative dans le navigateur • vérifie le texte avant de le transmettre au guide.'
                                                      : connected && group == 1
                                                          ? 'Entraînement privé · copie en mémoire pendant cette session · heure d’Abidjan'
                                                          : _messages[group]),
                                    ]))),
                        if (notice.isNotEmpty)
                          Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Semantics(
                                  liveRegion: true,
                                  child: Reveal(
                                      key: ValueKey(notice),
                                      child: card([text(notice)])))),
                        for (final w in content)
                          Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: w),
                        const SizedBox(height: 20),
                        ExpansionTile(
                            key: PageStorageKey('explore-$id'),
                            title: Text(offline && group == 4
                                ? 'Autres ressources hors ligne'
                                : offline && group == 0
                                    ? 'Autres outils du guide'
                                    : 'Explorer · ${_groups[group]}'),
                            children: [
                              for (int n = 51 + group * 10;
                                  n <= 60 + group * 10;
                                  n++)
                                if (n != id)
                                  ListTile(
                                      title: Text(heading(n)),
                                      trailing: const Icon(Icons.chevron_right),
                                      onTap: () => go(n)),
                            ]),
                      ])))),
    );
  }
}
