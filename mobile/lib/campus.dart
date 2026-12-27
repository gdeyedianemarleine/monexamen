import 'bank_sync.dart' show bankRevision;
import 'bank.dart' show BankPage;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'account.dart';
import 'answers.dart' show stripAccents;
import 'api_config.dart';
import 'books_data.dart';
import 'books_model.dart' show Book;
import 'library.dart';
import 'offline_catalog.dart';
import 'tools.dart' show courseWorkspace;
import 'learning_live_media_local.dart' show OfflineAnimations;
import 'campus_feed.dart';
import 'workshops.dart';
import 'community_live.dart';
import 'design.dart';
import 'games.dart' show GamesHub;
import 'directory.dart' show liveRoute, screenFor, Laboratory;
import 'lab3d.dart';
import 'book_exam_engine.dart' show scoreLabel;
import 'main.dart' show Lesson, decodeLibrary, remembersLessons;
import 'practice.dart';
import 'study.dart';
import 'welcome.dart' show StudyChoice, onboardingTour, returnToEntry;
import 'campus_index.dart';
import 'learning_live.dart';
import 'activities_live.dart';
import 'operations_live.dart';

part 'campus_explore.dart';

typedef _Row = Map<String, dynamic>;
const _kinds = ['Cours', 'Exercices', 'Devoirs', 'Interrogations', 'Jeux'];
const _icons = [
  Icons.menu_book_rounded,
  Icons.edit_note_rounded,
  Icons.assignment_outlined,
  Icons.timer_outlined,
  Icons.sports_esports_outlined
];

bool connectedRoute(int id) =>
    id >= 1 &&
    id <= 150 &&
    (offline ||
        const {1, 2, 11, 89, 90}.contains(id) ||
        liveRoute(id) ||
        learningRoutes.contains(id) ||
        activityRoutes.contains(id) ||
        operationsRoutes.contains(id));

class Campus extends StatefulWidget {
  const Campus({super.key});
  @override
  State<Campus> createState() => _CampusState();
}

class _CampusState extends State<Campus> {
  final owner = account.id;
  SharedPreferences? store;
  List<_Row> rows = [];
  bool loading = true, failed = false, premiumUnavailable = false;
  int tab = 0;
  int refreshId = 0;

  /// L’onglet Explorer montre les livres, ou la liste complète des leçons.
  bool library = true;
  String kind = 'Cours', subject = '';
  String get savedKey => '${offline ? endpoint : owner}/campus/favorites';
  String get recentKey => '${offline ? endpoint : owner}/campus/history';
  List<String> saved = [], recent = [];
  bool get current =>
      mounted && (offline || owner != null && account.id == owner);
  @override
  void initState() {
    super.initState();
    if (offline) bankRevision.addListener(_sync);
    load();
  }

  void _sync() {
    if (mounted) load();
  }

  @override
  void dispose() {
    bankRevision.removeListener(_sync);
    super.dispose();
  }

  Future<void> load() async {
    final id = ++refreshId;
    setState(() {
      loading = rows.isEmpty;
      failed = false;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!current) return;
      store = prefs;
      saved = prefs.getStringList(savedKey) ?? [];
      recent = prefs.getStringList(recentKey) ?? [];
      if (offline) {
        final documents = await offlineRows();
        if (!current || refreshId != id) return;
        setState(() {
          rows = documents;
          loading = false;
        });
        return;
      }
      final uri = Uri.parse(endpoint);
      final res = await http.get(uri).timeout(const Duration(seconds: 20));
      if (!current || refreshId != id) return;
      if (res.statusCode != 200) throw const FormatException();
      final documents = decodeLibrary(utf8.decode(res.bodyBytes)).toList();
      bool unavailable = false;
      try {
        final extra = await account.premium();
        if (extra.statusCode == 200) {
          documents.addAll(decodeLibrary(utf8.decode(extra.bodyBytes))
              .map((row) => {...row, 'reserved': true}));
        } else if (extra.statusCode != 403) {
          unavailable = true;
        }
      } catch (_) {
        unavailable = true;
      }
      if (!current || refreshId != id) return;
      setState(() {
        rows = documents;
        premiumUnavailable = unavailable;
        loading = false;
      });
    } catch (_) {
      if (current && refreshId == id)
        setState(() {
          loading = false;
          failed = true;
          rows = [];
        });
    }
  }

