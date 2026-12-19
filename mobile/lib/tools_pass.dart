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
  int request = 0;
  PassSnapshot? live, checkout;
  String? current, failure, coupon, couponPlan;
  int? couponAmount;
  String draft = "";
}

extension _PassPages on _Panel {
  Future<void> restorePass() async {
    if (!passDemo) return loadBilling();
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
    });
    p.writing = p.writing.then((_) async {
      if (!await (await SharedPreferences.getInstance())
          .setString(s.key('sandbox'), raw)) throw Exception();
    }).catchError((Object _) {
      report('Données de test en mémoire uniquement.');
    });
  }

  List<Widget> passPages() {
    if (!passDemo) return livePages();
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
        return [link(100)];
    }
  }

  Future<void> loadBilling({String? plan, String? verify}) async {
    final p = s.pass;
    if (account.id == null || s.owner != account.id || passDemo) return;
    if (p.live == null && (plan != null || verify != null)) return;
    final stamp = ++p.request;
    p.live = null;
    p.failure = null;
    update();
    try {
      final result = await PassSnapshot.request(
          plan: plan,
          verify: verify,
          coupon: plan != null && plan == p.couponPlan ? p.coupon : null,
          couponAmount:
              plan != null && plan == p.couponPlan ? p.couponAmount : null);
      if (!mounted || stamp != p.request || s.owner != account.id) return;
      p.live = result;
      if (result.checkoutRef != null) {
        p.current = result.checkoutRef;
        p.checkout = result;
      }
      if (!result.enabled ||
          !result.orders.any((order) =>
              order.ref == p.checkout?.checkoutRef &&
              order.status == 'PENDING')) {
        p.checkout = null;
      }
      update();
      if (plan != null) go(94);
    } catch (error) {
      if (!mounted || stamp != p.request || s.owner != account.id) return;
      p.failure = switch (error) {
        BillingFailure(status: 401 || 403) =>
          'Session expirée. Reconnectez-vous.',
        BillingFailure(status: 503) =>
          'Vérification momentanément indisponible.',
        _ => 'Impossible de confirmer le statut auprès du serveur.',
      };
      if (plan != null || verify != null) {
        p.failure =
            '${p.failure} Consultez vos transactions avant toute nouvelle tentative.';
      }
      update();
    }
  }

  List<Widget> livePages() {
    final p = s.pass;
    if (account.id == null) {
      return [
        card([
          title('Retrouvez votre pass'),
          text('Connectez-vous pour consulter vos droits et vos transactions.'),
          link(3, 'Se connecter'),
          link(151, 'Cours gratuits'),
        ])
      ];
    }
    final state = p.live;
    if (state == null) {
      return [
        if (p.failure == null)
          text('Consultation du statut…')
        else
          card([
            text(p.failure!),
            button('Actualiser', () => loadBilling()),
            link(3, 'Se reconnecter'),
            link(96),
          ]),
      ];
    }
    final order = p.current == null
        ? state.orders.firstOrNull
        : state.orders.where((v) => v.ref == p.current).firstOrNull;
    final plan = getValue('livePlan', passRates.keys.first);
    final rights = card([
      title(state.active ? 'Pass actif' : 'Aucun pass actif'),
      if (state.active)
        text(
            'Échéance · ${_date(state.expires)} à ${state.expires.toIso8601String().substring(11, 16)} UTC'),
      button('Actualiser', () => loadBilling()),
      row([
        link(96),
        link(151, state.active ? 'Ouvrir les cours réservés' : 'Cours gratuits')
      ]),
    ]);
    final canBuy = passWeb && state.enabled;
    final details = [
      if (order != null) ...[
        title('Pass ${order.plan} · ${order.label}'),
        text('${order.amount} FCFA · ${_date(order.created)} UTC'),
        SelectableText('Référence · ${order.ref}'),
      ] else
        text('Aucune transaction sélectionnée.'),
    ];
    switch (id) {
      case 97:
        return [
          card([
            title('Vérifier un coupon'),
            TextField(
                maxLength: 32,
                decoration:
                    const InputDecoration(labelText: 'Code de campagne'),
                onChanged: (v) => p.draft = v.trim().toUpperCase()),
            button('Vérifier', () async {
              final code = p.draft;
              try {
                final res = await account
                    .billing(body: {'action': 'coupon', 'code': code});
                if (!mounted || account.id != s.owner || code != p.draft)
                  return;
                if (res.statusCode != 200) {
                  report(res.statusCode == 422
                      ? 'Code inconnu ou expiré.'
                      : 'Vérification indisponible.');
                  return;
                }
                final data = jsonDecode(utf8.decode(res.bodyBytes));
                if (!validCouponAmount(data['plan'], data['amount'])) {
                  report('Tarif du coupon invalide.');
                  return;
                }
                p.couponPlan = data['plan'];
                p.couponAmount = data['amount'];
                p.coupon = code;
                put('livePlan', data['plan']);
                update();
              } catch (_) {
                if (mounted) report('Vérification indisponible.');
              }
            }),
            if (p.couponPlan != null) ...[
              text('Pass ${p.couponPlan} · ${p.couponAmount} FCFA'),
              if (canBuy)
                link(93, 'Utiliser ce tarif')
              else
                text('Achat indisponible.')
            ],
          ])
        ];
      case 98:
        return [
          card([
            title('Inviter un camarade'),
            text(
                'Seul le lien public est partagé. Aucun identifiant personnel ni avantage financier.'),
            const SelectableText('https://monexamen.vercel.app/app/'),
            button('Copier le lien',
                () => copy('https://monexamen.vercel.app/app/'))
          ])
        ];
      case 91:
        return [
          rights,
          if (canBuy) row([link(92, 'Comparer les pass'), link(99)]),
          row([link(97), link(98)]),
          if (passWeb && !state.enabled) text('Paiement indisponible.'),
          link(100),
        ];
      case 92:
      case 93:
      case 99:
        if (!canBuy)
          return [
            rights,
            text(passWeb
                ? 'Les achats sont désactivés.'
                : 'Consultation des droits et justificatifs uniquement.'),
            link(100),
          ];
        if (id != 93)
          return [
            if (id == 99) rights,
            text(
                'Le pass ouvre les cours réservés publiés dans la bibliothèque pendant la durée choisie.'),
            text(
                'Paiement unique en francs CFA, sans renouvellement automatique.'),
            for (final item in passRates.entries)
              card([
                title('Pass ${item.key}'),
                big('${item.value} FCFA'),
                button('Choisir ce pass', () {
                  put('livePlan', item.key);
                  go(93);
                }),
              ]),
          ];
        final pending = state.orders
            .where((o) => o.plan == plan && o.status == 'PENDING')
            .firstOrNull;
        return [
          card([
            title('Pass $plan'),
            big('${p.couponPlan == plan ? p.couponAmount : passRates[plan]} FCFA'),
            if (p.couponPlan == plan)
              button('Retirer le coupon', () {
                p.coupon = null;
                p.couponPlan = null;
                update();
              }),
            text(
                'Accès aux cours réservés publiés dans la bibliothèque pour $plan, sans reconduction automatique. Règlement sur GeniusPay. Aucun numéro ni code secret à saisir dans MISSION. Le pass dépend de la confirmation du serveur.'),
            if (pending != null) ...[
              text(
                  'Une demande existe pour cette offre. Si vous avez déjà payé, vérifiez son statut avant de continuer pour éviter un double paiement.'),
              button('Consulter la demande', () {
                p.current = pending.ref;
                go(94);
              }),
            ],
            button('Préparer le paiement', () => loadBilling(plan: plan),
                primary: true),
            link(91, 'Annuler'),
          ])
        ];
      case 94:
        return [
          card([
            ...details,
            if (order?.status == 'PENDING') ...[
              text(
                  'Un retour de paiement ne confirme pas la transaction. Actualisez son statut après le règlement.'),
              if (canBuy && p.checkout?.checkoutRef == order!.ref)
                button('Payer sur GeniusPay · ${order.amount} FCFA', () {
                  try {
                    p.checkout!.openCheckout();
                  } catch (_) {
                    report(
                        'Ouverture impossible. Vérifiez les paramètres du navigateur.');
                  }
                }, primary: true),
              if (state.enabled)
                button('Vérifier le paiement',
                    () => loadBilling(verify: order!.ref))
              else
                button('Actualiser', () => loadBilling()),
            ],
            if (order?.status == 'ACCEPTED') link(95),
            if (state.active) link(151, 'Ouvrir les cours réservés'),
            row([link(91), link(96), link(100)]),
          ])
        ];
      case 95:
        if (order == null || order.status != 'ACCEPTED')
          return [text('Aucun reçu confirmé pour cette sélection.'), link(96)];
        return [
          card([
            title('Justificatif de transaction'),
            ...details,
            if (order.expires.millisecondsSinceEpoch > 0)
              text('Échéance enregistrée · ${_date(order.expires)} UTC'),
            button('Copier la référence', () => copy(order.ref)),
            if (state.active) link(151, 'Ouvrir les cours réservés'),
            row([link(96), link(100)]),
          ])
        ];
      case 96:
        final filter = getValue('liveFilter', 'Tous');
        final matches =
            state.orders.where((o) => filter == 'Tous' || filter == o.label);
        return [
          row([link(91), button('Actualiser', () => loadBilling())]),
          choices('liveFilter', ['Tous', 'En attente', 'Confirmé', 'Refusé']),
          if (matches.isEmpty) text('Aucune transaction correspondante.'),
          for (final item in matches)
            card([
              title('${item.amount} FCFA · ${item.label}'),
              text('Pass ${item.plan} · ${_date(item.created)} UTC'),
              button('Détails', () {
                p.current = item.ref;
                go(item.status == 'ACCEPTED' ? 95 : 94);
              }),
            ]),
        ];
      default:
        return [
          text(id == 97
              ? 'Aucun code promotionnel disponible.'
              : 'Les invitations ne sont pas disponibles.'),
          link(91),
          link(100),
        ];
    }
  }
}
