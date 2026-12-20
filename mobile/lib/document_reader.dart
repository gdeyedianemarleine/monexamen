import 'dart:convert';
import 'dart:typed_data' show BytesBuilder;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'api_config.dart' show offline;
import 'paper_uri.dart';
import 'series.dart' show bacSeries;

part 'class_documents.dart';

/// The source URL is only a lookup key. No request goes to the original site.
class DocumentIndex {
  DocumentIndex._(this._entries);
  final Map<String, ({String id, int pages})> _entries;

  static Future<DocumentIndex> parse(String raw) async {
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final entries = <String, ({String id, int pages})>{};
    for (final pair in data.entries) {
      final uri = Uri.tryParse(pair.key);
      final value = pair.value;
      if (uri == null || !isPaperUri(uri) || uri.hasFragment || value is! Map)
        continue;
      final id = value['id'], pages = value['pages'];
      if (id is! String ||
          !RegExp(r'^[a-zA-Z0-9_-]{1,128}$').hasMatch(id) ||
          pages is! int ||
          pages < 1 ||
          pages > 10000) continue;
      entries[uri.toString()] = (id: id, pages: pages);
    }
    return DocumentIndex._(entries);
  }

  DocumentRef? resolve(String source) {
    final uri = Uri.tryParse(source.trim());
    if (uri == null || !isPaperUri(uri)) return null;
    final entry = _entries[uri.removeFragment().toString()];
    if (entry == null) return null;
    final page = uri.hasFragment ? int.tryParse(uri.fragment.substring(5)) : 1;
    if (page == null || page < 1 || page > entry.pages) return null;
    return DocumentRef._(entry.id, entry.pages, page);
  }
}

class DocumentRef {
  const DocumentRef._(this._id, this.pages, this.start);
  final String _id;
  final int pages, start;
  Uri pageUri(int number) {
    RangeError.checkValueInInterval(number, 1, pages);
    return Uri.https('monexamen.vercel.app', '/documents/$_id/$number.jpg');
  }
}

const _compact = offline && bool.fromEnvironment('MISSION_COMPACT');

/// Load bundled scans or download public pages without account headers or redirects. A failed request
/// never replaces an earlier page or reveals storage paths to the user.
Future<Uint8List> fetchDocumentPage(DocumentRef ref, int number,
    {http.Client? client}) async {
  final bytes = await _download(
      ref.pageUri(number), 'image/jpeg', 10 * 1024 * 1024, client);
  if (_compact) {
    if (bytes.length < 12 ||
        String.fromCharCodes(bytes, 0, 4) != 'RIFF' ||
        String.fromCharCodes(bytes, 8, 12) != 'WEBP') {
      throw const FormatException('Page compacte indisponible');
    }
    return bytes;
  }
  if (bytes.length < 4 ||
      bytes[0] != 0xff ||
      bytes[1] != 0xd8 ||
      bytes[2] != 0xff) {
    throw const FormatException('Image indisponible');
  }
  return bytes;
}

Future<Uint8List> _download(
    Uri url, String mime, int limit, http.Client? client) async {
  if (offline) {
    // These files are injected after the Flutter build, outside AssetManifest.
    // Only paths built from a validated document ID and page or fixed index
    // names reach this function. Never fall back to the network in this mode.
    final path = url.path.substring('/documents/'.length);
    final asset =
        _compact ? path.replaceFirst(RegExp(r'\.jpg$'), '.webp') : path;
    final data = await rootBundle.load('assets/scans/$asset');
    if (data.lengthInBytes > limit) throw const FormatException();
    return Uint8List.sublistView(data);
  }
  final transport = client ?? http.Client();
  const timeout = Duration(seconds: 18);

  try {
    final request = http.Request('GET', url)
      ..followRedirects = false
      ..headers['Accept'] = mime;
    final response = await transport.send(request).timeout(timeout);
    if (response.statusCode != 200 || (response.contentLength ?? 0) > limit) {
      throw const FormatException('Page indisponible');
    }
    final data = BytesBuilder(copy: false);
    await for (final chunk in response.stream.timeout(timeout)) {
      if (data.length + chunk.length > limit)
        throw const FormatException('Page trop volumineuse');
      data.add(chunk);
    }
    return data.takeBytes();
  } finally {
    if (client == null) transport.close();
  }
}

Future<DocumentIndex> fetchDocumentIndex({http.Client? client}) async {
  final bytes = await _download(
      Uri.https('monexamen.vercel.app', '/documents/index.json'),
      'application/json',
      4 * 1024 * 1024,
      client);
  return DocumentIndex.parse(utf8.decode(bytes));
}

class DocumentLookup {
  final Future<DocumentIndex> Function() fetch;
  DocumentLookup({this.fetch = fetchDocumentIndex});
  Future<DocumentIndex>? _pending;
  DateTime? _updated;