  void push(Widget page, {String? name}) {
    if (!current) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => page, settings: RouteSettings(name: name)));
  }

  void go(int id) {
    if (!current) return;
    if (id == 26) {
      push(
          Workshops(
              onLesson: lesson,
              onRefresh: offline ? load : null,
              courses: offline ? null : rows),
          name: '/26');
      return;
    }
    if (id == 153) {
      push(CampusIndex(go));
      return;
    }
    if (offline && id >= 1 && id <= 150 && !const {7, 8, 11, 12}.contains(id)) {
      final page = switch (id) {
        24 => const OfflineAnimations(),
        >= 51 && <= 90 => courseWorkspace(id, go, [
            for (final row in rows)
              if (inClass(row, study.exam, study.series)) row['content'] as _Row
          ]),
        _ => screenFor(id, go),
      };
      push(page, name: '/$id');
      return;
    }
    if (id == 1) {
      switchPage(0);
      load();
      return;
    }
    if (id == 2) {
      push(onboardingTour());
      return;
    }
    if (id >= 3 && id <= 6) {
      returnToEntry(context, id);
      return;
    }
    if (operationsRoutes.contains(id)) {
      push(OperationsLive(id), name: '/$id');
      return;
    }
    if (learningRoutes.contains(id) || activityRoutes.contains(id)) {
      final filtered =
          rows.where((r) => inClass(r, study.exam, study.series)).toList();
      push(
          learningRoutes.contains(id)
              ? liveLearning(id, go, filtered)
              : liveActivity(id, go, filtered),
          name: '/$id');
      return;
    }
    if ([0, 11].contains(id)) {
      switchPage(0);
      return;
    }
    if ([7, 8].contains(id)) {
      changeTrack();
      return;
    }
    if (id == 12) {
      switchPage(2);
      return;
    }
    if (id == 151 || id == 90) {
      browse('Cours');
      return;
    }

    if (id == 152) {
      push(const Laboratory());
      return;
    }
    if (id == 89) {
      push(screenFor(id, go));
      return;
    }
    if (!liveRoute(id)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Cette activité est indisponible dans la version connectée.')));
      return;
    }
    push(screenFor(id, go), name: '/$id');
  }

  void changeTrack() {
    push(StudyChoice(onDone: () {
      if (!current) return;
      switchPage(0);
    }));
  }

  void switchPage(int index) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() {
      tab = index;
      if (index == 1) {
        library = true;
        subject = '';
        kind = 'Cours';
      }
      saved = store?.getStringList(savedKey) ?? [];
      recent = store?.getStringList(recentKey) ?? [];
    });
  }

  void browse(String mode, [String filter = '']) {
    switchPage(1);
    setState(() {
      library = false;
      subject = filter;
      kind = mode;
    });
  }

  LibraryScope scopeOf(List<_Row> filtered, [List<Book> books = const []]) =>
      LibraryScope(
          books: books,
          exam: study.exam,
          series: study.series,
          rows: filtered,
          onLesson: lesson,
          onSubject: (s) => browse('Cours', s),
          onOpen: open,
          onChange: changeTrack);

  /// Le livre de la matière s’il existe, sinon ses leçons.
  Future<void> openSubject(List<_Row> filtered, String name) async {
    try {
      final scope = scopeOf(filtered, await loadLibrary(study.exam));
      if (!current) return;
      if (scope.bookOf(name) case final book?) {
        push(BookPage(scope, book));
        return;
      }
    } catch (_) {/* Les leçons restent ouvertes sans les livres. */}
    if (current) browse('Cours', name);
  }

  void open(String action) {
    if (_kinds.contains(action)) {
      browse(action);
      return;
    }
    switch (action) {
      case 'Recherche':
      case 'Bibliothèque':
        switchPage(1);
        break;
      case 'Labo':
        push(const Lab3D());
        break;
      case 'Banque pédagogique':
        push(const BankPage());
        break;
      case 'Ateliers':
        go(26);
        break;
      case 'Annales':
        go(41);
        break;
      case 'Agenda':
        go(15);
        break;
      case 'Profil':
        switchPage(2);
        break;
      case 'Progression':
        push(_Scores(go: go));
        break;
      case 'Outils':
        push(_Toolkit(go: go, open: open));
        break;
    }
  }

  Future<void> favorite(_Row row) async {
    final key = row['id'].toString();
    final next = [...saved];
    if (!next.remove(key)) next.insert(0, key);
    final ok = await store!.setStringList(savedKey, next);
    if (current && ok) setState(() => saved = next);
  }

  Future<void> lesson(_Row row) async {
    if (!inClass(row, study.exam, study.series)) return;
    if (!current || store == null) return;
    final key = row['id'].toString();
    setState(() =>
        recent = [key, ...recent.where((s) => s != key)].take(60).toList());
    store!.setStringList(recentKey, recent);
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => Lesson(row: row, store: store!)));
    if (current) setState(() {});
  }

  String? resumeLesson(List<_Row> eligible) {
    if (!offline || store == null || !remembersLessons(store!)) return null;
    for (final id in recent) {
      for (final row in eligible) {
        if (row['id'] != id) continue;
        final key = '$endpoint/$id/${row['version']}';
        if (store!.containsKey(key)) return id;
      }
    }
    return null;
  }

  void start(List<_Row> items, String name) {
    push(kind == 'Jeux'
        ? GamesHub(rows: items, subject: name)
        : Practice(rows: items, kind: kind, subject: name));
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 920;
    final matching = rows.where((r) => inClass(r, study.exam, study.series));
    final filtered = [
      ...matching.where((r) => r['series'] is List && r['order'] != null),
      ...matching.where((r) => r['series'] is! List),
      ...matching.where((r) => r['series'] is List && r['order'] == null),
    ];
    final body = tab == 2
        ? _Profile(open: open, go: go, change: changeTrack)
        : tab == 1 && library
            ? LibraryPage(scopeOf(filtered),
                key: ValueKey('bibliotheque-${study.label}'))
            : loading
                ? const Center(child: CircularProgressIndicator())
                : failed
                    ? Center(
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.cloud_off_outlined, size: 48),
                        const Text(offline
                            ? 'Lecture du catalogue local impossible.'
                            : 'Le catalogue ne répond pas.'),
                        TextButton(
                            onPressed: () => go(20),
                            child: const Text('Mes cours téléchargés')),
                        FilledButton(
                            onPressed: load, child: const Text('Réessayer'))
                      ]))
                    : tab == 0
                        ? CampusFeed(
                            rows: filtered,
                            resumeId: resumeLesson(filtered),
                            onOpen: open,
                            onLesson: lesson,
                            onSubject: (s) => openSubject(filtered, s),
                            library: LibraryStrip(scopeOf(filtered),
                                key: ValueKey('presentoir-${study.label}')),
                            exam: study.exam,
                            series: study.series)
                        : _Explore(
                            key: ValueKey((study.label, subject, kind)),
                            rows: filtered,
                            initialSubject: subject,
                            kind: kind,
                            saved: saved,
                            recent: recent,
                            onKind: (k, s) => setState(() {
                                  kind = k;
                                  subject = s;
                                }),
                            onStart: start,
                            onLesson: lesson,
                            onFavorite: favorite,
                            reload: load,
                            change: changeTrack,
                            open: open);
    final destinations = [
      ('Accueil', Icons.home_outlined, Icons.home_rounded),
      ('Explorer', Icons.search, Icons.manage_search_rounded),
      ('Labo 3D', Icons.view_in_ar_outlined, Icons.view_in_ar),
      ('Jeux', Icons.sports_esports_outlined, Icons.sports_esports),
      ('Profil', Icons.person_outline_rounded, Icons.person_rounded),
    ];
    final selected = tab == 2
        ? 4
        : tab == 1 && kind == 'Jeux'
            ? 3
            : tab;
    void navigate(int i) {
      if (i == 2) {
        open('Labo');
        return;
      }
      if (i == 3) {
        open('Jeux');
        return;
      }
      switchPage(i == 4 ? 2 : i);
    }

    return PopScope(
        canPop: tab == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && tab != 0) switchPage(0);
        },
        child: Scaffold(
            backgroundColor: Colors.white,
            body: SafeArea(
                child: Row(children: [
              if (wide)
                NavigationRail(
                    selectedIndex: selected,
                    onDestinationSelected: navigate,
                    extended: MediaQuery.sizeOf(context).width > 1180,
                    groupAlignment: -.6,
                    backgroundColor: Colors.white,
                    destinations: [
                      for (final e in destinations)
                        NavigationRailDestination(
                            icon: Icon(e.$2),
                            selectedIcon: Icon(e.$3),
                            label: Text(e.$1))
                    ]),
              if (wide) const VerticalDivider(width: 1),
              Expanded(
                  child: Center(
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 920),
                          child: Column(children: [
                            if (offline && tab == 0)
                              Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14),
                                  child: Row(children: [
                                    IconButton(
                                        tooltip: 'Banque pédagogique',
                                        icon: const Icon(
                                            Icons.local_library_outlined,
                                            color: iris),
                                        onPressed: () =>
                                            push(const BankPage())),
                                    const SizedBox(width: 6),
                                    Expanded(
                                        child: Text(
                                            loading
                                                ? 'Hors ligne'
                                                : '${filtered.length} cours · ${study.label}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelMedium)),
                                    Flexible(
                                        flex: 2,
                                        child: TextButton.icon(
                                            onPressed:
                                                loading ? null : () => go(26),
                                            icon:
                                                const Icon(Icons.bolt_rounded),
                                            label: const Text('Ateliers',
                                                textAlign: TextAlign.center)))
                                  ])),
                            if (premiumUnavailable && !loading && !failed)
                              ListTile(
                                  title: const Text('Pass non vérifié'),
                                  trailing: TextButton(
                                      onPressed: load,
                                      child: const Text('Actualiser'))),
                            Expanded(
                                child: AnimatedSwitcher(
                                    duration: Duration(
                                        milliseconds:
                                            MediaQuery.disableAnimationsOf(
                                                    context)
                                                ? 0
                                                : 240),
                                    child: body))
                          ]))))
            ])),
            bottomNavigationBar: wide
                ? null
                : DecoratedBox(
                    decoration: const BoxDecoration(
                        border: Border(top: BorderSide(color: edge))),
                    child: NavigationBar(
                        backgroundColor: Colors.white,
                        surfaceTintColor: Colors.transparent,
                        indicatorColor: const Color(0xffede7ff),
                        height: 68,
                        selectedIndex: selected,
                        onDestinationSelected: navigate,
                        destinations: [
                          for (final e in destinations)
                            NavigationDestination(
                                icon: Icon(e.$2),
                                selectedIcon: Icon(e.$3, color: iris),
                                label: e.$1)
                        ]))));
  }
}

