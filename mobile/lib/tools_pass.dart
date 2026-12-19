part of 'tools.dart';

const _plans = ['7 jours', '30 jours', '12 mois'];
const _prices = [500, 1500, 10000];

class _Order {
  _Order(this.plan, this.amount, this.operator, {DateTime? when})
      : date = when ?? DateTime.now().toUtc();
  String get phone => '+225 ** ** ** ** 00';
  final String plan, operator;
  final int amount;
  final DateTime date;
  String status = 'En attente';
  String get ref => 'TEST-${date.microsecondsSinceEpoch}';
  String get summary =>
      'DÉMONSTRATION • $ref\n${_date(date)} · $plan\n$operator · $phone\n$amount FCFA · $status\nAucune valeur comptable';
}

class _Pass {
  bool restored = false;
  final history = <_Order>[];
  Future<void> writing = Future.value();
  _Order? selected;
  bool discount = false;
  final log = <String>[];
  final tickets = <String>[];
}

extension _PassPages on _Panel {
  Future<void> restorePass() async {
    final p = s.pass;
    if (p.restored) return;
    try {
      final raw =
          (await SharedPreferences.getInstance()).getString(s.key('sandbox'));
      if (raw != null && !p.restored) {
        final data = jsonDecode(raw);
        for (final item in data['orders']) {
          final order = _Order(item['plan'], item['amount'], item['operator'],
              when: DateTime.parse(item['date']));
          order.status = item['status'];
          p.history.add(order);
        }
        p.log.addAll(List<String>.from(data['invites']));
        p.tickets.addAll(List<String>.from(data['tickets']));
        p.selected = p.history.firstOrNull;
      }
    } catch (_) {
      notice = 'Impossible de restaurer les données de test.';
    }
    p.restored = true;
    update();
  }

  void savePass() {
    final p = s.pass;
    final raw = jsonEncode({
      'orders': [
        for (final o in p.history)
          {
            'plan': o.plan,
            'amount': o.amount,
            'operator': o.operator,
            'date': o.date.toIso8601String(),
            'status': o.status
          }
      ],
      'invites': p.log,
      'tickets': p.tickets
    });
    p.writing = p.writing.then((_) async {
      if (!await (await SharedPreferences.getInstance())
          .setString(s.key('sandbox'), raw)) throw Exception();
    }).catchError((Object _) {
      report('Données de test en mémoire uniquement.');
    });
  }

