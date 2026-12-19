import 'api_config.dart' show live;
import 'account.dart' show account;
import 'design.dart';
import 'package:flutter/material.dart';
import 'catalog.dart';
import 'lab.dart';
import 'student.dart';
import 'tools.dart';
import 'community.dart';
import 'community_live.dart';

bool liveRoute(int id) =>
    liveCommunityRoutes.contains(id) ||
    const {
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      12,
      13,
      14,
      15,
      16,
      17,
      41,
      42,
      43,
      44,
      45,
      46,
      81,
      82,
      83,
      84,
      85,
      86,
      87,
      88,
      91,
      92,
      93,
      94,
      95,
      96,
      97,
      98,
      99,
      100,
      151,
      152
    }.contains(id);

Widget screenFor(int id, void Function(int) go) {
  RangeError.checkValueInInterval(id, 1, 150);
  if (id <= 50) return studentScreen(id, go);
  if (id <= 100) return toolsScreen(id, go);
  if (live && liveCommunityRoutes.contains(id)) return communityLive(id, go);
  return communityScreen(id, go);
}

class Directory extends StatefulWidget {
  final WidgetBuilder library;
  const Directory({super.key, required this.library});

  @override
  State<Directory> createState() => _DirectoryState();
}

class _DirectoryState extends State<Directory> {
  String search = '';
  int group = -1;
  final searchField = TextEditingController();

  @override
  void dispose() {
    searchField.dispose();
    super.dispose();
  }

