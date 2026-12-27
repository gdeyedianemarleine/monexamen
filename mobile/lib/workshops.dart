import 'bank_sync.dart';
import 'bank.dart' show BankPage;
import 'dart:typed_data' show BytesBuilder, Uint8List;
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';
import 'asset_parse.dart';
import 'design.dart';
import 'main.dart' show Lesson, decodeLibrary;
import 'offline_catalog.dart';
import 'practice.dart';
import 'series.dart';
import 'study.dart';

typedef _Row = Map<String, dynamic>;
const _cache = 'mission.workshops.v1';
const canRefresh = live || bool.fromEnvironment('MISSION_WORKSHOP_SYNC');
const _limit = 2000000;
final _address = Uri.https('raw.githubusercontent.com',
    '/gdeyedianemarleine/monexamen/main/mobile/assets/workshops.json');

List<_Row> parseWorkshops(String raw, {bool fullPack = false}) {
  if (raw.length > (fullPack ? 12 * 1024 * 1024 : _limit))
    throw const FormatException();
  final rows = decodeLibrary(raw);
  final ids = <String>{};
  if (rows.isEmpty || rows.length > (fullPack ? 5000 : 1500))
    throw const FormatException();
  bool label(dynamic s) =>
      s is String &&
      s.trim().isNotEmpty &&
      s.length <= 1600 &&
      !RegExp(r'https?://|www\.|@', caseSensitive: false).hasMatch(s);
  for (final row in rows) {
    final c = row['content'], level = c['level'], series = row['series'];
    if (row['id'] is! String ||
        !RegExp(r'^[0-9a-f]{32}$').hasMatch(row['id']) ||
        !ids.add(row['id']) ||
        row['version'] is! int ||
        row.containsKey('ref') ||
        !label(c['subject']) ||
        !label(c['title']) ||
        !label(c['skill']) ||
        series is! List ||
        !(level == 'BEPC' && series.isEmpty ||
            level == 'BAC' &&
                series.isNotEmpty &&
                series.every(bacSeries.contains)))
      throw const FormatException();
    final blocks = c['blocks'] as List;
    if (blocks.map((b) => b['type']).join(',') !=
        'text,card,choice,gap,summary') throw const FormatException();
    for (final b in blocks) {
      final d = b['data'], kind = b['type'];
      if (b['id'] != kind ||
          b['alt'] != '' ||
          !label(d['text']) ||
          b['settings'] is! Map) throw const FormatException();
      if (kind == 'choice' || kind == 'gap') {
        if (!label(d['feedback']) || b['settings']['points'] != 1)
          throw const FormatException();
      } else if (b['settings']['points'] != null) {
        throw const FormatException();
      }
      if ((kind == 'card' || kind == 'gap') && !label(d['answer']))
        throw const FormatException();
      if (kind == 'choice') {
        final options = d['options'], ans = d['answer'];
        if (options is! List ||
            options.length != 3 ||
            !options.every(label) ||
            options.toSet().length != 3 ||
            ans is! int ||
            ans < 0 ||
            ans >= 3) throw const FormatException();
      }
    }
  }
  return rows;
}

List<_Row> _decode(Uint8List bytes) => parseWorkshops(utf8.decode(bytes));

List<_Row>? _current;
Future<List<_Row>>? _loading;
Future<List<_Row>> workshopRows() async {
  if (bankPack != null) return bankPack!.workshops;
  if (_current != null) return _current!;
  // Le catalogue, les examens et les jeux partagent la même lecture.
  final rows = await (_loading ??= _load().whenComplete(() => _loading = null));
  return _current ??= rows;
}

Future<List<_Row>> _load() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(_cache);
  if (raw != null) {
    try {
      return await compute(parseWorkshops, raw);
    } catch (_) {
      await prefs.remove(_cache);
    }
  }
  return parseAsset('assets/workshops.json', _decode);
}

Future<List<_Row>> updateWorkshops(http.Client client) async {
  final req = http.Request('GET', _address)..followRedirects = false;
  final res = await client.send(req).timeout(const Duration(seconds: 12));
  if (res.statusCode != 200 || (res.contentLength ?? 0) > _limit)
    throw const FormatException();
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in res.stream.timeout(const Duration(seconds: 12))) {
    if (bytes.length + chunk.length > _limit) throw const FormatException();
    bytes.add(chunk);
  }
  final raw = utf8.decode(bytes.takeBytes());
  final rows = await compute(parseWorkshops, raw);
  final prefs = await SharedPreferences.getInstance();
  if (!await prefs.setString(_cache, raw))
    throw StateError('Stockage indisponible');
  _current = rows;
  invalidateCatalogue();
  return rows;
}