  List<Widget> passPages() {
    final p = s.pass;
    if (!p.restored) return [text('Ouverture du bac à sable…')];
    final plan = getValue('plan', _plans.first);
    final price = _prices[_plans.indexOf(plan)];
    final amount = p.discount ? price * 9 ~/ 10 : price;
    final order = p.selected;
    final total = card([
      title('Pass $plan'),
      big('$amount FCFA'),
      text(
          'Frais fictifs 0 FCFA${p.discount ? " · remise 10 %" : ""} • sans reconduction automatique')
    ]);
    switch (id) {
      case 91:
        return [
          card([
            title('Gratuit • sans échéance'),
            text('Cours essentiels et exercices accessibles.'),
            link(51, 'Recherche locale sans quota'),
            link(151, 'Ouvrir les leçons gratuites')
          ]),
          row([link(92), link(96), link(98), link(99)])
        ];
      case 92:
        return [
          text(
              'Tarifs indicatifs. Aucun accès supplémentaire n’est activé dans la démonstration.'),
          for (int i = 0; i < 3; i++)
            card([
              title(_plans[i]),
              big('${_prices[i]} FCFA'),
              text('Frais inclus • contenu d’entraînement inchangé'),
              button('Choisir ce pass', () {
                put('plan', _plans[i]);
                go(93);
              }, primary: true)
            ])
        ];
      case 93:
        return [
          total,
          card([
            title('Opérateur de démonstration'),
            choices(
                'operator', ['Wave', 'Orange Money', 'MTN MoMo', 'Moov Money']),
            text('Compte de test fixe • aucun numéro ni code secret demandé.'),
            link(97),
            button('Simuler une commande', () {
              final provider = getValue('operator', 'Wave');
              final pending = p.history
                  .where((o) =>
                      o.plan == plan &&
                      o.amount == amount &&
                      o.operator == provider &&
                      o.status == 'En attente')
                  .firstOrNull;
              final next = pending ?? _Order(plan, amount, provider);
              if (pending == null) p.history.insert(0, next);
              p.selected = next;
              savePass();
              go(94);
            }, primary: true)
          ])
        ];
      case 94:
        if (order == null) return [text('Aucune commande de test.'), link(92)];
        return [
          card([
            title(order.status),
            text(order.ref),
            text('${order.amount} FCFA · ${order.plan}'),
            if (order.status == 'En attente') ...[
              text('Choisissez un événement fictif du prestataire.'),
              row([
                for (final status in ['Confirmé', 'Échoué', 'Expiré'])
                  button(status, () {
                    if (order.status == 'En attente') {
                      order.status = status;
                      savePass();
                      update();
                    }
                  })
              ])
            ] else if (order.status == 'Confirmé')
              link(95)
            else
              link(93, 'Réessayer'),
            link(96)
          ])
        ];
      case 95:
        if (order == null || order.status != 'Confirmé')
          return [text('Aucun reçu confirmé pour cette sélection.'), link(96)];
        return [
          card([
            title('Justificatif fictif'),
            SelectableText(order.summary),
            button('Copier le justificatif', () => copy(order.summary)),
            link(100)
          ])
        ];
      case 96:
        final filter = getValue('orderStatus', 'Tous');
        final matches = p.history.where((e) =>
            (filter == 'Tous' || filter == e.status) &&
            (getValue('orderWindow', 'Tout') == 'Tout' ||
                _date(e.date) == _date(DateTime.now().toUtc())));
        return [
          choices('orderStatus',
              ['Tous', 'En attente', 'Confirmé', 'Échoué', 'Expiré']),
          choices('orderWindow', ['Tout', 'Aujourd’hui']),
          if (matches.isEmpty) text('Aucune transaction correspondante.'),
          for (final item in matches)
            card([
              title('${item.amount} FCFA · ${item.status}'),
              text('${item.ref} · ${_date(item.date)}'),
              row([
                button('Détails', () {
                  p.selected = item;
                  go(item.status == 'Confirmé' ? 95 : 94);
                }),
                button('Signaler', () {
                  p.selected = item;
                  go(100);
                })
              ])
            ]),
          link(92)
        ];
      case 97:
        return [
          total,
          card([
            text(
                'Code école de test MISSION10 • remise de 10 % non cumulable.'),
            input('coupon', 'Code promotionnel'),
            button('Appliquer', () {
              if (getValue('coupon').trim().toUpperCase() != 'MISSION10') {
                report('Code invalide ou expiré. Prix inchangé.');
                return;
              }
              p.discount = true;
              report('Remise de 10 % appliquée.');
            }),
            if (p.discount)
              button('Retirer', () {
                p.discount = false;
                report('Remise retirée.');
              }),
            link(93)
          ])
        ];
      case 98:
        const code = 'ECOLE-01';
        return [
          card([
            title('Invitation locale'),
            big(code),
            text('Test avec ECOLE-02. Aucun crédit réel.'),
            button('Copier le code', () => copy(code)),
            input('invite', 'Code reçu'),
            button('Vérifier', () {
              final invite = getValue('invite').trim().toUpperCase();
              if (invite == code) {
                report('Auto-parrainage interdit.');
                return;
              }
              if (invite != 'ECOLE-02' || p.log.contains(invite)) {
                report('Code invalide ou déjà utilisé.');
                return;
              }
              p.log.add(invite);
              savePass();
              report('Invitation de démonstration acceptée.');
            }),
            for (final item in p.log) text('Utilisé · $item')
          ])
        ];
      case 99:
        final today = DateTime.now().toUtc();
        final until = plan == '12 mois'
            ? DateTime.utc(today.year + 1, today.month, today.day)
            : today.add(Duration(days: plan == '7 jours' ? 7 : 30));
        return [
          choices('plan', _plans),
          total,
          card([
            text('Échéance indicative · ${_date(until)}'),
            row([link(93, 'Continuer'), link(91, 'Renoncer')])
          ])
        ];
      default:
        return [
          card([
            title('Assistance de démonstration'),
            text(order?.ref ?? 'Sans transaction liée'),
            choices('category', ['Facturation', 'Offre', 'Autre']),
            input('support', 'Message fictif', lines: 3),
            input('evidence', 'Description de la preuve fictive'),
            button('Créer un ticket local', () {
              if (getValue('support').trim().isEmpty) {
                report('Ajoutez un message.');
                return;
              }
              p.tickets.insert(0,
                  'T-${p.tickets.length + 1} • ${order?.ref ?? "Offre"} • ${getValue("category", "Facturation")} · ${getValue("support")} · ${getValue("evidence")}');
              savePass();
              put('support', '');
              put('evidence', '');
            }, primary: true),
            for (final ticket in p.tickets) text('$ticket · non transmis')
          ])
        ];
    }
  }
}
