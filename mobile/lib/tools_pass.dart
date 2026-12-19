part of 'tools.dart';

const _plans = ['7 jours', '30 jours', '12 mois'];
const _prices = [500, 1500, 10000];

class _Order {
  _Order(this.plan, this.amount, this.operator, this.phone);
  final String plan, operator, phone;
  final int amount;
  final DateTime date = DateTime.now().toUtc();
  String status = 'En attente';
  String get ref => 'TEST-${date.microsecondsSinceEpoch}';
  String get summary =>
      'DÉMONSTRATION • $ref\n${_date(date)} · $plan\n$operator · $phone\n$amount FCFA · $status\nAucune valeur comptable';
}

class _Pass {
  final history = <_Order>[];
  _Order? selected;
  bool discount = false;
  final log = <String>[];
  final tickets = <String>[];
}

extension _PassPages on _Panel {
  List<Widget> passPages() {
    final p = s.pass;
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
            text('${s.tutor.quota} questions locales restantes sur 5.'),
            progress(s.tutor.quota / 5),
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
              text('Frais inclus · cours et exercices · quota IA à définir'),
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
            input('mockNumber', 'Numéro fictif (+225)', initial: '0000000000'),
            text(
                'Utilisez les dix zéros de test. Aucun numéro réel ni code secret.'),
            link(97),
            button('Simuler une commande', () {
              final phone = getValue('mockNumber', '0000000000').trim();
              if (phone != '0000000000') {
                report('Utilisez uniquement 0000000000.');
                return;
              }
              final next = _Order(plan, amount, getValue('operator', 'Wave'),
                  '+225 ** ** ** ** 00');
              p.history.insert(0, next);
              p.selected = next;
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
              put('support', '');
              put('evidence', '');
            }, primary: true),
            for (final ticket in p.tickets) text('$ticket · non transmis')
          ])
        ];
    }
  }
}
