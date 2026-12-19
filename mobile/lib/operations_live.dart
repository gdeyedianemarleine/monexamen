import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'account.dart';
import 'api_config.dart';
import 'catalog.dart';
import 'community_api.dart';
import 'design.dart';
import 'series.dart';

const operationsRoutes = {
  132,
  133,
  134,
  135,
  137,
  138,
  139,
  140,
  141,
  142,
  143,
  144,
  145,
  146,
  148,
  149,
  150
};
typedef _Json = Map<String, dynamic>;

class OperationsLive extends StatefulWidget {
  const OperationsLive(this.id, {super.key});
  final int id;
  @override
  State<OperationsLive> createState() => _OperationsState();
}

class _OperationsState extends State<OperationsLive>
    with WidgetsBindingObserver {
  final secret = TextEditingController();
  final input = TextEditingController();
  final value = TextEditingController();
  _Json? data;
  String key = '', error = '';
  int generation = 0;
  int get id => widget.id;
  bool busy = false;
  bool get review => id == 135;
  bool get support => id == 140;
  String get role => review
      ? 'de relecture'
      : support
          ? 'd’assistance'
          : 'd’administration';
  LessonGateway get gateway => LessonGateway(Uri.parse(endpoint).resolve(review
      ? 'lessons'
      : support
          ? 'support'
          : 'operations'));
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    account.addListener(lock);
  }

  void lock() {
    generation++;
    secret.clear();
    input.clear();
    value.clear();
    if (mounted)
      setState(() {
        data = null;
        key = error = '';
        busy = false;
      });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed &&
        state != AppLifecycleState.inactive) lock();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    account.removeListener(lock);
    secret.dispose();
    input.dispose();
    value.dispose();
    super.dispose();
  }

  Future<void> load([_Json? body]) async {
    if (busy) return;
    final stamp = ++generation;
    final token = key.isEmpty ? secret.text.trim() : key;
    secret.clear();
    setState(() {
      busy = true;
      error = '';
    });
    try {
      if (body != null && (review || support))
        await gateway.request(token, body);
      if (!mounted || stamp != generation) return;
      final result = await gateway.request(
          token,
          review
              ? null
              : support
                  ? {'action': 'queue'}
                  : body ?? {'action': 'get'});
      if (review && result['role'] != 'reviewer')
        throw const LessonFailure(403, 'Clé de relecture requise.');
      if (!mounted || stamp != generation) return;
      setState(() {
        key = token;
        data = result;
        busy = false;
        input.clear();
        value.clear();
        if (id == 142 || id == 143)
          input.text = result['policy'][id == 142 ? 'territory' : 'reference'];
      });
    } catch (e) {
      if (!mounted || stamp != generation) return;
      setState(() {
        busy = false;
        error = e is LessonFailure ? e.message : 'Service indisponible.';
      });
    }
  }

  Future<void> confirm(String question, _Json payload) async {
    final stamp = generation;
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(title: Text(question), actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Annuler')),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Confirmer'))
            ]));
    if (ok == true && mounted && stamp == generation) await load(payload);
  }

  Widget line(String title, Object? v) => Card(
      child: ListTile(
          title: Text(title), subtitle: SelectableText(v?.toString() ?? '—')));
  Widget action(String name, VoidCallback fn) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child:
          FilledButton.tonal(onPressed: busy ? null : fn, child: Text(name)));
  Widget field(String name, TextEditingController c, {int lines = 1}) =>
      Padding(
          padding: const EdgeInsets.only(top: 12),
          child: TextField(
              controller: c,
              maxLines: lines,
              maxLength: lines > 1 ? 1500 : 120,
              decoration: InputDecoration(labelText: name)));
  List<Widget> content(_Json d) {
    if (review) {
      final pending =
          (d['lessons'] as List).where((r) => r['state'] == 'pending');
      return [
        const Text(
            'La publication éditoriale reste soumise au registre de diffusion.'),
        line('À relire', pending.length),
        for (final row in pending)
          ExpansionTile(title: Text(row['content']['title']), children: [
            for (final b in row['content']['blocks'])
              line(b['type'], jsonEncode(b['data'])),
            action(
                'Publier la version',
                () => confirm('Publier cette leçon ?', {
                      'action': 'publish',
                      'id': row['id'],
                      'revision': row['revision'],
                      'content': row['content'],
                      'note': 'Relecture MISSION'
                    }))
          ])
      ];
    }
    if (support)
      return [
        line('Tickets sur cette page', d['tickets'].length),
        for (final t in d['tickets'])
          ExpansionTile(title: Text(t['subject']), children: [
            line('Demande', t['message']),
            if (t['status'] == 'open')
              _Reply(
                  onReply: (text) => confirm('Répondre et clôturer ?',
                      {'action': 'reply', 'id': t['id'], 'reply': text}))
            else
              line('Réponse', t['reply'])
          ]),
        if (d['more'] == true)
          const Text('Autres tickets disponibles dans la console Web.')
      ];
    final policy = d['policy'] as _Json;
    void save(_Json updated) => confirm('Enregistrer cette configuration ?',
        {'action': 'configure', 'revision': d['revision'], 'policy': updated});
    switch (id) {
      case 132:
      case 148:
        return [
          line('Comptes', d['accounts']),
          const Text(
              '100 derniers comptes actifs. La révocation coupe toutes les sessions du compte.'),
          for (final r in d['sessions'])
            Card(
                child: ListTile(
                    title: Text(r['id']),
                    subtitle:
                        Text('Sessions actives • ' + r['sessions'].toString()),
                    trailing: IconButton(
                        tooltip: 'Révoquer les sessions',
                        icon: const Icon(Icons.logout),
                        onPressed: () => confirm(
                            'Révoquer toutes les sessions de ce compte ?',
                            {'action': 'revoke', 'id': r['id']}))))
        ];
      case 133:
        return [
          for (final r in d['roles']) line(r['role'], r['n']),
          const Text(
              'Les responsables attribuent les accès par invitation depuis leur classe.')
        ];
      case 134:
        return [
          for (final s in d['services'])
            line(
                s,
                const {
                  'AUTHOR': 'Soumettre les cours',
                  'REVIEWER': 'Relire, publier et renvoyer',
                  'SUPPORT': 'Traiter les tickets',
                  'ADMIN': 'Modérer, superviser et configurer'
                }[s])
        ];
      case 137:
        return [
          line('Guichet configuré', d['checkout'] ? 'Oui' : 'Non'),
          for (final r in d['orders'])
            line(r['status'],
                [r['n'], 'opérations •', r['amount'], 'FCFA'].join(' ')),
          if (d['orders'].isEmpty) const Text('Aucune commande.'),
          const Text(
              'Rapprocher ces totaux avec le relevé du marchand. Les paiements en attente ne sont pas des recettes.')
        ];
      case 138:
        return [
          const Text('50 dernières commandes'),
          if (d['ledger'].isEmpty) const Text('Aucune transaction.'),
          for (final r in d['ledger'])
            line(r['ref'], [r['amount'], 'FCFA •', r['status']].join(' '))
        ];
      case 139:
        return [
          const Text(
              'Campagnes de réduction actives. Les codes privés ne sont pas affichés.'),
          if (d['campaigns'].isEmpty) const Text('Aucune campagne active.'),
          for (final r in d['campaigns'])
            line(r['plan'], r['amount'].toString() + ' FCFA')
        ];
      case 141:
        return [
          line('Territoire', policy['territory']),
          line('Comptes', d['accounts']),
          line('Classes', d['classes']),
          line('Sujets confiés', d['tasks']),
          line('Cours publics', d['lessons']),
          line('En relecture', d['pending']),
          line('Tickets ouverts', d['tickets'])
        ];
      case 142:
      case 143:
        return [
          const Text(
              'Libellés du rapport de pilotage. Les contenus et droits de diffusion ne sont pas modifiés.'),
          field(id == 142 ? 'Territoire' : 'Référentiel du rapport', input),
          action(
              'Enregistrer',
              () => save({
                    ...policy,
                    (id == 142 ? 'territory' : 'reference'): input.text.trim()
                  })),
          if (id == 143)
            for (final item in (d['subjects'] as Map).entries)
              line(item.key, item.value)
        ];
      case 144:
        return [
          for (final label in ['BEPC', ...bacSeries.map((s) => 'BAC ' + s)])
            line(
                label,
                ((d['series'] as List)
                                .where((r) =>
                                    [r['exam'], r['series']].join(' ').trim() ==
                                    label)
                                .firstOrNull?['n'] ??
                            0)
                        .toString() +
                    ' profils')
        ];
      case 145:
        return [
          const Text(
              'Coefficients de travail du rapport local, sans incidence sur les notes officielles.'),
          field('Matière et série', input),
          field('Coefficient de 1 à 100', value),
          action(
              'Enregistrer',
              () => save({
                    ...policy,
                    'weights': {
                      ...policy['weights'],
                      input.text.trim(): int.tryParse(value.text)
                    }
                  })),
          for (final w in (policy['weights'] as Map).entries)
            line(w.key, w.value)
        ];
      case 146:
        return [
          line('Fournisseur', d['provider']),
          line('Appels distants autorisés', d['generation'] ? 'Oui' : 'Non'),
          const Text(
              'Les clés et l’activation du modèle sont gérées uniquement dans les variables serveur.')
        ];
      case 149:
        return [
          const Text(
              'Sauvegarde de configuration uniquement • 20 dernières versions. Les comptes et les copies restent dans la base.'),
          action('Copier la configuration', () async {
            await Clipboard.setData(ClipboardData(text: jsonEncode(policy)));
            if (mounted) missionToast(context, 'Configuration copiée');
          }),
          for (final v in d['versions'])
            ExpansionTile(
                title: Text('Version ' + v['revision'].toString()),
                children: [
                  line('Configuration', jsonEncode(v['data'])),
                  if (v['revision'] != d['revision'])
                    action('Restaurer', () => save(v['data']))
                ])
        ];
      default:
        return [
          line('Serveur de données', d['db']),
          line(
              'Dernière réponse UTC',
              DateTime.fromMillisecondsSinceEpoch(d['time'] * 1000,
                  isUtc: true)),
          line('Cours diffusés', d['lessons']),
          line('Référentiel', policy['reference']),
          line('Révision de configuration', d['revision'])
        ];
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(titles[id - 1]), actions: [
        if (data != null)
          IconButton(
              onPressed: busy ? null : () => load(),
              icon: const Icon(Icons.refresh),
              tooltip: 'Actualiser'),
        if (data != null)
          IconButton(
              onPressed: lock,
              icon: const Icon(Icons.lock_outline),
              tooltip: 'Verrouiller')
      ]),
      body: Center(
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 740),
              child: ListView(padding: const EdgeInsets.all(20), children: [
                if (busy) const LinearProgressIndicator(),
                if (error.isNotEmpty)
                  Text(error,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                if (data == null) ...[
                  const Icon(Icons.verified_user_outlined,
                      size: 48, color: iris),
                  const SizedBox(height: 20),
                  TextField(
                      controller: secret,
                      obscureText: true,
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration: InputDecoration(labelText: 'Clé ' + role)),
                  action('Ouvrir cet espace', () => load()),
                  const Text(
                      'Accès réservé. La clé reste en mémoire pendant la consultation.')
                ] else
                  ...content(data!)
              ]))));
}

class _Reply extends StatefulWidget {
  const _Reply({required this.onReply});
  final ValueChanged<String> onReply;
  @override
  State<_Reply> createState() => _ReplyState();
}

class _ReplyState extends State<_Reply> {
  String text = '';
  @override
  Widget build(BuildContext context) => Column(children: [
        TextField(
            maxLength: 1400,
            onChanged: (v) => text = v,
            decoration: const InputDecoration(labelText: 'Réponse')),
        TextButton(
            onPressed: () {
              if (text.trim().isNotEmpty) widget.onReply(text.trim());
            },
            child: const Text('Envoyer la réponse'))
      ]);
}
