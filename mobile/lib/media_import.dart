import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'media_import_model.dart';
import 'media_import_stub.dart'
    if (dart.library.js_interop) 'media_import_web.dart' as browser;

/// The original preview never enters SharedPreferences or an API request.
class PhotoDraft {
  LocalPhoto? image;
  Uint8List? preview;
  RangeValues x = const RangeValues(0, 1), y = const RangeValues(0, 1);
  int turns = 0;
  void replace(LocalPhoto? value) {
    image = value;
    turns = 0;
    reset();
  }

  void reset() {
    x = y = const RangeValues(0, 1);
    update();
  }

  void update() {
    if (preview != null) MemoryImage(preview!).evict();
    preview = image?.render(turns, x.start, y.start, x.end, y.end);
  }
}

class MediaImport extends StatefulWidget {
  const MediaImport({super.key, this.photo, required this.accept});
  final PhotoDraft? photo;
  final ValueChanged<String> accept;
  @override
  State<MediaImport> createState() => _ImportState();
}

class _ImportState extends State<MediaImport> {
  bool busy = false;
  String? notice;
  String? pending;
  Future<void> request(Future<void> Function() run) async {
    if (busy) return;
    setState(() {
      busy = true;
      notice = null;
      pending = null;
    });
    try {
      await run();
    } on FormatException catch (e) {
      notice = e.message;
    } catch (_) {
      notice = 'Lecture impossible. Réessaie ou saisis le texte au clavier.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    final bytes = widget.photo?.preview;
    if (bytes != null) MemoryImage(bytes).evict();
    super.dispose();
  }

  Widget range(PhotoDraft d, bool horizontal) {
    final value = horizontal ? d.x : d.y;
    final label = horizontal ? 'Largeur' : 'Hauteur';
    return Column(children: [
      Text(
          '$label · ${(value.start * 100).round()} à ${(value.end * 100).round()} %'),
      RangeSlider(
          values: value,
          divisions: 50,
          onChanged: busy
              ? null
              : (v) {
                  if (v.end - v.start < .05) return;
                  setState(() {
                    pending = null;
                    if (horizontal) {
                      d.x = v;
                    } else {
                      d.y = v;
                    }
                  });
                },
          onChangeEnd: (_) => setState(d.update))
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.photo;
    if (!browser.canPick)
      return Text(d == null
          ? 'Import de fichier disponible sur le Web. Colle ton texte ci-dessous.'
          : 'Import de photo disponible sur le Web. Recopie ton énoncé ci-dessous.');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (d == null) ...[
        const Text(
            'Fichier .txt en UTF-8 · 64 Kio maximum. Lecture locale sans envoi.'),
        OutlinedButton.icon(
            icon: const Icon(Icons.text_snippet_outlined),
            label: const Text('Choisir un fichier texte'),
            onPressed: busy
                ? null
                : () => request(() async {
                      pending = await browser.pickText();
                    }))
      ] else ...[
        const Text(
            'JPEG, PNG ou WebP · 8 Mio maximum. La photo reste dans cette session. L’application ne l’envoie pas au serveur.'),
        OutlinedButton.icon(
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: const Text('Choisir une photo'),
            onPressed: busy
                ? null
                : () => request(() async {
                      final file = await browser.pickPhoto();
                      if (mounted && file != null) d.replace(file);
                    })),
        if (d.preview != null) ...[
          ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: Image.memory(d.preview!,
                  fit: BoxFit.contain,
                  semanticLabel: 'Aperçu du recadrage',
                  gaplessPlayback: true)),
          Wrap(spacing: 8, children: [
            TextButton.icon(
                icon: const Icon(Icons.rotate_right),
                label: const Text('Tourner'),
                onPressed: busy
                    ? null
                    : () => setState(() {
                          d.turns = (d.turns + 1) % 4;
                          pending = null;
                          d.reset();
                        })),
            TextButton.icon(
                icon: const Icon(Icons.delete_outline),
                label: const Text('Retirer la photo'),
                onPressed: busy
                    ? null
                    : () => setState(() {
                          pending = null;
                          notice = null;
                          d.replace(null);
                        }))
          ]),
          ExpansionTile(title: const Text('Recadrer'), children: [
            range(d, true),
            range(d, false),
            TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                          pending = null;
                          d.reset();
                        }),
                child: const Text('Rétablir le cadre'))
          ]),
          if (browser.canDetect)
            FilledButton.tonal(
                onPressed: busy
                    ? null
                    : () => request(() async {
                          final found = await d.image!.detect();
                          if (found.isEmpty) {
                            notice =
                                'Aucun texte reconnu. Recopie le passage utile.';
                          } else {
                            pending = found;
                          }
                        }),
                child: const Text('Lire le texte avec le navigateur'))
          else
            const Text(
                'Reconnaissance de texte indisponible sur ce navigateur. Recopie le passage utile au clavier.')
        ]
      ],
      if (busy) const LinearProgressIndicator(),
      if (notice != null) Semantics(liveRegion: true, child: Text(notice!)),
      if (pending != null) ...[
        const Text(
            'Vérifie ce contenu avant de remplacer le texte du formulaire.'),
        ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 180),
            child: SingleChildScrollView(child: SelectableText(pending!))),
        FilledButton(
            onPressed: () {
              widget.accept(pending!);
              setState(() => pending = null);
            },
            child: const Text('Utiliser ce texte')),
        TextButton(
            onPressed: () => setState(() => pending = null),
            child: const Text('Ignorer'))
      ]
    ]);
  }
}