  Future<DocumentRef?> resolve(String source, AssetBundle bundle) async {
    final uri = Uri.tryParse(source);
    if (uri == null || !isPaperUri(uri)) return null;
    // The bundled scan index is authoritative for this edition. The online
    // catalogue may reference scans intentionally omitted from the package.
    if (!offline) {
      try {
        final local = await bundle.loadStructuredData<DocumentIndex>(
            'assets/documents.json', DocumentIndex.parse);
        final found = local.resolve(source);
        if (found != null) return found;
      } catch (_) {
        // An out-of-date local catalogue must not prevent a public update.
      }
    }
    final now = DateTime.now();
    if (_pending == null ||
        (!offline && now.difference(_updated!) > const Duration(minutes: 5))) {
      _updated = now;
      _pending = fetch();
    }
    final request = _pending!;
    try {
      return (await request).resolve(source);
    } catch (_) {
      if (identical(_pending, request)) _pending = null;
      rethrow;
    }
  }
}

final _lookup = DocumentLookup();

/// Shared by subject lists, lesson references, solutions and marking schemes.
class DocumentButton extends StatefulWidget {
  final String source, title;
  const DocumentButton({super.key, required this.source, required this.title});
  @override
  State<DocumentButton> createState() => _DocumentButtonState();
}

class _DocumentButtonState extends State<DocumentButton> {
  late Future<({DocumentRef? ref, bool failed})> reference;
  Future<({DocumentRef? ref, bool failed})> findRef() async {
    try {
      final result =
          await _lookup.resolve(widget.source, DefaultAssetBundle.of(context));
      return (ref: result, failed: false);
    } catch (_) {
      return (ref: null, failed: true);
    }
  }

  void resolve() {
    reference = findRef();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    resolve();
  }

  @override
  void didUpdateWidget(DocumentButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.source != oldWidget.source) resolve();
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<({DocumentRef? ref, bool failed})>(
          future: reference,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done)
              return const Text('Vérification du document…');
            if (snapshot.data?.failed != false)
              return TextButton.icon(
                  onPressed: () => setState(resolve),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Document indisponible. Réessayer'));
            final ref = snapshot.data?.ref;
            if (ref == null)
              return const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.file_present_outlined, size: 20),
                SizedBox(width: 8),
                Flexible(
                    child: Text(offline
                        ? 'Référence seule · document non inclus dans cette édition hors ligne.'
                        : 'Document indisponible dans cette édition.')),
              ]);
            return FilledButton.icon(
                icon: const Icon(Icons.menu_book_rounded),
                label: const Text('Lire le document'),
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => DocumentReader(
                            document: ref, title: widget.title))));
          });
}

class DocumentReader extends StatefulWidget {
  final DocumentRef document;
  final String title;
  final Future<Uint8List> Function(DocumentRef, int) load;
  const DocumentReader(
      {super.key,
      required this.document,
      required this.title,
      this.load = fetchDocumentPage});
  @override
  State<DocumentReader> createState() => _DocumentReaderState();
}

