import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'account.dart';
import 'api_config.dart' show offline;
import 'paper_link_stub.dart'
    if (dart.library.js_interop) 'paper_link_web.dart';

const passDemo = !offline &&
    bool.fromEnvironment('MISSION_PASS_DEMO') &&
    !bool.fromEnvironment('MISSION_LIVE');
const passWeb = !offline && kIsWeb && !passDemo;
const passRates = {'7 jours': 500, '30 jours': 1500, '12 mois': 10000};

bool validCouponAmount(Object? plan, Object? amount) =>
    amount is int && amount >= 100 && amount < (passRates[plan] ?? 0);

/// État de lecture uniquement. Aucun justificatif local ne confère de droit.
class PassOrder {
  final String ref, plan, status;
  final int amount;
  final DateTime created, expires;

  PassOrder(Map<String, dynamic> json)
      : ref = json['ref'],
        plan = json['plan'],
        status = json['status'],
        amount = json['amount'],
        created = _date(json['created']),
        expires = _date(json['expires']) {
    if (ref.trim().isEmpty ||
        json['currency'] != 'XOF' ||
        (passRates[plan] != amount && !validCouponAmount(plan, amount)) ||
        !const ['PENDING', 'ACCEPTED', 'REFUSED'].contains(status)) {
      throw const FormatException();
    }
  }

  String get label => switch (status) {
        'ACCEPTED' => 'Confirmé',
        'REFUSED' => 'Refusé',
        _ => 'En attente',
      };
}

DateTime _date(int seconds) {
  if (seconds < 0 || seconds > 253402300799) throw const FormatException();
  return DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
}

Uri checkedCheckout(String raw) {
  final uri = Uri.parse(raw);
  if (!raw.startsWith('https://pay.geniuspay.ci/') ||
      uri.scheme != 'https' ||
      uri.authority != 'pay.geniuspay.ci' ||
      raw.contains(RegExp(r'[\s\\]')) ||
      uri.hasFragment) {
    throw const FormatException('Adresse de paiement invalide.');
  }
  return uri;
}

class PassSnapshot {
  final bool enabled;
  final bool _active;
  final DateTime expires;
  final List<PassOrder> orders;
  final String? checkoutRef;
  final Uri? _link;

  PassSnapshot.fromJson(Map<String, dynamic> json,
      {String? createdPlan, int? couponAmount})
      : enabled = json['enabled'],
        _active = json['active'],
        expires = _date(json['expires']),
        orders = [for (final order in json['orders'] as List) PassOrder(order)],
        checkoutRef = createdPlan == null ? null : json['ref'] as String,
        _link =
            createdPlan == null ? null : checkedCheckout(json['paymentUrl']) {
    if (createdPlan != null &&
        (!enabled ||
            !orders.any((o) =>
                o.ref == checkoutRef &&
                o.plan == createdPlan &&
                o.amount == (couponAmount ?? passRates[createdPlan]) &&
                o.status == 'PENDING'))) {
      throw const FormatException();
    }
  }

  bool get active =>
      !offline && _active && expires.isAfter(DateTime.now().toUtc());

  void openCheckout() {
    if (!passWeb || _link == null) throw StateError('Paiement indisponible.');
    openWebCheckout(_link);
  }

  static Future<PassSnapshot> request(
      {String? plan, String? verify, String? coupon, int? couponAmount}) async {
    if (offline ||
        account.id == null ||
        (coupon == null
            ? couponAmount != null
            : !validCouponAmount(plan, couponAmount)) ||
        (plan != null &&
            (!passWeb || !passRates.containsKey(plan) || verify != null))) {
      throw StateError('Opération indisponible.');
    }
    final response = await account.billing(body: {
      'action': plan != null
          ? 'create'
          : verify != null
              ? 'verify'
              : 'status',
      if (plan != null) 'plan': plan,
      if (coupon != null && plan != null) 'coupon': coupon,
      if (verify != null) 'ref': verify,
    });
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw BillingFailure(response.statusCode);
    }
    return PassSnapshot.fromJson(jsonDecode(utf8.decode(response.bodyBytes)),
        createdPlan: plan, couponAmount: couponAmount);
  }
}

class BillingFailure implements Exception {
  final int status;
  BillingFailure(this.status);
}
