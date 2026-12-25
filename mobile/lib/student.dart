import 'bank.dart' show BankEntryButton;
import 'study.dart';
import 'series.dart' show bacSeries;
import 'api_config.dart' show live, endpoint, offline;
import 'offline_catalog.dart';
import 'tools.dart' show clearWorkspace;
import 'design.dart';
import 'dart:async';
import 'dart:convert';
import 'account.dart' show account;
import 'paper_feed.dart';
import 'workshops.dart' show Workshops;
import 'answers.dart';
import 'lesson_view.dart';
import 'package:http/http.dart' show ClientException;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'student_store.dart';
part 'student_sync.dart';
part 'student_access.dart';
part 'student_dashboard.dart';
part 'student_course.dart';
part 'student_exercises.dart';
part 'student_archive.dart';
part 'student_papers.dart';

/// Routes élève. Les apprentissages sont stockés sur cet appareil.
Widget studentScreen(int id, void Function(int) go,
        {Future<List<dynamic>> Function() paperFeed = loadPaperFeed}) =>
    _Student(
        key: ValueKey((id, study.label)), id: id, go: go, paperFeed: paperFeed);

const _titles = [
  '',
  'Démarrage',
  'Découverte',
  offline ? 'Profil local' : 'Connexion',
  offline ? 'Configurer mes révisions' : 'Inscription',
  offline ? 'Confidentialité locale' : 'Code de récupération',
  offline ? 'Retrouver mes activités' : 'Récupération',
  'Choix de l’examen',
  'Série',
  'Objectif initial',
  'Diagnostic',
  'Accueil élève',
  'Profil',
  'Préférences',
  'Notifications',
  'Agenda',
  'Progression',
  'Objectifs',
  'Favoris',
  'Historique',
  'Téléchargements',
  'Matières',
  'Chapitres',
  'Leçon',
  offline ? 'Animations scientifiques' : 'Vidéo',
  'Audio',
  'Ateliers interactifs',
  'Synthèse',
  'Annotations',
  'Quiz de leçon',
  'Bilan du quiz',
  'Banque d’exercices',
  'Filtres avancés',
  'Difficulté',
  'Questions à choix',
  'Réponse rédigée',
  'Indices',
  'Solution pas à pas',
  'Carnet d’erreurs',
  'Exercices enregistrés',
  'Historique des essais',
  'Annales',
  'Sessions passées',
  'Séries des annales',
  'Disciplines des annales',
  'Sujet',
  'Corrigé d’annale',
  'Barème détaillé',
  'Paquet hors ligne',
  'Composition libre',
  'Bilan d’annale'
];

const _groups = [
  'Premiers pas',
  'Mon espace',
  'Apprendre',
  'S’exercer',
  'Annales'
];
const _icons = [
  Icons.flag_outlined,
  Icons.space_dashboard_outlined,
  Icons.menu_book_outlined,
  Icons.edit_outlined,
  Icons.history_edu_outlined
];
const _series = [
  'A1',
  'A2',
  'C',
  'D',
  'A',
  'B',
  'E',
  'F',
  'F1',
  'F2',
  'F3',
  'F4',
  'G1',
  'G2',
  'GC2'
];
const _days = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
String _date(DateTime value) => '${value.day}/${value.month}/${value.year}';

class _Student extends StatefulWidget {
  final int id;
  final void Function(int) go;
  final Future<List<dynamic>> Function() paperFeed;
  const _Student(
      {required super.key,
      required this.id,
      required this.go,
      required this.paperFeed});
  @override
  State<_Student> createState() => _StudentState();
}

class _StudentState extends State<_Student> with WidgetsBindingObserver {
  final s = _sessionForUser();
  final track = study.label;
  bool get scoped => study.exam.isNotEmpty;
  bool inTrack(_Visit visit) {
    if (!scoped) return true;
    if (visit.state['exam'] != null && visit.state['exam'] != study.exam)
      return false;
    if (visit.state['series'] != null && visit.state['series'] != study.series)
      return false;
    if (visit.id == 34)
      return _findExercise(visit.state['exercise'] ?? '') != null;
    if (visit.id >= 23 && visit.id <= 29) {
      return _courses.any((d) =>
          d['subject'] == visit.state['subject'] &&
          d['level'] == study.exam &&
          d['title'] == visit.state['lesson']);
    }
    if (visit.id >= 45)
      return study.exam == 'BEPC' ||
          visit.state['archiveSeries'] == study.series;
    return visit.state['exam'] == study.exam;
  }

