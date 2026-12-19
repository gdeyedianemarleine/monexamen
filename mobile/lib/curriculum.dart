import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const statuses = {
  'revision': 'Révision ciblée',
  'direct': 'Point du programme repéré',
  'appui': 'Activité d’appui',
  'non_repere': 'Correspondance à confirmer',
  'atelier': 'Atelier relié à la progression',
};

class SourceLink extends StatelessWidget {
  final String url;
  const SourceLink(this.url, {super.key});
  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('DPFC · Page ${Uri.parse(url).fragment.split('=').last}'),
        subtitle: SelectableText(url),
        trailing: IconButton(
          icon: const Icon(Icons.copy),
          tooltip: 'Copier le lien du PDF',
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: url));
            if (context.mounted)
              ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('Lien copié')));
          },
        ),
      );
}

class Progression extends StatefulWidget {
  final List<Map<String, dynamic>> items;
  final ValueChanged<String> onStudy;
  const Progression(this.items, {required this.onStudy, super.key});
  @override
  State<Progression> createState() => _ProgressionState();
}

class _ProgressionState extends State<Progression> {
  String search = '', scope = '';
  @override
  Widget build(BuildContext context) {
    final values = widget.items
        .where((item) =>
            (scope.isEmpty || item['scope'] == scope) &&
            [
              item['competency'],
              item['revision'],
              item['subject'],
              ...item['topics']
            ].join(' ').toLowerCase().contains(search.toLowerCase().trim()))
        .toList();
    return Scaffold(
        appBar: AppBar(title: const Text('Progressions 2026–2027')),
        body: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: values.length + 1,
            itemBuilder: (context, i) {
              if (i == 0)
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                          'Index de travail établi à partir des publications de la DPFC. Les titres synthétisent les documents. Le nombre de groupes ne mesure pas la couverture des cours.'),
                      TextField(
                          decoration: const InputDecoration(
                              labelText: 'Chercher une notion'),
                          onChanged: (v) => setState(() => search = v)),
                      DropdownButton<String>(
                          value: scope,
                          isExpanded: true,
                          items: [
                            const DropdownMenuItem(
                                value: '',
                                child: Text('Tous les niveaux sélectionnés')),
                            for (final name in widget.items
                                .map((m) => m['scope'] as String)
                                .toSet())
                              DropdownMenuItem(value: name, child: Text(name))
                          ],
                          onChanged: (v) => setState(() => scope = v ?? '')),
                      Text('${values.length} groupe(s) de notions',
                          style: Theme.of(context).textTheme.titleMedium)
                    ]);
              final item = values[i - 1];
              return ExpansionTile(
                  key: ValueKey(item['id']),
                  title: Text(item['competency']),
                  subtitle: Text("${item['subject']} · ${item['scope']}"),
                  children: [
                    for (final topic in item['topics'])
                      ListTile(title: Text(topic)),
                    FilledButton.icon(
                        onPressed: () => widget.onStudy(item['revision']),
                        icon: const Icon(Icons.play_arrow),
                        label: Text(item['revision'])),
                    SourceLink(item['url'])
                  ]);
            }));
  }
}
