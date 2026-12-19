import 'package:flutter/material.dart';
import 'catalog.dart';
import 'lab.dart';
import 'student.dart';
import 'tools.dart';
import 'community.dart';

Widget screenFor(int id, void Function(int) go) {
  RangeError.checkValueInInterval(id, 1, 150);
  if (id <= 50) return studentScreen(id, go);
  if (id <= 100) return toolsScreen(id, go);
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
        title: const Text('MISSION BEPC & BAC',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        leading: Icon(Icons.auto_stories_rounded, color: color.primary),
      ),
      body: Center(
          child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980),
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(
                  colors: [Color(0xff312e81), Color(0xff5441d8)]),
            ),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('MON ESPACE DE RÉVISION',
                  style: TextStyle(
                      color: Color(0xffffdf89),
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.bold,
                      fontSize: 12)),
              const SizedBox(height: 10),
              const Text('Que veux-tu apprendre aujourd’hui ?',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 26,
                      height: 1.15)),
              const SizedBox(height: 18),
              Wrap(spacing: 10, runSpacing: 10, children: [
                FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: color.primary),
                    onPressed: () => go(151),
                    icon: const Icon(Icons.menu_book),
                    label: const Text('Mes leçons')),
                FilledButton.tonalIcon(
                    onPressed: () => go(152),
                    icon: const Icon(Icons.science_outlined),
                    label: const Text('Laboratoire')),
              ]),
            ]),
          ),
          const SizedBox(height: 24),
          Text('Explorer les parcours',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          const Text(
              'Comptes sur serveur et entraînement local. Les achats restent simulés. Utilise un pseudonyme et des données fictives.'),
          const SizedBox(height: 14),
          TextField(
              controller: searchField,
              onChanged: (s) => setState(() => search = s),
              decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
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
              value: group,
              items: [
                const DropdownMenuItem(
                    value: -1, child: Text('Tous les parcours')),
                for (var i = 0; i < groups.length; i++)
                  DropdownMenuItem(
                      value: i,
                      child: Text(groups[i], overflow: TextOverflow.ellipsis))
              ],
              onChanged: (v) => setState(() => group = v ?? -1)),
          if (filtered.isEmpty) const Text('Aucun écran trouvé.'),
          for (var g = 0; g < groups.length; g++)
            if (filtered.any((i) => i ~/ 10 == g))
              Card(
                  child: ExpansionTile(
                      key: ValueKey('$g-$group-$search'),
                      initiallyExpanded: group >= 0 || search.isNotEmpty,
                      title: Text(groups[g]),
                      leading: CircleAvatar(
                          child: Text(String.fromCharCode(65 + g))),
                      children: [
                    for (final i in filtered.where((i) => i ~/ 10 == g))
                      ListTile(
                          leading: Text(
                              'E${(i + 1).toString().padLeft(3, "0")}',
                              style: TextStyle(color: color.primary)),
                          title: Text(titles[i]),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => go(i + 1)),
                  ])),
        ]),
      )),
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