  void go(int id) {
    if (!mounted) return;
    final nav = Navigator.of(context);
    if (live) {
      if (id == 21 || id == 31 || id == 90) id = 151;
      if (!liveRoute(id)) id = 0;
    }
    if (id == 0) {
      nav.popUntil((r) => r.isFirst);
      return;
    }
    nav.push(MaterialPageRoute<void>(
      settings: RouteSettings(name: '/$id'),
      builder: (context) {
        if (id == 151) return widget.library(context);
        if (id == 152) return const Laboratory();
        return screenFor(id, go);
      },
    ));
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    final filtered = [
      for (var i = 0; i < titles.length; i++)
        if ((group < 0 || i ~/ 10 == group) &&
            ('E${(i + 1).toString().padLeft(3, "0")} ${titles[i]} ${groups[i ~/ 10]}')
                .toLowerCase()
                .contains(search.trim().toLowerCase()))
          i
    ];
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        leading: Padding(
            padding: const EdgeInsets.only(left: 14, top: 13, bottom: 13),
            child: Container(
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: const LinearGradient(
                        colors: [iris, Color(0xff30218f)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight)),
                child: const Icon(Icons.auto_stories_rounded,
                    color: Colors.white, size: 24))),
        title: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('MISSION BEPC & BAC',
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -.6))),
        actions: [
          IconButton(
              tooltip: live ? 'Mon agenda' : 'Notifications',
              onPressed: () => go(live ? 15 : 14),
              icon: const Icon(live
                  ? Icons.event_outlined
                  : Icons.notifications_none_rounded)),
          Padding(
              padding: const EdgeInsets.only(right: 10),
              child: IconButton.filledTonal(
                  tooltip: 'Connexion',
                  onPressed: () => go(live && account.id != null ? 12 : 3),
                  icon: const Icon(Icons.person_outline_rounded)))
        ],
      ),
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 980),
                  child: ListView(
                      padding: const EdgeInsets.fromLTRB(17, 8, 17, 48),
                      children: [
                        Reveal(
                            child: Container(
                                clipBehavior: Clip.antiAlias,
                                decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(28),
                                    gradient: const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Color(0xff211e68),
                                          Color(0xff4938c3),
                                          Color(0xff7153da)
                                        ]),
                                    boxShadow: const [
                                      BoxShadow(
                                          color: Color(0x265143ca),
                                          offset: Offset(0, 9),
                                          blurRadius: 19)
                                    ]),
                                child: LayoutBuilder(builder: (context, box) {
                                  final wide = box.maxWidth > 610;
                                  final compact = box.maxWidth < 294 ||
                                      MediaQuery.textScalerOf(context)
                                              .scale(16) >
                                          21;
                                  return Stack(
                                      alignment: Alignment.centerRight,
                                      children: [
                                        if (!compact)
                                          Positioned(
                                              top: wide ? 1 : 8,
                                              right: wide ? 28 : -6,
                                              width: wide
                                                  ? 274
                                                  : box.maxWidth * .42,
                                              height: wide ? 226 : 151,
                                              child: const StudyArt()),
                                        Padding(
                                            padding:
                                                EdgeInsets.all(wide ? 32 : 20),
                                            child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  const Text(
                                                      'MON ESPACE DE RÉVISION',
                                                      style: TextStyle(
                                                          color:
                                                              Color(0xffffd991),
                                                          fontSize: 10.5,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          letterSpacing: 1.25)),
                                                  const SizedBox(height: 12),
                                                  Padding(
                                                      padding: EdgeInsets.only(
                                                          right: compact
                                                              ? 0
                                                              : wide
                                                                  ? 260
                                                                  : box.maxWidth *
                                                                      .32),
                                                      child: Text(
                                                          'Que veux-tu apprendre aujourd’hui ?',
                                                          style: TextStyle(
                                                              color:
                                                                  Colors.white,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w900,
                                                              fontSize: wide
                                                                  ? 37
                                                                  : 25,
                                                              height: 1.09,
                                                              letterSpacing:
                                                                  -.85))),
                                                  const SizedBox(height: 22),
                                                  Wrap(
                                                      spacing: 8,
                                                      runSpacing: 10,
                                                      children: [
                                                        FilledButton.icon(
                                                            style: FilledButton.styleFrom(
                                                                padding: const EdgeInsets
                                                                    .symmetric(
                                                                    horizontal:
                                                                        14),
                                                                backgroundColor:
                                                                    sun,
                                                                foregroundColor:
                                                                    ink),
                                                            onPressed: () =>
                                                                go(151),
                                                            icon: const Icon(
                                                                Icons
                                                                    .menu_book_rounded,
                                                                size: 19),
                                                            label: const Text(
                                                                'Mes leçons')),
                                                        OutlinedButton.icon(
                                                            style: OutlinedButton.styleFrom(
                                                                padding: const EdgeInsets
                                                                    .symmetric(
                                                                    horizontal:
                                                                        11),
                                                                side: const BorderSide(
                                                                    color: Colors
                                                                        .white54),
                                                                foregroundColor:
                                                                    Colors
                                                                        .white),
                                                            onPressed: () =>
                                                                go(152),
                                                            icon: const Icon(
                                                                Icons
                                                                    .science_outlined,
                                                                size: 19),
                                                            label: const Text(
                                                                'Laboratoire')),
                                                      ])
                                                ]))
                                      ]);
                                }))),
                        const SizedBox(height: 24),
                        const Text('Accès rapide',
                            style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -.4)),
                        const SizedBox(height: 12),
                        Reveal(
                            millis: 580,
                            child: LayoutBuilder(builder: (_, box) {
                              final cols = box.maxWidth < 305 ||
                                      MediaQuery.textScalerOf(context)
                                              .scale(16) >
                                          20
                                  ? 2
                                  : 4;
                              return Wrap(spacing: 8, runSpacing: 9, children: [
                                for (final tile in live
                                    ? const [
                                        (
                                          15,
                                          'Agenda',
                                          Icons.calendar_month_rounded,
                                          iris,
                                          Color(0xffece9ff)
                                        ),
                                        (
                                          81,
                                          'Outils',
                                          Icons.calculate_outlined,
                                          Color(0xffa2490e),
                                          Color(0xffffeed6)
                                        ),
                                        (
                                          91,
                                          'Pass',
                                          Icons.workspace_premium_outlined,
                                          jade,
                                          Color(0xffddf6ef)
                                        ),
                                        (
                                          100,
                                          'Aide',
                                          Icons.support_agent,
                                          Color(0xffaf3664),
                                          Color(0xffffe6f0)
                                        )
                                      ]
                                    : const [
                                        (
                                          11,
                                          'Accueil',
                                          Icons.space_dashboard_rounded,
                                          iris,
                                          Color(0xffece9ff)
                                        ),
                                        (
                                          34,
                                          'Quiz',
                                          Icons.bolt_rounded,
                                          Color(0xffa2490e),
                                          Color(0xffffeed6)
                                        ),
                                        (
                                          41,
                                          'Annales',
                                          Icons.auto_stories_rounded,
                                          jade,
                                          Color(0xffddf6ef)
                                        ),
                                        (
                                          16,
                                          'Progrès',
                                          Icons.insights_rounded,
                                          Color(0xffaf3664),
                                          Color(0xffffe6f0)
                                        )
                                      ])
                                  SizedBox(
                                      width: (box.maxWidth - 8 * (cols - 1)) /
                                          cols,
                                      child: Material(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(19),
                                          child: InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(19),
                                              onTap: () => go(tile.$1),
                                              child: Padding(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      vertical: 13,
                                                      horizontal: 3),
                                                  child: Column(children: [
                                                    DecoratedBox(
                                                        decoration: BoxDecoration(
                                                            color: tile.$5,
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        13)),
                                                        child: Padding(
                                                            padding:
                                                                const EdgeInsets
                                                                    .all(10),
                                                            child: Icon(tile.$3,
                                                                color: tile.$4,
                                                                size: 22))),
                                                    const SizedBox(height: 8),
                                                    Text(tile.$2,
                                                        style: const TextStyle(
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            fontSize: 13))
                                                  ])))))
                              ]);
                            })),
                        const SizedBox(height: 26),
                        if (live) ...[
                          Card(
                              child: ListTile(
                                  leading: const Icon(
                                      Icons.auto_stories_rounded,
                                      color: iris),
                                  title: const Text('Annales BEPC et BAC'),
                                  subtitle: const Text(
                                      'Sujets, barèmes et corrigés des éditeurs'),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => go(41))),
                          ListenableBuilder(
                              listenable: account,
                              builder: (_, child) => Card(
                                  child: ListTile(
                                      leading: const Icon(
                                          Icons.account_circle_outlined),
                                      title:
                                          Text(account.alias ?? 'Se connecter'),
                                      subtitle: Text(account.id == null
                                          ? 'Retrouve ton espace élève'
                                          : 'Gérer mon profil et ma session'),
                                      trailing: const Icon(Icons.chevron_right),
                                      onTap: () =>
                                          go(account.id == null ? 3 : 12)))),
                          CommunityShortcuts(go: go),
                          for (final option in const [
                            (
                              13,
                              'Préférences et sauvegarde',
                              Icons.cloud_sync_outlined
                            ),
                            (16, 'Mes résultats', Icons.insights_rounded),
                            (17, 'Mes objectifs', Icons.flag_outlined),
                            (88, 'Mon cahier', Icons.edit_note_outlined)
                          ])
                            ListTile(
                                leading: Icon(option.$3),
                                title: Text(option.$2),
                                onTap: () => go(option.$1)),
                        ] else ...[
                          const Text('Explorer les parcours',
                              style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -.4)),
                          const SizedBox(height: 12),
                          TextField(
                              controller: searchField,
                              onChanged: (s) => setState(() => search = s),
                              decoration: InputDecoration(
                                  prefixIcon: const Icon(Icons.search_rounded),
                                  hintText: 'Écran ou numéro, ex. E023',
                                  suffixIcon: search.isEmpty
                                      ? null
                                      : IconButton(
                                          tooltip: 'Effacer',
                                          icon: const Icon(Icons.close),
                                          onPressed: () {
                                            searchField.clear();
                                            setState(() => search = '');
                                          }))),
                          const SizedBox(height: 10),
                          DropdownButton<int>(
                              isExpanded: true,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              borderRadius: BorderRadius.circular(20),
                              value: group,
                              items: [
                                const DropdownMenuItem(
                                    value: -1,
                                    child: Text('Tous les parcours')),
                                for (int i = 0; i < groups.length; i++)
                                  DropdownMenuItem(
                                      value: i,
                                      child: Text(groups[i],
                                          overflow: TextOverflow.ellipsis))
                              ],
                              onChanged: (v) =>
                                  setState(() => group = v ?? -1)),
                          const Padding(
                              padding: EdgeInsets.symmetric(vertical: 9),
                              child: Text(
                                  'Espace de test · Certaines fonctions sont simulées. Utilise un pseudonyme et des données fictives.',
                                  style: TextStyle(
                                      fontSize: 12, color: Color(0xff556078)))),
                          if (filtered.isEmpty)
                            const Text('Aucun écran trouvé.'),
                          for (int g = 0; g < groups.length; g++)
                            if (filtered.any((i) => i ~/ 10 == g))
                              Card(
                                  child: ExpansionTile(
                                      key: ValueKey('$g-$group-$search'),
                                      initiallyExpanded:
                                          group >= 0 || search.isNotEmpty,
                                      title: Text(groups[g],
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700)),
                                      leading: Icon(const [
                                        Icons.fingerprint_rounded,
                                        Icons.home_rounded,
                                        Icons.school_rounded,
                                        Icons.edit_note_rounded,
                                        Icons.folder_copy_rounded,
                                        Icons.auto_awesome_rounded,
                                        Icons.assignment_rounded,
                                        Icons.emoji_events_rounded,
                                        Icons.handyman_rounded,
                                        Icons.storefront_rounded,
                                        Icons.family_restroom_rounded,
                                        Icons.co_present_rounded,
                                        Icons.apartment_rounded,
                                        Icons.admin_panel_settings_rounded,
                                        Icons.shield_rounded
                                      ][g]),
                                      children: [
                                    for (final i
                                        in filtered.where((i) => i ~/ 10 == g))
                                      ListTile(
                                          leading: Text(
                                              'E${(i + 1).toString().padLeft(3, "0")}',
                                              style: TextStyle(
                                                  color: color.primary)),
                                          title: Text(titles[i]),
                                          trailing:
                                              const Icon(Icons.chevron_right),
                                          onTap: () => go(i + 1))
                                  ])),
                        ]
                      ])))),
    );
  }
}

const labNames = {
  'ohm': 'Loi d’Ohm',
  'projectile': 'Trajectoire et énergie',
  'derivative': 'Dérivée et tangente',
  'lens': 'Lentilles et foyer',
  'foodweb': 'Réseaux alimentaires',
};

class Laboratory extends StatefulWidget {
  const Laboratory({super.key});
  @override
  State<Laboratory> createState() => _LaboratoryState();
}

class _LaboratoryState extends State<Laboratory> {
  String model = 'ohm';
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Laboratoire')),
        body: Center(
            child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Wrap(spacing: 8, children: [
              for (final e in labNames.entries)
                ChoiceChip(
                    label: Text(e.value),
                    selected: model == e.key,
                    onSelected: (_) => setState(() => model = e.key))
            ]),
            const SizedBox(height: 16),
            ScienceLab(key: ValueKey(model), model: model),
          ]),
        )),
      );
}
