part of 'document_reader.dart';

String _plain(String value) => value
    .toLowerCase()
    .replaceAll(RegExp('[éèêë]'), 'e')
    .replaceAll(RegExp('[àâä]'), 'a')
    .replaceAll(RegExp('[ùûü]'), 'u')
    .replaceAll(RegExp('[îï]'), 'i')
    .replaceAll(RegExp('[ôö]'), 'o')
    .replaceAll('ç', 'c')
    .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
    .trim();

class ClassDocument {
  final DocumentRef document;
  final String title, subject, kind, level;
  final Set<String> series;
  ClassDocument._(this.document, this.title, this.subject, this.kind,
      this.level, this.series);
  late final _search = _plain('$title $subject $kind');
  bool matches(String exam, String track, String type, String query) =>
      level == exam &&
      (level == 'BEPC' || series.contains(track)) &&
      (type.isEmpty || type == kind) &&
      _plain(query).split(' ').every(_search.contains);

  static List<ClassDocument> parse(String json) {
    final rows = jsonDecode(json);
    if (rows is! List) throw const FormatException();
    final result = <ClassDocument>[];
    for (final row in rows) {
      if (row is! Map) continue;
      final id = row['id'],
          pages = row['pages'],
          level = row['level'],
          tracks = row['series'];
      if (id is! String ||
          !RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(id) ||
          pages is! int ||
          pages < 1 ||
          pages > 10000 ||
          !['BEPC', 'BAC'].contains(level) ||
          tracks is! List) continue;
      if (level == 'BEPC'
          ? tracks.isNotEmpty
          : tracks.isEmpty || !tracks.every(bacSeries.contains)) continue;
      final labels = [row['title'], row['subject'], row['kind']];
      if (labels.any((value) =>
          value is! String ||
          value.trim().isEmpty ||
          RegExp(r'https?://|www\.', caseSensitive: false).hasMatch(value)))
        continue;
      result.add(ClassDocument._(DocumentRef._(id, pages, 1), labels[0].trim(),
          labels[1].trim(), labels[2].trim(), level, Set<String>.from(tracks)));
    }
    if (rows.isNotEmpty && result.isEmpty) throw const FormatException();
    return result;
  }
}

Future<List<ClassDocument>> fetchClassDocuments({http.Client? client}) async {
  final bytes = await _download(
      Uri.https('monexamen.vercel.app', '/documents/classes.json'),
      'application/json',
      4 * 1024 * 1024,
      client);
  return ClassDocument.parse(utf8.decode(bytes));
}

class ClassDocumentsPage extends StatefulWidget {
  final String exam, series;
  final Future<List<ClassDocument>> Function() load;
  const ClassDocumentsPage(
      {super.key,
      required this.exam,
      required this.series,
      this.load = fetchClassDocuments});

  @override
  State<ClassDocumentsPage> createState() => _ClassDocumentsPageState();
}

class _ClassDocumentsPageState extends State<ClassDocumentsPage> {
  late String level = widget.exam == 'BAC' ? 'BAC' : 'BEPC';
  late String series = bacSeries.contains(widget.series) ? widget.series : '';
  late Future<List<ClassDocument>?> future = _load();
  final search = TextEditingController();
  String kind = '', query = '';

  Future<List<ClassDocument>?> _load() async {
    try {
      return await widget.load();
    } catch (_) {
      return null;
    }
  }

