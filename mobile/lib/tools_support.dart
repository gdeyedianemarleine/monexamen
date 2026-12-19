part of 'tools.dart';

/// Keep unsent text out of SharedPreferences and the demonstration session.
class _SupportPanel extends StatefulWidget {
  const _SupportPanel({required this.panel});
  final _Panel panel;
  @override
  State<_SupportPanel> createState() => _SupportPanelState();
}

class _SupportTicket {
  _SupportTicket(Map<String, dynamic> data)
      : id = data['id'] as String,
        subject = data['subject'] as String,
        message = data['message'] as String,
        reply = data['reply'] as String,
        status = data['status'] as String,
        updated = DateTime.parse(data['updatedAt'] as String).toUtc() {
    if (id.isEmpty ||
        subject.isEmpty ||
        message.isEmpty ||
        !const ['open', 'closed'].contains(status)) {
      throw const FormatException();
    }
  }
  final String id, subject, message, reply, status;
  final DateTime updated;
}

class _SupportPanelState extends State<_SupportPanel> {
  final owner = account.id;
  final subject = TextEditingController();
  final message = TextEditingController();
  List<_SupportTicket>? tickets;
  bool busy = false, more = false;
  String? confirmDelete;
  String notice = '';
  bool error = false, needsLogin = false;

  @override
  void initState() {
    super.initState();
    if (owner != null) _request('list');
  }

  @override
  void dispose() {
    subject.dispose();
    message.dispose();
    super.dispose();
  }

  Future<void> _request(String action, {String? id}) async {
    if (busy || owner == null || account.id != owner) return;
    final title = subject.text.trim(), body = message.text.trim();
    if (action == 'create' &&
        (title.isEmpty ||
            title.runes.length > 100 ||
            body.isEmpty ||
            body.runes.length > 2000)) {
      setState(() {
        error = true;
        notice =
            'Indique un sujet de 1 à 100 caractères et un message de 1 à 2 000 caractères.';
      });
      return;
    }
    setState(() {
      busy = true;
      error = false;
      needsLogin = false;
      notice = '';
      confirmDelete = null;
    });
    try {
      final response = await account.support(body: {
        'action': action,
        if (action == 'create') ...{'subject': title, 'message': body},
        if (action == 'delete') 'id': id,
      });
      if (!mounted || owner != account.id) return;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        error = true;
        needsLogin = response.statusCode == 401 || response.statusCode == 403;
        if (needsLogin) {
          tickets = null;
          more = false;
        }
        notice = switch (response.statusCode) {
          401 ||
          403 =>
            'Session non reconnue. Reconnecte-toi pour accéder à tes demandes.',
          409 =>
            'Limite atteinte. Tu peux garder 5 demandes ouvertes et 50 au total. Attends une réponse ou supprime une ancienne demande.',
          429 => 'Trop de requêtes. Réessaie dans quelques instants.',
          404 => 'Demande introuvable. Actualise la liste.',
          400 || 422 => 'Demande refusée. Vérifie le sujet et le message.',
          _ => 'Service indisponible. Actualise la liste avant de réessayer.',
        };
        return;
      }
      final data =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      switch (action) {
        case 'list':
          final rows = (data['tickets'] as List)
              .map((t) => _SupportTicket(t as Map<String, dynamic>))
              .toList();
          more = data['more'] == true;
          tickets = rows;
        case 'create':
          final ticket = _SupportTicket(data['ticket'] as Map<String, dynamic>);
          if (tickets == null) more = true;
          tickets = [ticket, ...?tickets];
          subject.clear();
          message.clear();
          notice = 'Demande transmise à l’assistance.';
        case 'delete':
          if (data['deleted'] != true) throw const FormatException();
          tickets?.removeWhere((t) => t.id == id);
          notice = 'Demande supprimée.';
      }
    } catch (_) {
      if (!mounted || owner != account.id) return;
      error = true;
      notice = action == 'list'
          ? 'Impossible de charger tes demandes. Vérifie ta connexion puis actualise la liste.'
          : 'Opération non confirmée. Actualise la liste avant de réessayer.';
    } finally {
      if (mounted && owner == account.id) setState(() => busy = false);
    }
  }

  Widget _ticket(_SupportTicket ticket) {
    final p = widget.panel;
    final open = ticket.status == 'open';
    return Padding(
      key: ValueKey(ticket.id),
      padding: const EdgeInsets.only(top: 10),
      child: p.card([
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          title: Text(ticket.subject),
          subtitle: Text(
              '${open ? "En attente" : "Clôturée"} · ${_date(ticket.updated)}'),
          children: [
            p.text(ticket.message),
            if (ticket.reply.isNotEmpty) ...[
              const Divider(),
              p.title('Réponse de l’assistance'),
              p.text(ticket.reply),
            ],
            const SizedBox(height: 12),
            if (confirmDelete == ticket.id) ...[
              p.text('Supprimer définitivement cette demande et sa réponse ?'),
              p.row([
                p.button('Annuler', () => setState(() => confirmDelete = null)),
                p.button('Confirmer la suppression',
                    busy ? null : () => _request('delete', id: ticket.id)),
              ]),
            ] else
              p.button(
                  'Supprimer',
                  busy
                      ? null
                      : () => setState(() => confirmDelete = ticket.id)),
          ],
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.panel;
    if (owner == null) {
      return p.card([
        p.title('Tes demandes d’assistance'),
        p.text(
            'Connecte-toi avec ton compte élève pour poser une question et suivre son traitement.'),
        p.button('Se connecter', () => p.go(3), primary: true),
        p.button('Créer un compte', () => p.go(4)),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      p.card([
        p.title('Nouvelle demande'),
        p.text(
            'Le sujet et le message seront envoyés à l’équipe d’assistance. Ne donne ni mot de passe, ni code, ni coordonnées personnelles ou bancaires.'),
        TextField(
          key: const ValueKey('supportSubject'),
          controller: subject,
          enabled: !busy,
          maxLength: 100,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
              labelText: 'Sujet', hintText: 'Ex. Accès à un cours'),
        ),
        TextField(
          key: const ValueKey('supportMessage'),
          controller: message,
          enabled: !busy,
          maxLength: 2000,
          minLines: 3,
          maxLines: 7,
          decoration: const InputDecoration(
              labelText: 'Message',
              hintText: 'Explique ce qui se passe et sur quel écran.'),
        ),
        p.button('Envoyer ma demande', busy ? null : () => _request('create'),
            primary: true),
        if (busy) const LinearProgressIndicator(),
        if (needsLogin) p.button('Se reconnecter', () => p.go(3)),
        if (notice.isNotEmpty)
          Semantics(
              liveRegion: true,
              child: Text(notice,
                  style: TextStyle(
                      color:
                          error ? Theme.of(context).colorScheme.error : null))),
      ]),
      const SizedBox(height: 16),
      p.row([
        p.title('Mes demandes'),
        p.button('Actualiser', busy ? null : () => _request('list')),
      ]),
      if (tickets?.isEmpty == true && !more)
        p.text('Aucune demande pour le moment.'),
      if (more)
        p.text(
            'Liste partielle. Actualise pour consulter les dernières demandes.'),
      for (final ticket in tickets ?? <_SupportTicket>[]) _ticket(ticket),
    ]);
  }
}