class _DocumentReaderState extends State<DocumentReader> {
  final _transform = TransformationController();
  final _surface = GlobalKey();
  final _cache = <int, Uint8List>{};
  late int page = widget.document.start;
  int get total => widget.document.pages;
  late Future<Uint8List?> _pending;
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    _pending = _fetch(page);
  }

  Future<Uint8List?> _fetch(int number) async {
    final revision = ++_revision;
    final cached = _cache.remove(number);
    final Uint8List bytes;
    try {
      bytes = cached ?? await widget.load(widget.document, number);
    } catch (_) {
      // An immediate network failure can precede the next Flutter frame.
      return null;
    }
    if (mounted && _revision == revision) {
      _cache[number] = bytes;
      if (_cache.length > 3) _cache.remove(_cache.keys.first);
    }
    return bytes;
  }

  void _show(int next, {bool retry = false}) {
    if (next < 1 || next > total || (!retry && next == page)) return;
    _transform.value = Matrix4.identity();
    setState(() {
      page = next;
      if (retry) _cache.remove(next);
      _pending = _fetch(next);
    });
  }

  void _zoom(double factor) {
    final size = _surface.currentContext?.size;
    if (size == null) return;
    final center = size.center(Offset.zero);
    final anchor = _transform.toScene(center);
    final scale =
        (_transform.value.getMaxScaleOnAxis() * factor).clamp(1.0, 6.0);
    final left =
        (center.dx - anchor.dx * scale).clamp(size.width * (1 - scale), 0.0);
    final top =
        (center.dy - anchor.dy * scale).clamp(size.height * (1 - scale), 0.0);
    _transform.value = Matrix4.identity()
      ..translateByDouble(left, top, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  Future<void> _choosePage() async {
    String value = '';
    String? error;
    final next = await showDialog<int>(
        context: context,
        builder: (context) => StatefulBuilder(builder: (context, change) {
              void submit() {
                final next = int.tryParse(value);
                if (next == null || next < 1 || next > total) {
                  change(() => error = 'Indique un nombre de 1 à $total.');
                  return;
                }
                Navigator.pop(context, next);
              }

              return AlertDialog(
                  scrollable: true,
                  title: const Text('Aller à la page'),
                  content: TextField(
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(5)
                      ],
                      onChanged: (v) => value = v,
                      onSubmitted: (_) => submit(),
                      decoration: InputDecoration(
                          labelText: 'Page sur $total', errorText: error)),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Annuler')),
                    FilledButton(
                        onPressed: submit, child: const Text('Afficher'))
                  ]);
            }));
    if (mounted && next != null) _show(next);
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  Widget _failure() => Center(
      child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(
                offline
                    ? Icons.broken_image_outlined
                    : Icons.cloud_off_outlined,
                size: 36),
            const SizedBox(height: 10),
            Text(
                offline
                    ? 'Page $page indisponible dans cette édition hors ligne. Essaie une autre page.'
                    : 'Page $page indisponible. Vérifie ta connexion ou essaie une autre page.',
                textAlign: TextAlign.center),
            const SizedBox(height: 14),
            FilledButton.icon(
                onPressed: () => _show(page, retry: true),
                icon: const Icon(Icons.refresh),
                label: const Text('Réessayer')),
          ])));

  Widget _image() => FutureBuilder<Uint8List?>(
      future: _pending,
      builder: (context, snapshot) {
        if (snapshot.hasError) return _failure();
        if (snapshot.connectionState != ConnectionState.done) {
          return Center(
              child: CircularProgressIndicator(
                  semanticsLabel: 'Chargement de la page $page'));
        }
        final image = snapshot.data;
        if (image == null) return _failure();
        return InteractiveViewer(
            key: _surface,
            transformationController: _transform,
            minScale: 1,
            maxScale: 6,
            child: SizedBox.expand(
                child: Image.memory(image,
                    key: ValueKey(_revision),
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                    semanticLabel:
                        '${widget.title}, page numérisée $page sur $total',
                    errorBuilder: (_, __, ___) => _failure())));
      });

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                _show(page - 1),
            const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                _show(page + 1),
            const SingleActivator(LogicalKeyboardKey.home): () => _show(1),
            const SingleActivator(LogicalKeyboardKey.end): () => _show(total),
            const SingleActivator(LogicalKeyboardKey.equal): () => _zoom(1.5),
            const SingleActivator(LogicalKeyboardKey.equal, shift: true): () =>
                _zoom(1.5),
            const SingleActivator(LogicalKeyboardKey.numpadAdd): () =>
                _zoom(1.5),
            const SingleActivator(LogicalKeyboardKey.numpadSubtract): () =>
                _zoom(1 / 1.5),
            const SingleActivator(LogicalKeyboardKey.minus): () =>
                _zoom(1 / 1.5),
            const SingleActivator(LogicalKeyboardKey.digit0): () =>
                _transform.value = Matrix4.identity(),
          },
          child: Focus(
              autofocus: true,
              child: Scaffold(
                  appBar: AppBar(
                      title: Text(widget.title,
                          maxLines: 1, overflow: TextOverflow.ellipsis)),
                  body: SafeArea(
                      bottom: false,
                      child: ColoredBox(
                          color: const Color(0xffe8ebf4),
                          child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: _image()))),
                  bottomNavigationBar: SafeArea(
                      top: false,
                      child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Row(mainAxisSize: MainAxisSize.min, children: [
                                  IconButton(
                                      tooltip: 'Page précédente',
                                      onPressed: page > 1
                                          ? () => _show(page - 1)
                                          : null,
                                      icon: const Icon(Icons.chevron_left)),
                                  Flexible(
                                      child: Semantics(
                                          liveRegion: true,
                                          child: TextButton(
                                              onPressed: _choosePage,
                                              child: Text('Page $page / $total',
                                                  semanticsLabel:
                                                      'Page $page sur $total. Aller à la page')))),
                                  IconButton(
                                      tooltip: 'Page suivante',
                                      onPressed: page < total
                                          ? () => _show(page + 1)
                                          : null,
                                      icon: const Icon(Icons.chevron_right)),
                                ]),
                                Row(mainAxisSize: MainAxisSize.min, children: [
                                  IconButton(
                                      tooltip: 'Réduire',
                                      onPressed: () => _zoom(1 / 1.5),
                                      icon: const Icon(Icons.zoom_out)),
                                  ValueListenableBuilder<Matrix4>(
                                      valueListenable: _transform,
                                      builder: (_, value, __) => TextButton(
                                          onPressed: () => _transform.value =
                                              Matrix4.identity(),
                                          child: Text(
                                              '${(100 * value.getMaxScaleOnAxis()).round()} %',
                                              semanticsLabel:
                                                  'Zoom ${(100 * value.getMaxScaleOnAxis()).round()} %. Réinitialiser le zoom'))),
                                  IconButton(
                                      tooltip: 'Agrandir',
                                      onPressed: () => _zoom(1.5),
                                      icon: const Icon(Icons.zoom_in)),
                                ])
                              ]))))));
}