bool inClass(_Row row, String exam, String series) =>
    (exam == 'BEPC' && series.isEmpty ||
        exam == 'BAC' && bacSeries.contains(series)) &&
    matchesSeries(row, exam, series);

class Workshops extends StatefulWidget {
  const Workshops(
      {super.key, this.subject, this.onLesson, this.onRefresh, this.courses});
  final String? subject;
  final List<_Row>? courses;
  final VoidCallback? onRefresh;
  final ValueChanged<_Row>? onLesson;
  @override
  State<Workshops> createState() => _WorkshopsState();
}

class _WorkshopsState extends State<Workshops> {
  @override
  void initState() {
    super.initState();
    bankRevision.addListener(reload);
  }

  @override
  void dispose() {
    bankRevision.removeListener(reload);
    super.dispose();
  }

  void reload() {
    setState(() {
      data = workshopRows();
      if (widget.courses == null) base = offlineRows();
    });
  }

  late Future<List<_Row>> base =
      widget.courses == null ? offlineRows() : Future.value(widget.courses);
  Future<List<_Row>> data = workshopRows();
  String query = '';
  late String subject = widget.subject ?? '';
  bool syncing = false;
  String plain(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[àâ]'), 'a')
      .replaceAll('ô', 'o')
      .replaceAll('ç', 'c')
      .replaceAll(RegExp('[îï]'), 'i');
  Future<void> refresh() async {
    final client = http.Client();
    setState(() => syncing = true);
    try {
      if (await refreshBank()) {
        if (mounted) missionToast(context, 'Recherche de mises à jour…');
        return;
      }
      if (bankPack != null) throw const FormatException();
      final fresh = await updateWorkshops(client);
      if (!mounted) return;
      setState(() => data = Future.value(fresh));
      widget.onRefresh?.call();
      missionToast(context, 'Ateliers à jour');
    } catch (_) {
      if (mounted)
        missionToast(context,
            'Mise à jour impossible. Tes activités restent disponibles.');
    } finally {
      client.close();
      if (mounted) setState(() => syncing = false);
    }
  }

  Future<void> open(_Row row) async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || !inClass(row, study.exam, study.series)) return;
    if (widget.onLesson != null) {
      widget.onLesson!(row);
      return;
    }
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => Lesson(row: row, store: prefs)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Ateliers'), actions: [
        IconButton(
            tooltip: 'Banque pédagogique',
            icon: const Icon(Icons.local_library_outlined),
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const BankPage()))),
        if (canRefresh)
          IconButton(
              tooltip: 'Actualiser les ateliers',
              onPressed: syncing ? null : refresh,
              icon: const Icon(Icons.sync_rounded))
      ]),
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: ListenableBuilder(
                      listenable: study,
                      builder: (context, _) => FutureBuilder<List<_Row>>(
                          future: data,
                          builder: (context, snap) {
                            if (snap.hasError)
                              return const Center(
                                  child: Text('Activités indisponibles.'));
                            if (!snap.hasData)
                              return const Center(
                                  child: CircularProgressIndicator());
                            final selected = snap.data!
                                .where(
                                    (r) => inClass(r, study.exam, study.series))
                                .toList();
                            return FutureBuilder<List<_Row>>(
                                future: base,
                                builder: (context, local) {
                                  final extra = (local.data ?? [])
                                      .where((r) =>
                                          (widget.courses != null ||
                                              r['order'] != null) &&
                                          inClass(r, study.exam, study.series))
                                      .toList();
                                  final all = [...selected, ...extra];
                                  final subjects = all
                                      .map((r) =>
                                          r['content']['subject'] as String)
                                      .toSet()
                                      .toList();
                                  final chosen =
                                      subjects.contains(subject) ? subject : '';
                                  final rows = all.where((r) {
                                    final c = r['content'];
                                    return (chosen.isEmpty ||
                                            c['subject'] == chosen) &&
                                        plain('${c['title']} ${c['subject']} ${c['skill']}')
                                            .contains(query);
                                  }).toList();
                                  return ListView.builder(
                                      padding: const EdgeInsets.fromLTRB(
                                          18, 8, 18, 32),
                                      itemCount: 1 + rows.length,
                                      itemBuilder: (context, i) {
                                        if (i == 0)
                                          return Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                if (syncing)
                                                  const LinearProgressIndicator(),
                                                Container(
                                                    padding:
                                                        const EdgeInsets.all(
                                                            20),
                                                    decoration: BoxDecoration(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(24),
                                                        gradient:
                                                            const LinearGradient(
                                                                colors: [
                                                              Color(0xff4123a6),
                                                              iris
                                                            ])),
                                                    child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(
                                                              study.exam ==
                                                                      'BEPC'
                                                                  ? 'TROISIÈME  ·  BEPC'
                                                                  : study.label,
                                                              style: const TextStyle(
                                                                  color: Colors
                                                                      .white,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .bold,
                                                                  letterSpacing:
                                                                      1.5)),
                                                          const SizedBox(
                                                              height: 10),
                                                          const Text(
                                                              'À toi de jouer',
                                                              style: TextStyle(
                                                                  color: Colors
                                                                      .white,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w900,
                                                                  fontSize:
                                                                      27)),
                                                          const Text(
                                                              'Explore une notion, teste ta réponse et découvre la méthode.',
                                                              style: TextStyle(
                                                                  color: Colors
                                                                      .white)),
                                                          const SizedBox(
                                                              height: 14),
                                                          FilledButton.icon(
                                                              style: FilledButton.styleFrom(
                                                                  backgroundColor:
                                                                      Colors
                                                                          .white,
                                                                  foregroundColor:
                                                                      iris),
                                                              icon: const Icon(Icons
                                                                  .bolt_rounded),
                                                              onPressed: rows
                                                                      .isEmpty
                                                                  ? null
                                                                  : () => Navigator.push(
                                                                      context,
                                                                      MaterialPageRoute(
                                                                          builder: (_) => Practice(
                                                                              rows: rows.take(8).toList(),
                                                                              kind: 'Exercices',
                                                                              subject: chosen.isEmpty ? 'Révisions' : chosen))),
                                                              label: const Text('Quiz express'))
                                                        ])),
                                                const SizedBox(height: 16),
                                                TextField(
                                                    onChanged: (s) => setState(
                                                        () => query =
                                                            plain(s.trim())),
                                                    decoration:
                                                        const InputDecoration(
                                                            prefixIcon: Icon(
                                                                Icons.search),
                                                            hintText:
                                                                'Rechercher une notion')),
                                                const SizedBox(height: 8),
                                                SingleChildScrollView(
                                                    scrollDirection:
                                                        Axis.horizontal,
                                                    child: Row(children: [
                                                      for (final s in [
                                                        '',
                                                        ...subjects
                                                      ])
                                                        Padding(
                                                            padding:
                                                                const EdgeInsets
                                                                    .only(
                                                                    right: 8),
                                                            child: ChoiceChip(
                                                                showCheckmark:
                                                                    false,
                                                                label: Text(
                                                                    s.isEmpty
                                                                        ? 'Tout'
                                                                        : s),
                                                                selected:
                                                                    chosen == s,
                                                                onSelected: (_) =>
                                                                    setState(() =>
                                                                        subject =
                                                                            s)))
                                                    ])),
                                                const SizedBox(height: 12),
                                                Text(
                                                    rows.isEmpty
                                                        ? 'Aucune notion trouvée'
                                                        : '${rows.length} activités',
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .titleMedium),
                                                const SizedBox(height: 8)
                                              ]);
                                        final row = rows[i - 1],
                                            c = row['content'];
                                        final generated =
                                            selected.contains(row);
                                        return Card(
                                            child: ListTile(
                                                contentPadding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 14,
                                                        vertical: 8),
                                                leading: CircleAvatar(
                                                    backgroundColor: generated
                                                        ? const Color(
                                                            0xffe3f7ef)
                                                        : const Color(
                                                            0xffeeeaff),
                                                    child: Icon(
                                                        generated
                                                            ? Icons.bolt_rounded
                                                            : Icons
                                                                .auto_stories_outlined,
                                                        color: generated
                                                            ? jade
                                                            : iris)),
                                                title: Text(c['title'],
                                                    style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w700)),
                                                subtitle: Text(
                                                    "${c['subject']} · ${generated ? 'Défi en 5 étapes' : 'Cours guidé'}"),
                                                trailing: const Icon(Icons.chevron_right),
                                                onTap: () => open(row)));
                                      });
                                });
                          }))))));
}