  bool busy = false;
  bool localPapers = false;
  late final _PaperFilters examsView =
      _paperFilters[s] ??= _PaperFilters(s.exam);
  String syncStatus = '';
  String? recoveryCode;
  bool initialized = false;
  final draft = <String, String>{};
  final secret = TextEditingController();
  final pages = PageController();
  final scroll = ScrollController();
  Timer? clock;
  int step = 0;
  int? selected;
  bool revealed = false;
  bool playing = false;
  double position = 0;
  int get id => widget.id;
  int get group => (id - 1) ~/ 10;
  Color get accent => Theme.of(context).colorScheme.primary;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    account.addListener(_accountChanged);
    study.addListener(_accountChanged);
    _open();
  }

  Future<void> _open() async {
    if (id == 5 && _issued?.owner == account.id) {
      recoveryCode = _issued?.code;
      _issued = null;
    }
    if (!s.ready) await s.loading;
    if (!mounted || track != study.label || !s.current) return;
    if (scoped) {
      if (s.profile != study.label) {
        for (final key in [
          'lesson',
          'query',
          'skill',
          'level',
          'offset',
          'searchEx',
          'archives',
          'archiveSubject',
          'favSearch'
        ]) {
          s.values.remove(key);
        }
      }
      s.values['exam'] = study.exam;
      s.values['series'] = study.series;
      s.values['archiveSeries'] = study.series;
      final series = study.series.isEmpty ? null : study.series;
      if (id >= 41 &&
          id <= 46 &&
          (examsView.exam != study.exam || examsView.series != series)) {
        examsView.training = false;
        examsView.changeExam(study.exam);
        examsView.series = series;
      }
    }
    if (group == 2 ||
        group == 3 ||
        id == 18 ||
        id == 19 ||
        id == 11 ||
        (scoped && id == 16)) await loadCourses();
    if (id >= 41 && id <= 46) {
      localPapers = examsView.training;
      examsView.training = false;
      if (!localPapers && _papers == null) await preloadStudentPapers();
    }
    if (!mounted || !s.current || track != study.label) return;
    if (id == 5) s.flags.remove('savedCode');
    if (group == 2 && id != 21) {
      final lessons = _courses
          .where((d) => d['subject'] == s.subject && d['level'] == s.exam);
      if (lessons.isNotEmpty &&
          !lessons.any((d) => d['title'] == s.value('lesson'))) {
        s.values['lesson'] = lessons.first['title'];
      }
    }
    if (id == 24 || id == 25)
      position =
          (double.tryParse(s.value(mediaKey)) ?? 0).clamp(0, 60).toDouble();
    if (id == 49) {
      s.clocks.putIfAbsent(archiveLabel, DateTime.now);
      clock = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true)
          refresh(save: false);
      });
    }
    if (id == 34) {
      if (_findExercise(s.exercise) == null) {
        s.exercise = _bank.first.key;
        s.started = null;
      }
      if (s.started == null) {
        s.picks.clear();
        s.hints = 0;
        s.started = DateTime.now();
      }
    }
    if ([23, 24, 25, 26, 29, 34, 35, 49].contains(id) ||
        id == 45 && localPapers) s.record(id);
    initialized = true;
    refresh(save: false);
  }

  void _accountChanged() {
    if (mounted && !busy) {
      refresh(save: false);
    }
  }

  void resetRoutes(int target) {
    final navigate = widget.go;
    busy = false;
    Navigator.of(context).popUntil((route) => route.isFirst);
    if (target != 0) navigate(target);
  }

  Future<void> persist() async {
    await s.save();
    if (mounted && s.current && s.failed) refresh(save: false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) persist();
    if (state != AppLifecycleState.resumed && playing) {
      clock?.cancel();
      playing = false;
      refresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    account.removeListener(_accountChanged);
    study.removeListener(_accountChanged);
    clock?.cancel();
    secret.dispose();
    pages.dispose();
    scroll.dispose();
    super.dispose();
  }

  void refresh({bool save = true}) {
    if (save) persist();
    if (mounted) setState(() {});
  }

  void go(int target) {
    if (!s.current || busy) return;
    if (recoveryCode != null) {
      recoveryCode = null;
      resetRoutes(target);
      return;
    }
    if (target >= 41 && target <= 46)
      examsView.training = localPapers || id >= 47 || target == 45 && id < 41;
    persist();
    widget.go(target);
  }

  void notice(String message) {
    missionToast(context, message);
  }

  void toggle(String key) {
    if (!s.flags.add(key)) s.flags.remove(key);
    refresh();
  }

  Widget panel(String title, String text, {IconData? icon, Widget? child}) =>
      Card(
          margin: EdgeInsets.zero,
          child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (icon != null)
                      Align(
                          alignment: Alignment.centerLeft,
                          child: Icon(icon, color: accent, size: 32)),
                    if (icon != null) const SizedBox(height: 10),
                    Text(title,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    if (text.isNotEmpty)
                      Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child:
                              Text(text, style: const TextStyle(height: 1.45))),
                    if (child != null)
                      Padding(
                          padding: const EdgeInsets.only(top: 12), child: child)
                  ])));
  Widget action(String label, VoidCallback? fn, {bool secondary = false}) {
    final content = Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(label, textAlign: TextAlign.center));
    return secondary
        ? OutlinedButton(onPressed: fn, child: content)
        : FilledButton(onPressed: fn, child: content);
  }

  Widget link(int target, [String? label]) =>
      action(label ?? _titles[target], () => go(target), secondary: true);
  Widget field(String key, String label,
      {int lines = 1,
      bool local = false,
      bool live = false,
      String initial = '',
      bool number = false}) {
    final values = local ? draft : s.values;
    return TextFormField(
      key: ValueKey(key),
      initialValue: values[key] ?? initial,
      maxLines: lines,
      maxLength: lines > 1 ? 2000 : 100,
      keyboardType: number ? TextInputType.number : TextInputType.text,
      decoration: InputDecoration(labelText: label, counterText: ''),
      onChanged: (v) {
        values[key] = v;
        if (key == "searchEx") s.values.remove("offset");
        if (!local && !live) persist();
        if (live) refresh();
      },
    );
  }

  Widget choices(String key, List<String> values,
      {String? label, void Function(String)? choose}) {
    final selected = s.value(key, values.first);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (label != null)
        Text(label, style: Theme.of(context).textTheme.labelLarge),
      Wrap(spacing: 8, runSpacing: 3, children: [
        for (final v in values)
          ChoiceChip(
              label: Text(v),
              selected: selected == v,
              onSelected: (_) {
                s.values[key] = v;
                choose?.call(v);
                refresh();
              })
      ])
    ]);
  }

  Widget check(String key, String title, {VoidCallback? after}) =>
      CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: s.flags.contains(key),
          title: Text(title),
          onChanged: (_) {
            toggle(key);
            after?.call();
          });
  Widget favorite(int target) {
    final ref = s.location(target);
    return action(
        s.favorites.containsKey(ref.key)
            ? 'Retirer des favoris'
            : 'Ajouter aux favoris', () {
      if (s.favorites.remove(ref.key) == null) s.favorites[ref.key] = ref;
      refresh();
    }, secondary: true);
  }

  void resume(_Visit ref) {
    if (!inTrack(ref))
      return notice('Cette activité ne fait pas partie de ton parcours.');
    if (ref.id == 34) {
      final key = ref.state['exercise']!;
      if (_findExercise(key) == null)
        return notice('Cette question a été retirée.');
      if (key != s.exercise || s.started == null) return launch(key);
    } else if (ref.id >= 23 && ref.id <= 29) {
      if (!_courses.any((d) =>
          d['subject'] == ref.state['subject'] &&
          d['level'] == ref.state['exam'] &&
          d['title'] == ref.state['lesson']))
        return notice('Cette leçon n’est plus disponible.');
      s.values.addAll(ref.state);
    } else if (ref.id >= 45) {
      s.values.addAll(ref.state);
    }
    go(ref.id);
  }

  Widget tile(String title, String detail, VoidCallback? tap,
          {IconData icon = Icons.chevron_right}) =>
      Card(
          margin: EdgeInsets.zero,
          child: ListTile(
              title: Text(title),
              subtitle: detail.isEmpty ? null : Text(detail),
              trailing: Icon(icon),
              onTap: tap,
              enabled: tap != null));
  Widget fold(String title, String text, {Widget? child, bool open = false}) =>
      Card(
          margin: EdgeInsets.zero,
          child: ExpansionTile(
              initiallyExpanded: open,
              title: Text(title),
              expandedAlignment: Alignment.centerLeft,
              childrenPadding: const EdgeInsets.all(16),
              children: [Text(text), if (child != null) child]));
  bool matches(String key, String text) =>
      text.toLowerCase().contains(s.value(key).trim().toLowerCase());

  @override
  Widget build(BuildContext context) {
    if (track != study.label)
      return Scaffold(
          appBar: AppBar(),
          body: const Center(
              child: Text('Ton parcours a changé. Reviens à l’accueil.')));
    if (!s.current)
      return Scaffold(
          body: Center(
              child: action(
                  'Session fermée · Se reconnecter', () => resetRoutes(3))));
    if (!initialized)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final dark = s.flags.contains('dark');
    final theme =
        missionTheme(dark: dark, contrast: s.flags.contains('contrast'));
    return Theme(
        data: theme,
        child: PopScope(
            canPop: !busy,
            child: AbsorbPointer(
                absorbing: busy,
                child: Scaffold(
                  appBar: AppBar(
                      leading: IconButton(
                          tooltip: live ? 'Accueil' : 'Toutes les interfaces',
                          icon: const Icon(Icons.grid_view_rounded),
                          onPressed: () => go(0)),
                      title: Text(_titles[id],
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 18)),
                      actions: [
                        if (id != 12 && recoveryCode == null)
                          IconButton(
                              tooltip: 'Profil',
                              onPressed: () => go(12),
                              icon: const Icon(Icons.account_circle_outlined))
                      ]),
                  body: SafeArea(
                      child: Center(
                          child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 720),
                              child: ListView(
                                  controller: scroll,
                                  padding:
                                      const EdgeInsets.fromLTRB(18, 12, 18, 40),
                                  children: [
                                    if (!const {
                                      1,
                                      3,
                                      4,
                                      6,
                                      11,
                                      14,
                                      31,
                                      16,
                                      23,
                                      29,
                                      30,
                                      34,
                                      37
                                    }.contains(id))
                                      Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 18, vertical: 16),
                                          decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              gradient: const LinearGradient(
                                                  colors: [
                                                    Color(0xff322694),
                                                    Color(0xff5847d9)
                                                  ])),
                                          child: Row(children: [
                                            Icon(_icons[group],
                                                color: Colors.white, size: 32),
                                            const SizedBox(width: 14),
                                            Expanded(
                                                child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                  Text(_groups[group],
                                                      style: const TextStyle(
                                                          color: Colors.white,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          fontSize: 17)),
                                                  Text(
                                                      '${s.profile}  •  ${s.value('year', '2026–2027')}',
                                                      style: const TextStyle(
                                                          color: Color(
                                                              0xffeeeaff))),
                                                ])),
                                            Text(
                                                'E${id.toString().padLeft(3, '0')}',
                                                style: const TextStyle(
                                                    color: Colors.white)),
                                          ])),
                                    if (s.failed || s.unreadable)
                                      const Text(
                                          'Sauvegarde locale indisponible. Les nouveaux progrès peuvent être perdus.'),
                                    if (busy) const LinearProgressIndicator(),
                                    for (final w in switch (group) {
                                      0 => access(),
                                      1 => dashboard(),
                                      2 => course(),
                                      3 => exercises(),
                                      _ => archive(),
                                    })
                                      Padding(
                                          padding:
                                              const EdgeInsets.only(top: 14),
                                          child: w),
                                    const SizedBox(height: 24),
                                    Text(
                                        s.saveProgress
                                            ? 'Progrès locaux · Sauvegarde distante facultative dans Préférences'
                                            : 'Invité · Progrès temporaires · Réglages dans Préférences',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(fontSize: 12)),
                                  ])))),
                  bottomNavigationBar: live || recoveryCode != null
                      ? null
                      : NavigationBar(
                          selectedIndex: group,
                          height: 68,
                          labelBehavior: NavigationDestinationLabelBehavior
                              .onlyShowSelected,
                          onDestinationSelected: (i) => go(i * 10 + 1),
                          destinations: [
                              for (int i = 0; i < 5; i++)
                                NavigationDestination(
                                    icon: Icon(_icons[i]),
                                    label: [
                                      'Début',
                                      'Accueil',
                                      'Cours',
                                      'Exercices',
                                      'Annales'
                                    ][i])
                            ]),
                ))));
  }
}
