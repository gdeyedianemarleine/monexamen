import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/billing.dart';
import 'package:mission_reader/tools.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> response({bool accepted = false}) => {
      'enabled': true,
      'active': accepted,
      'expires': accepted ? 4102444800 : 0,
      'orders': [
        {
          'ref': 'TX-314',
          'plan': '7 jours',
          'amount': 500,
          'currency': 'XOF',
          'created': 1713571200,
          'status': accepted ? 'ACCEPTED' : 'PENDING',
          'expires': accepted ? 4102444800 : 0
        }
      ],
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Le lien doit correspondre au guichet sécurisé et à la commande', () {
    final data = response()
      ..addAll({
        'paymentUrl': 'https://checkout.cinetpay.com/path?token=abc',
        'ref': 'TX-314'
      });
    final pass = PassSnapshot.fromJson(data, createdPlan: '7 jours');
    expect(pass.active, isFalse);
    expect(pass.checkoutRef, 'TX-314');
    expect(() => PassSnapshot.fromJson(data, createdPlan: '30 jours'),
        throwsFormatException);
    expect(
        () => PassSnapshot.fromJson({...data, 'ref': 'autre'},
            createdPlan: '7 jours'),
        throwsFormatException);
    for (final invalid in [
      'https://checkout.cinetpay.com.other/path',
      'http://checkout.cinetpay.com/pay',
      'https://checkout.cinetpay.com@other/pay',
      'https://other.com/pay',
      'javascript:alert(1)'
    ]) {
      expect(() => checkedCheckout(invalid), throwsFormatException);
    }
    if (!passWeb) expect(pass.openCheckout, throwsStateError);
  });
  test('Un statut confirmé passé ou inactif ne donne pas de droit', () {
    final past = response(accepted: true)..['expires'] = 1;
    expect(PassSnapshot.fromJson(past).active, isFalse);
    final inactive = response(accepted: true)..['active'] = false;
    expect(PassSnapshot.fromJson(inactive).active, isFalse);
    final invalid = response();
    invalid['orders'][0]['amount'] = 1;
    expect(() => PassSnapshot.fromJson(invalid), throwsFormatException);
  });
  testWidgets('Sans compte, aucun paiement ou justificatif simulé', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(MaterialApp(home: toolsScreen(94, (_) {})));
    await t.pumpAndSettle();
    expect(find.text('Se connecter'), findsOneWidget);
    expect(find.text('Confirmé'), findsNothing);
  }, skip: passDemo);
  testWidgets('Lecture sur appareil et vérification explicite via le compte',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    final original = account.client;
    bool confirmed = false, offline = false;
    account.client = MockClient((req) async {
      final body = jsonDecode(req.body);
      if (req.url.path == '/api/accounts') {
        return http.Response(
            jsonEncode(
                {'id': 'reader', 'alias': 'lecteur', 'token': 'session-token'}),
            200);
      }
      expect(req.method, 'POST');
      expect(req.url.path, '/api/billing');
      expect(req.headers['Authorization'], 'Bearer session-token');
      expect(req.followRedirects, isFalse);
      if (body['action'] == 'verify') {
        expect(body, {'action': 'verify', 'ref': 'TX-314'});
        confirmed = true;
      } else {
        expect(body, {'action': 'status'});
      }
      if (offline) return http.Response('"indisponible"', 503);
      return http.Response(jsonEncode(response(accepted: confirmed)), 200);
    });
    await account.login('lecteur', 'long-test-password');
    t.view.physicalSize = const Size(740, 1500);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Future<void> screen(int id) async {
      await t.pumpWidget(MaterialApp(home: toolsScreen(id, (_) {})));
      await t.pumpAndSettle();
    }

    try {
      if (!passWeb) {
        await expectLater(
            PassSnapshot.request(plan: '7 jours'), throwsStateError);
        await screen(93);
        expect(find.text('Préparer le paiement'), findsNothing);
      }
      await screen(95);
      expect(find.text('Justificatif de transaction'), findsNothing);
      await screen(94);
      expect(find.text('Pass 7 jours · En attente'), findsOneWidget);
      await t.tap(find.text('Vérifier le paiement'));
      await t.pumpAndSettle();
      expect(confirmed, isTrue);
      expect(find.text('Pass 7 jours · Confirmé'), findsOneWidget);
      await screen(95);
      expect(find.text('Justificatif de transaction'), findsOneWidget);
      await screen(91);
      expect(find.text('Pass actif'), findsOneWidget);
      offline = true;
      await t.tap(find.text('Actualiser'));
      await t.pumpAndSettle();
      expect(find.text('Pass actif'), findsNothing);
      expect(find.textContaining('indisponible'), findsOneWidget);
    } finally {
      await t.pumpWidget(const SizedBox.shrink());
      await account.logout();
      account.client = original;
    }
  }, skip: passDemo);
  testWidgets('Le paiement Web passe par le serveur avant la redirection',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    final original = account.client;
    var creates = 0;
    account.client = MockClient((req) async {
      if (req.url.path == '/api/accounts') {
        return http.Response(
            jsonEncode(
                {'id': 'web-user', 'alias': 'web', 'token': 'web-token'}),
            200);
      }
      final data = response();
      final payload = jsonDecode(req.body);
      if (payload['action'] == 'create') {
        expect(payload, {'action': 'create', 'plan': '7 jours'});
        expect(req.headers['Authorization'], 'Bearer web-token');
        creates++;
        data.addAll({
          'ref': 'TX-314',
          'paymentUrl': 'https://checkout.cinetpay.com/payment/test'
        });
      } else {
        expect(payload, {'action': 'status'});
        if (creates == 0) data['orders'] = [];
      }
      return http.Response(jsonEncode(data), 200);
    });
    await account.login('web', 'long-test-password');
    var route = 92;
    t.view.physicalSize = const Size(740, 1500);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    try {
      await t.pumpWidget(MaterialApp(
          home: StatefulBuilder(
              builder: (ctx, set) =>
                  toolsScreen(route, (next) => set(() => route = next)))));
      await t.pumpAndSettle();
      await t.tap(find.text('Choisir ce pass').first);
      await t.pumpAndSettle();
      expect(creates, 0);
      await t.tap(find.text('Préparer le paiement'));
      await t.pumpAndSettle();
      expect(route, 94);
      expect(creates, 1);
      expect(find.text('Payer sur CinetPay · 500 FCFA'), findsOneWidget);
      expect(find.text('Pass actif'), findsNothing);
    } finally {
      await t.pumpWidget(const SizedBox.shrink());
      await account.logout();
      account.client = original;
    }
  }, skip: !passWeb);
}