class _Profile extends StatelessWidget {
  const _Profile({required this.open, required this.go, required this.change});
  final ValueChanged<String> open;
  final ValueChanged<int> go;
  final VoidCallback change;
  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(20), children: [
        Row(children: [
          const CircleAvatar(
              radius: 30,
              backgroundColor: iris,
              child: Icon(Icons.person_rounded, color: Colors.white, size: 36)),
          const SizedBox(width: 16),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(account.alias ?? 'Mon profil',
                    style: Theme.of(context).textTheme.headlineSmall),
                Text(study.label)
              ])),
          IconButton(
              tooltip: 'Paramètres',
              onPressed: () => go(13),
              icon: const Icon(Icons.settings_outlined))
        ]),
        const SizedBox(height: 18),
        OutlinedButton.icon(
            onPressed: change,
            icon: const Icon(Icons.tune),
            label: const Text('Modifier mon examen ou ma série')),
        for (final item in [
          ('Progression', Icons.insights),
          ('Agenda', Icons.event_outlined),
          ('Outils', Icons.grid_view_rounded),
          ('Annales', Icons.inventory_2_outlined),
          ('Banque pédagogique', Icons.local_library_outlined),
          ('Ateliers', Icons.bolt_rounded)
        ])
          ListTile(
              minTileHeight: 48,
              leading: Icon(item.$2),
              title: Text(item.$1),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => open(item.$1)),
        ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: const Text('Notifications'),
            onTap: () => go(14)),
        ListTile(
            leading: const Icon(Icons.download_outlined),
            title: const Text(
                offline ? 'Ressources locales' : 'Cours téléchargés'),
            onTap: () => go(20)),
        FilledButton.icon(
            onPressed: () => go(153),
            icon: const Icon(Icons.apps_rounded),
            label: const Text('Tous les espaces')),
        if (offline)
          ListTile(
              leading: const Icon(Icons.movie_outlined),
              title: const Text('Animations scientifiques'),
              onTap: () => go(24))
        else
          CommunityShortcuts(go: go),
        for (final item in [
          ('Mes objectifs', 17, Icons.flag_outlined),
          if (!offline)
            ('Pass et abonnements', 91, Icons.local_activity_outlined),
          (
            offline ? 'Aide hors ligne' : 'Assistance',
            100,
            Icons.forum_outlined
          ),
          (
            offline ? 'Données sur cet appareil' : 'Préférences et sauvegarde',
            13,
            Icons.shield_outlined
          )
        ])
          ListTile(
              leading: Icon(item.$3),
              title: Text(item.$1),
              onTap: () => go(item.$2)),
        if (!offline)
          TextButton.icon(
              icon: const Icon(Icons.logout),
              label: const Text('Se déconnecter'),
              onPressed: () async {
                try {
                  await account.logout();
                } catch (_) {/* La session locale est déjà fermée. */}
              }),
      ]);
}

