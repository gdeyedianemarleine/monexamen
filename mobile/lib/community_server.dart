part of 'community.dart';

typedef _Doc = Map<String, dynamic>;

/// A page-scoped session. It is discarded on disconnect or route disposal.
/// Only explicit imports into the studio become local data.
class _ServerPanel extends StatefulWidget {
  final _Doc? draft;
  final String? course;
  final bool review;
  final void Function(_Doc row)? onImport;
  final void Function(String message) onSuccess;
  const _ServerPanel(
      {required this.onSuccess,
      this.draft,
      this.course,
      this.review = false,
      this.onImport});
  @override
  State<_ServerPanel> createState() => _ServerPanelState();
}

class _ServerPanelState extends State<_ServerPanel>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  final api = LessonGateway(Uri.parse(endpoint));
  final keyInput = TextEditingController();
  String sessionKey = '', role = '', status = 'Non connecté';
  bool busy = false;
  List<_Doc> lessons = [];
  static const states = {
    'draft': 'Brouillon',
    'published': 'Publié',
    'pending': 'En relecture'
  };
  @override
  void dispose() {
    keyInput.dispose();
    sessionKey = '';
    lessons.clear();
    super.dispose();
  }

  void disconnect() {
    sessionKey = '';
    keyInput.clear();
    role = '';
    lessons = [];
    status = 'Non connecté';
  }

  Future<void> run(Future<void> Function() job) async {
    if (busy) return;
    setState(() {
      busy = true;
      status = 'Connexion au serveur…';
    });
    try {
      await job();
    } on LessonFailure catch (e) {
      if (!mounted) return;
      if (e.status == 401 || e.status == 0) disconnect();
      status = e.message;
    } catch (_) {
      if (!mounted) return;
      disconnect();
      status = 'Connexion indisponible. Le brouillon local reste accessible.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> connect() => run(() async {
        final secret = sessionKey.isEmpty ? keyInput.text.trim() : sessionKey;
        keyInput.clear();
        final data = await api.request(secret);
        if (!mounted) return;
        if (!['author', 'reviewer'].contains(data['role']))
          throw const FormatException();
        role = data['role'];
        sessionKey = secret;
        lessons = List<_Doc>.from(data['lessons']);
        status = 'Catalogue à jour · ${lessons.length} version(s)';
      });

  Future<void> send(String action, _Doc row, {String note = ''}) =>
      run(() async {
        final result = await api.change(sessionKey, action, row, note: note);
        if (!mounted) return;
        lessons.removeWhere((r) =>
            r['id'] == result['id'] && r['version'] == result['version']);
        lessons.insert(0, result);
        if (widget.course != null) {
          _demo.values['remote/${widget.course}'] = jsonEncode({
            'id': result['id'],
            'revision': result['revision'],
            'state': result['state'],
            'endpoint': endpoint,
          });
        }
        status = '${states[result["state"]]} · V${result["version"]} · serveur';
        widget.onSuccess(status);
      });

  Future<void> decide(_Doc row, bool publish) async {
    String opinion = '';
    final ok = await missionDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text(publish
                  ? 'Publier pour tous les élèves ?'
                  : 'Renvoyer à l’auteur ?'),
              content: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(row['content']['title']),
                TextField(
                    maxLength: 500,
                    decoration: InputDecoration(
                        labelText:
                            publish ? 'Avis facultatif' : 'Motif obligatoire'),
                    onChanged: (v) => opinion = v.trim()),
              ])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Annuler')),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Confirmer')),
              ],
            ));
    if (!mounted || ok != true) return;
    if (!publish && opinion.isEmpty) {
      setState(() => status = 'Saisissez un motif.');
      return;
    }
    await send(publish ? 'publish' : 'return', row, note: opinion);
  }

  Future<void> preview(_Doc row) async {
    final store = await SharedPreferences.getInstance();
    if (!mounted) return;
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => Lesson(
                row: {...row, 'id': 'preview-${row["id"]}-${row["revision"]}'},
                store: store)));
  }

  Widget version(_Doc row) {
    final _Doc doc = row['content'];
    final versions = lessons.where((r) => r['id'] == row['id']);
    final previous =
        versions.where((r) => r['version'] == row['version'] - 1).firstOrNull;
    final canEdit = role == 'author' &&
        row['state'] != 'pending' &&
        versions.every((r) => r['revision'] <= row['revision']);
    return ExpansionTile(
      key: ValueKey('${row["id"]}-${row["revision"]}'),
      title: Text(doc['title'].isEmpty ? 'Sans titre' : doc['title']),
      subtitle: Text(
          '${states[row["state"]]} · V${row["version"]} · ${doc["subject"]}'),
      children: [
        Text('${doc["level"]} · ${doc["skill"]}\nSource · ${doc["source"]}'),
        if ((row['note'] ?? '').isNotEmpty) Text('Avis · ${row["note"]}'),
        if ((doc['blocks'] as List).isNotEmpty)
          OutlinedButton(
              onPressed: () => preview(row),
              child: const Text('Lire comme élève')),
        if (previous != null)
          ExpansionTile(
              title:
                  const Text('Modifications depuis la publication précédente'),
              children: [
                for (final k in doc.keys)
                  if (jsonEncode(doc[k]) != jsonEncode(previous['content'][k]))
                    ListTile(
                        title: Text(k),
                        subtitle: SelectableText(
                            'Avant · ${jsonEncode(previous["content"][k])}\nAprès · ${jsonEncode(doc[k])}')),
              ]),
        if (canEdit && widget.onImport != null)
          FilledButton(
              onPressed: () => widget.onImport!(row),
              child: const Text('Créer une copie de travail locale')),
        if (role == 'reviewer' && row['state'] == 'pending')
          Wrap(spacing: 6, children: [
            FilledButton(
                onPressed: () => decide(row, true),
                child: const Text('Publier')),
            OutlinedButton(
                onPressed: () => decide(row, false),
                child: const Text('Renvoyer')),
          ]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final binding = _demo.values['remote/${widget.course}'];
    final _Doc meta = binding == null ? {} : jsonDecode(binding);
    final rows =
        widget.review ? lessons.where((r) => r['state'] == 'pending') : lessons;
    final linked = lessons.where((r) => r['id'] == meta['id']).firstOrNull;
    final conflict = binding != null &&
        (meta['endpoint'] != endpoint ||
            linked == null ||
            linked['revision'] != meta['revision']);
    final row = {...meta, 'content': widget.draft};
    return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Serveur pédagogique',
                style: Theme.of(context).textTheme.titleMedium),
            Text(api.uri.host),
            Semantics(liveRegion: true, child: Text(status)),
            const SizedBox(height: 10),
            if (busy)
              const LinearProgressIndicator()
            else if (sessionKey.isEmpty) ...[
              TextField(
                  key: const ValueKey('community-key'),
                  controller: keyInput,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                      labelText: widget.review
                          ? 'Clé de relecture'
                          : 'Clé auteur ou relecteur',
                      border: const OutlineInputBorder())),
              FilledButton(
                  onPressed: connect, child: const Text('Se connecter')),
            ] else ...[
              Text(role == 'author' ? 'Auteur' : 'Relecteur'),
              Wrap(spacing: 8, children: [
                TextButton(onPressed: connect, child: const Text('Actualiser')),
                TextButton(
                    onPressed: () => setState(disconnect),
                    child: const Text('Déconnexion')),
              ]),
              if (widget.draft != null) ...[
                if (role != 'author')
                  const Text(
                      'La clé auteur est nécessaire pour modifier le cours.')
                else if (conflict)
                  const Text(
                      'Version différente ou supprimée. Réimportez le dernier état depuis Mes cours. Votre travail local reste intact.')
                else if (meta['state'] == 'pending')
                  const Text('En attente de relecture.')
                else ...[
                  FilledButton(
                      onPressed: () => send('save', row),
                      child: const Text('Enregistrer sur le serveur')),
                  OutlinedButton(
                      onPressed: () => send('submit', row),
                      child: const Text('Soumettre pour relecture')),
                ],
              ] else ...[
                if (widget.review && role != 'reviewer')
                  const Text(
                      'La clé de relecture est nécessaire pour prendre une décision.'),
                if (rows.isEmpty)
                  Text(widget.review
                      ? 'Aucune version en attente.'
                      : 'Aucun cours.'),
                for (final r in rows) version(r),
              ],
            ],
          ]),
        ));
  }
}