  void refresh() => setState(() {
        future = _load();
        kind = '';
      });
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Widget selector(String label, String selected, List<String> options,
      ValueChanged<String> onChanged) {
    return DropdownButtonFormField<String>(
        key: ValueKey((label, selected)),
        initialValue: selected,
        isExpanded: true,
        decoration: InputDecoration(labelText: label, isDense: true),
        items: [
          for (final v in options)
            DropdownMenuItem(
                value: v,
                child: Text(v.isEmpty ? 'Tous les types' : v,
                    overflow: TextOverflow.ellipsis))
        ],
        onChanged: (v) {
          if (v != null) onChanged(v);
        });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Documents de classe'), actions: [
        if (offline)
          IconButton(
              tooltip: 'Tous les documents numérisés',
              icon: const Icon(Icons.library_books_outlined),
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const ScanLibrary()))),
        IconButton(
            tooltip: 'Actualiser',
            onPressed: refresh,
            icon: const Icon(Icons.refresh))
      ]),
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 790),
                  child: FutureBuilder<List<ClassDocument>?>(
                      future: future,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done)
                          return const Center(
                              child: CircularProgressIndicator(
                                  semanticsLabel: 'Chargement des documents'));
                        final all = snapshot.data;
                        if (all == null)
                          return Center(
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                const Icon(
                                    offline
                                        ? Icons.folder_off_outlined
                                        : Icons.cloud_off_outlined,
                                    size: 40),
                                const SizedBox(height: 12),
                                const Text(offline
                                    ? 'Bibliothèque hors ligne absente ou illisible.'
                                    : 'Bibliothèque indisponible pour le moment.'),
                                TextButton(
                                    onPressed: refresh,
                                    child: const Text('Réessayer'))
                              ]));
                        final track = series.isNotEmpty
                            ? series
                            : bacSeries.firstWhere(
                                (s) =>
                                    all.any((item) => item.series.contains(s)),
                                orElse: () => bacSeries.first);
                        final scoped = all.where(
                            (item) => item.matches(level, track, '', ''));
                        final kinds = scoped.map((r) => r.kind).toSet().toList()
                          ..sort();
                        final rows = scoped
                            .where((item) =>
                                item.matches(level, track, kind, query))
                            .toList();
                        return ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
                            itemCount: rows.length + 1,
                            itemBuilder: (context, index) {
                              if (index == 0)
                                return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Wrap(
                                          spacing: 8,
                                          runSpacing: 4,
                                          children: [
                                            for (final (value, label) in const [
                                              ('BEPC', '3e · BEPC'),
                                              ('BAC', 'Terminale · BAC')
                                            ])
                                              ChoiceChip(
                                                  label: Text(label),
                                                  selected: value == level,
                                                  onSelected: (_) =>
                                                      setState(() {
                                                        level = value;
                                                        kind = '';
                                                      })),
                                          ]),
                                      const SizedBox(height: 16),
                                      if (level == 'BAC') ...[
                                        selector(
                                            'Série',
                                            track,
                                            bacSeries,
                                            (v) => setState(() {
                                                  series = v;
                                                  kind = '';
                                                })),
                                        const SizedBox(height: 14)
                                      ],
                                      selector(
                                          'Type de document',
                                          kind,
                                          ['', ...kinds],
                                          (v) => setState(() => kind = v)),
                                      const SizedBox(height: 14),
                                      TextField(
                                          controller: search,
                                          onChanged: (v) =>
                                              setState(() => query = v),
                                          decoration: InputDecoration(
                                              hintText:
                                                  'Un titre, une matière…',
                                              prefixIcon:
                                                  const Icon(Icons.search),
                                              suffixIcon: query.isEmpty
                                                  ? null
                                                  : IconButton(
                                                      tooltip: 'Effacer',
                                                      icon: const Icon(
                                                          Icons.close),
                                                      onPressed: () =>
                                                          setState(() {
                                                            search.clear();
                                                            query = '';
                                                          })))),
                                      const SizedBox(height: 20),
                                      Semantics(
                                          liveRegion: true,
                                          child: Text(
                                              '${rows.length} document${rows.length == 1 ? '' : 's'}',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium)),
                                      const SizedBox(height: 10),
                                      if (rows.isEmpty)
                                        Text(scoped.isEmpty
                                            ? 'Aucun document publié pour ce parcours.'
                                            : 'Aucun document ne correspond à ces filtres.'),
                                    ]);
                              final row = rows[index - 1];
                              return Card(
                                  child: ListTile(
                                      leading: const CircleAvatar(
                                          backgroundColor: Color(0xffede9ff),
                                          child: Icon(Icons.menu_book_rounded,
                                              color: Color(0xff6746f6))),
                                      title: Text(row.title,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700)),
                                      subtitle: Text(
                                          '${row.subject} · ${row.kind}\n${row.document.pages} page${row.document.pages > 1 ? 's' : ''}'),
                                      trailing: const Icon(Icons.chevron_right),
                                      onTap: () => Navigator.push(
                                          context,
                                          MaterialPageRoute<void>(
                                              builder: (_) => DocumentReader(
                                                  document: row.document,
                                                  title: row.title)))));
                            });
                      })))));
}

/// A complete shelf, including the source volumes and progressions that are
/// not assigned to any one class. No source URLs are shown.
class ScanLibrary extends StatefulWidget {
  const ScanLibrary({super.key});
  @override
  State<ScanLibrary> createState() => _ScanLibraryState();
}

class _ScanLibraryState extends State<ScanLibrary> {
  final catalog = rootBundle
      .loadString('assets/scans_catalog.json')
      .then((text) => (jsonDecode(text) as List).cast<Map<String, dynamic>>());
  String query = '';
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Tous les documents')),
      body: SafeArea(
          child: FutureBuilder<List<Map<String, dynamic>>>(
              future: catalog,
              builder: (context, snapshot) {
                if (snapshot.hasError)
                  return const Center(child: Text('Index illisible.'));
                if (!snapshot.hasData)
                  return const Center(child: CircularProgressIndicator());
                final words = _plain(query).split(' ');
                final docs = snapshot.data!
                    .where((d) => words.every(_plain(d['title']).contains))
                    .toList();
                final pages =
                    docs.fold<int>(0, (s, d) => s + (d['pages'] as int));
                return Column(children: [
                  Padding(
                      padding: const EdgeInsets.all(14),
                      child: TextField(
                          decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.search),
                              labelText: 'Titre, matière ou année'),
                          onChanged: (text) => setState(() => query = text))),
                  Text('${docs.length} documents · $pages pages'),
                  Expanded(
                      child: ListView.builder(
                          key: ValueKey(query),
                          itemCount: docs.length,
                          itemBuilder: (context, i) {
                            final doc = docs[i];
                            return ListTile(
                                leading: const Icon(Icons.menu_book_outlined),
                                title: Text(doc['title']),
                                subtitle: Text('${doc["pages"]} pages'),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                        builder: (_) => DocumentReader(
                                            document: DocumentRef._(
                                                doc['id'], doc['pages'], 1),
                                            title: doc['title']))));
                          }))
                ]);
              })));
}