class _Scores extends StatelessWidget {
  const _Scores({required this.go});
  final ValueChanged<int> go;
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Ma progression')),
      body: ListenableBuilder(
          listenable: study,
          builder: (context, _) {
            final scores = study.results
                .where((r) =>
                    r['exam'] == study.exam && r['series'] == study.series)
                .toList();
            return ListView(padding: const EdgeInsets.all(18), children: [
              Text(study.label,
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                  onPressed: () => go(16),
                  icon: const Icon(Icons.menu_book),
                  label: const Text('Résultats des leçons')),
              const SizedBox(height: 16),
              Text('Évaluations et jeux • ' + scores.length.toString(),
                  style: Theme.of(context).textTheme.titleMedium),
              if (scores.isEmpty)
                const Text('Termine une activité pour voir ton score ici.'),
              for (final s in scores)
                Card(
                    child: ListTile(
                        title: Text(s['subject']),
                        subtitle: Text([
                          s['kind'],
                          (s['date'] ?? '').toString().split('T').first
                        ].join(' · ')),
                        trailing: Text(scoreLabel(s),
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, color: iris)))),
            ]);
          }));
}

class _Toolkit extends StatelessWidget {
  const _Toolkit({required this.go, required this.open});
  final ValueChanged<int> go;
  final ValueChanged<String> open;
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Mes outils')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Card(
            color: ink,
            child: ListTile(
                contentPadding: const EdgeInsets.all(18),
                textColor: Colors.white,
                iconColor: Colors.white,
                leading: const Icon(Icons.view_in_ar_rounded),
                title: const Text('Laboratoire 3D'),
                subtitle: const Text(offline
                    ? 'Explore les expériences interactives'
                    : 'Décris ton expérience à l’assistant'),
                onTap: () => open('Labo'))),
        for (final item in [
          ('Tous les espaces', 153, Icons.apps_rounded),
          if (offline) ('Animations scientifiques', 24, Icons.movie_outlined),
          ('Guide de révision', 51, Icons.chat_bubble_outline),
          ('Examens blancs', 61, Icons.timer_outlined),
          ('Mes défis', 75, Icons.emoji_events_outlined),
          ('Diagnostic', 10, Icons.fact_check_outlined),
          ('Simulations guidées', 152, Icons.science_outlined),
          ('Cartes mémoire', 81, Icons.style_outlined),
          ('Carte mentale', 82, Icons.hub_outlined),
          ('Formulaire', 83, Icons.functions),
          ('Calculatrice', 84, Icons.calculate_outlined),
          ('Courbes', 85, Icons.show_chart),
          ('Cahier', 88, Icons.edit_note),
          ('Orientation', 89, Icons.explore_outlined),
          ('Annales', 41, Icons.inventory_2_outlined),
          ('Agenda', 15, Icons.event_outlined)
        ])
          ListTile(
              leading: Icon(item.$3, color: iris),
              title: Text(item.$1),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => go(item.$2))
      ]));
}
