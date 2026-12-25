import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mission_reader/account.dart';
import 'package:mission_reader/api_config.dart';
import 'package:mission_reader/community_live.dart';
import 'package:mission_reader/design.dart';
import 'package:mission_reader/directory.dart';

typedef Json = Map<String, dynamic>;
const report = {'correct': 3, 'attempts': 5, 'results': 1, 'exams': 2};
const parentToken = 'P0123456789ABCDE';
const classToken = 'S0123456789ABCDE';
http.Response result(Json data) =>
    http.Response.bytes(utf8.encode(jsonEncode(data)), 200);

Future<void> open(WidgetTester t, int page) async {
  t.view.physicalSize = const Size(380, 1450);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
      MaterialApp(theme: missionTheme(), home: communityLive(page, (_) {})));
  await t.pumpAndSettle();
}

Future<void> press(WidgetTester t, String label) async {
  final item = find.text(label).last;
  await t.ensureVisible(item);
  await t.pumpAndSettle();
  await t.tap(item);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Future<void> asUser(WidgetTester t, Json Function(Json) callback,
    Future<void> Function() test) async {
  final client = account.client;
  account.client = MockClient((request) async {
    if (request.url.path == '/api/accounts') {
      return result({'id': 'student', 'alias': 'lea', 'token': 'private'});
    }
    expect(request.method, 'POST');
    expect(request.url.path, '/api/community');
    expect(request.headers['Authorization'], 'Bearer private');
    expect(request.followRedirects, isFalse);
    final body = jsonDecode(request.body) as Json;
    return result(
        {'parents': [], 'children': [], 'classes': [], ...callback(body)});
  });
  try {
    await account.login('lea', 'test-password');
    await test();
  } finally {
    await t.pumpWidget(const SizedBox.shrink());
    await account.logout();
    account.client = client;
  }
}

void main() {
  testWidgets(
      'La relecture du catalogue requiert une clé distincte et un motif de retour',
      (t) async {
    final row = {
      'id': 'lesson',
      'revision': 2,
      'state': 'pending',
      'content': {'title': 'Le mouvement'}
    };
    bool sent = false;
    await asUser(t, (body) => {}, () async {
      await http.runWithClient(() async {
        await open(t, 117);
        await t.enterText(find.byType(TextField), 'review-secret');
        await press(t, 'Charger les soumissions');
        expect(find.text('Le mouvement'), findsOneWidget);
        await press(t, 'Renvoyer à l’auteur');
        expect(sent, isFalse);
        await t.enterText(find.byType(TextField), 'Vérifier la source');
        await press(t, 'Renvoyer à l’auteur');
        await press(t, 'Confirmer');
        expect(sent, isTrue);
        expect(find.text('0 version(s) en attente'), findsOneWidget);
      },
          () => MockClient((req) async {
                expect(req.url.path, '/api/lessons');
                expect(req.headers['Authorization'], 'Bearer review-secret');
                if (req.method == 'POST') {
                  final body = jsonDecode(utf8.decode(req.bodyBytes)) as Json;
                  expect(body['action'], 'return');
                  expect(body['note'], 'Vérifier la source');
                  expect(body['revision'], 2);
                  sent = true;
                  return result({...row, 'state': 'draft'});
                }
                return result({
                  'role': 'reviewer',
                  'lessons': [if (!sent) row]
                });
              }));
    });
  });

  testWidgets('Le professeur prévisualise puis publie un devoir', (t) async {
    bool published = false;
    await asUser(t, (body) {
      if (body['action'] == 'summary')
        return {
          'classes': [
            {
              'id': 'cl',
              'name': '3e',
              'school': 'École',
              'role': 'owner',
              'members': []
            }
          ]
        };
      if (body['action'] == 'publishTask') {
        expect(body, {
          'id': 'cl',
          'action': 'publishTask',
          'title': 'Somme',
          'prompt': '2 + 3 ?',
          'due': 0,
          'category': 'exam'
        });
        published = true;
      }
      return {
        'tasks': [
          if (published)
            {
              'id': 'ex',
              'category': 'exam',
              'title': 'Somme',
              'created': 1,
              'due': 0,
              'mine': true,
              'closed': 0,
              'submitted': 0,
              'graded': 0
            }
        ],
        if (published) ...{'selected': 'ex', 'prompt': '2 + 3 ?', 'papers': []}
      };
    }, () async {
      await open(t, 115);
      await press(t, 'Ouvrir');
      await press(t, 'Créer · Devoir');
      await t.enterText(find.byType(TextField).first, 'Somme');
      await t.enterText(find.byType(TextField).at(1), '2 + 3 ?');
      await t.pumpAndSettle();
      await press(t, 'Prévisualiser');
      expect(published, isFalse);
      await press(t, 'Confirmer');
      expect(published, isTrue);
      expect(find.text('Clôturer'), findsOneWidget);
    });
  });

  for (final teacher in [false, true]) {
    testWidgets(
        teacher
            ? 'Correction d’une copie avec note et avis'
            : 'Remise d’une copie sans accès aux autres élèves', (t) async {
      final sent = <String>[];
      final role = teacher ? 'teacher' : 'student';
      await asUser(t, (body) {
        sent.add(body['action']);
        if (body['action'] == 'summary')
          return {
            'classes': [
              {
                'id': 'cl',
                'name': '3e B',
                'school': 'École',
                'role': role,
                'members': []
              }
            ]
          };
        final submitted = teacher || sent.contains('submitPaper');
        final graded = sent.contains('gradePaper');
        if (body['action'] == 'submitPaper')
          expect(body, {'action': 'submitPaper', 'id': 'ex', 'answer': 'cinq'});
        if (body['action'] == 'gradePaper')
          expect(body, {
            'action': 'gradePaper',
            'id': 'copy',
            'score': 20,
            'note': 'Correct'
          });
        return {
          'tasks': [
            {
              'id': 'ex',
              'category': 'exam',
              'title': 'Somme',
              'created': 1,
              'due': 0,
              'mine': false,
              'closed': 0,
              'submitted': submitted ? 1 : 0,
              'graded': graded ? 1 : 0
            }
          ],
          if (body['action'] != 'work') ...{
            'selected': 'ex',
            'prompt': '2 + 3 ?',
            'papers': [
              if (submitted)
                {
                  'id': 'copy',
                  'alias': 'lea',
                  'submitted': 2,
                  'answer': 'cinq',
                  if (graded) ...{'score': 20, 'note': 'Correct', 'graded': 3}
                }
            ]
          }
        };
      }, () async {
        await open(t, teacher ? 118 : 125);
        await press(t, 'Ouvrir');
        await press(t, 'Consulter');
        if (teacher) {
          await press(t, 'Corriger cette copie');
          await t.enterText(find.byType(TextField).first, '20');
          await t.enterText(find.byType(TextField).last, 'Correct');
          await t.pumpAndSettle();
          await press(t, 'Transmettre');
          expect(sent.last, 'gradePaper');
          expect(find.text('20 / 20'), findsOneWidget);
        } else {
          expect(find.text('Supprimer'), findsNothing);
          await press(t, 'Rendre ma copie');
          await t.enterText(find.byType(TextField), 'cinq');
          await t.pumpAndSettle();
          await press(t, 'Remettre');
          expect(sent.last, 'submitPaper');
          expect(find.text('En attente de correction.'), findsOneWidget);
          expect(find.text('Rendre ma copie'), findsNothing);
        }
      });
    });
  }
  testWidgets('Objectif partagé soumis au consentement de l’élève', (t) async {
    bool ok = false;
    await asUser(t, (body) {
      if (body['action'] == 'answerGoal') {
        expect(body['id'], 'link');
        ok = body['accept'];
      }
      return {
        'parents': [
          {'id': 'link', 'alias': 'Parent'}
        ],
        'goals': [
          {'link': 'link', 'state': ok ? 'accepted' : 'pending', 'target': 50}
        ]
      };
    }, () async {
      await open(t, 106);
      expect(ok, isFalse);
      await press(t, 'Accepter');
      expect(ok, isTrue);
      expect(find.text('50 tentatives · Accepté'), findsOneWidget);
    });
  });

  testWidgets('Accès personnel protégé et navigation live', (t) async {
    for (final id in [13, 16, ...liveCommunityRoutes]) {
      expect(liveRoute(id), isTrue);
    }
    await open(t, 101);
    expect(find.text('Se connecter'), findsOneWidget);
    expect(find.text('Mes liens de confiance'), findsNothing);
    if (live) {
      await t.pumpWidget(MaterialApp(
          theme: missionTheme(),
          home: Directory(library: (_) => const SizedBox())));
      await t.pumpAndSettle();
      await press(t, 'Établissements');
      expect(find.text('Se connecter'), findsOneWidget);
    }
  });

  testWidgets('Invitation parent avec consentement et annulation explicites',
      (t) async {
    final sent = <String>[];
    await asUser(t, (body) {
      sent.add(body['action']);
      if (body['action'] == 'parentCode') {
        return {
          'code': parentToken,
          'expires': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 600
        };
      }
      return {};
    }, () async {
      await open(t, 101);
      await press(t, 'Associer un compte');
      await press(t, 'Inviter un parent');
      expect(sent, ['summary']);
      await press(t, 'Confirmer');
      expect(find.text(parentToken), findsOneWidget);
      await press(t, 'Annuler le code familial');
      expect(sent, ['summary', 'parentCode', 'cancelParentCode']);
      expect(find.text(parentToken), findsNothing);
    });
  });

  testWidgets('Association, bilan puis retrait avec référence de lien',
      (t) async {
    bool linked = false;
    await asUser(t, (body) {
      if (body['action'] == 'linkParent') {
        expect(body['code'], parentToken);
        linked = true;
      }
      if (body['action'] == 'unlink') {
        expect(body['id'], 'ref-family');
        linked = false;
      }
      return {
        'children': [
          if (linked) {'id': 'ref-family', 'alias': 'aminata', 'report': report}
        ]
      };
    }, () async {
      await open(t, 102);
      await t.enterText(find.byType(TextField), parentToken);
      await press(t, 'Associer un enfant');
      expect(linked, isFalse);
      await press(t, 'Confirmer');
      expect(find.textContaining('60 %'), findsOneWidget);
      await press(t, 'Accès');
      await press(t, 'Retirer le lien');
      expect(find.textContaining('L’objectif partagé'), findsOneWidget);
      expect(find.textContaining('copies des élèves'), findsNothing);
      await press(t, 'Confirmer');
      expect(linked, isFalse);
      expect(find.textContaining('aminata'), findsNothing);
    });
  });

  testWidgets(
      'Un élève prend connaissance du partage et peut quitter sa classe',
      (t) async {
    bool joined = false;
    await asUser(t, (body) {
      if (body['action'] == 'joinClass') {
        expect(body['code'], classToken);
        joined = true;
      }
      if (body['action'] == 'removeMember') {
        expect(body['id'], 'adhesion');
        joined = false;
      }
      return {
        'classes': [
          if (joined)
            {
              'id': 'class-id',
              'school': 'Collège A',
              'name': '3e B',
              'role': 'student',
              'members': [
                {'id': 'adhesion', 'alias': 'lea', 'role': 'student'}
              ],
            }
        ]
      };
    }, () async {
      await open(t, 122);
      await t.enterText(find.byType(TextField).first, classToken);
      await press(t, 'Vérifier mon rôle');
      expect(find.textContaining('bonnes réponses'), findsOneWidget);
      expect(joined, isFalse);
      await press(t, 'Confirmer');
      expect(joined, isTrue);
      expect(find.text('Supprimer la classe'), findsNothing);
      await press(t, 'Quitter la classe');
      await press(t, 'Confirmer');
      expect(joined, isFalse);
    });
  });

  testWidgets(
      'Administration avec clé indépendante, journal, modération et verrouillage',
      (t) async {
    bool linked = true;
    final actions = <String>[];
    await http.runWithClient(() async {
      await open(t, 131);
      expect(actions, isEmpty);
      await t.enterText(find.byType(TextField), 'independent-key');
      await press(t, 'Ouvrir la session');
      expect(actions, ['admin']);
      await press(t, 'Modérer les accès');
      await t.enterText(find.byType(TextField), 'fam');
      await t.pumpAndSettle();
      await press(t, 'Suivante');
      expect(find.text('Page 2'), findsOneWidget);
      expect(find.text('fam'), findsOneWidget);
      await press(t, 'Révoquer le lien');
      expect(find.textContaining('L’objectif partagé'), findsOneWidget);
      expect(find.textContaining('copies des élèves'), findsNothing);
      expect(linked, isTrue);
      await press(t, 'Confirmer');
      expect(linked, isFalse);
      await press(t, 'Journal');
      expect(find.text('Création de classe'), findsWidgets);
      await t.tap(find.byTooltip('Fermer la session'));
      await t.pumpAndSettle();
      expect(find.text('Accès réservé'), findsOneWidget);
      expect(find.text('independent-key'), findsNothing);
      expect(find.text('100 dernières opérations'), findsNothing);
    },
        () => MockClient((request) async {
              expect(request.url.path, '/api/community');
              expect(
                  request.headers['Authorization'], 'Bearer independent-key');
              expect(request.followRedirects, isFalse);
              final body = jsonDecode(utf8.decode(request.bodyBytes));
              actions.add(body['action']);
              if (body['action'] == 'adminRevoke') {
                expect(body, {'action': 'adminRevoke', 'id': 'fam'});
                linked = false;
              }
              return result({
                'accounts': 3,
                'sessions': 1,
                'links': linked ? 1 : 0,
                'classCount': 0,
                'classes': [],
                'families': [
                  if (linked && body['offset'] == 50) {'id': 'fam'}
                ],
                'more': linked && body['offset'] == 0,
                'audit': [
                  {'at': 1700000000, 'action': 'createClass', 'target': 'abc'}
                ]
              });
            }));
  });

  testWidgets(
      'Création, code enseignant, invitation annulée et suppression de classe',
      (t) async {
    var exists = false;
    final actions = <String>[];
    await asUser(t, (body) {
      actions.add(body['action']);
      if (body['action'] == 'createClass') {
        expect(body,
            {'action': 'createClass', 'school': 'École test', 'name': '3e B'});
        exists = true;
      }
      if (body['action'] == 'classCode' ||
          body['action'] == 'cancelClassCode') {
        expect(body['kind'], 'teacher');
        expect(body['id'], 'group');
      }
      if (body['action'] == 'deleteClass') exists = false;
      return {
        'classes': [
          if (exists)
            {
              'id': 'group',
              'school': 'École test',
              'name': '3e B',
              'role': 'owner',
              'members': [
                {'id': 'membership', 'alias': 'lea', 'role': 'owner'}
              ],
            }
        ],
        if (body['action'] == 'classCode') ...{
          'code': 'T0123456789ABCDE',
          'expires': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 600
        },
      };
    }, () async {
      await open(t, 122);
      await t.enterText(find.byType(TextField).at(1), 'École test');
      await t.enterText(find.byType(TextField).at(2), '3e B');
      await press(t, 'Créer la classe');
      expect(find.text('3e B'), findsOneWidget);
      await press(t, 'Équipe');
      await press(t, 'Inviter un enseignant');
      await press(t, 'Confirmer');
      expect(find.text('T0123456789ABCDE'), findsOneWidget);
      await press(t, 'Annuler le code');
      await press(t, 'Mes classes');
      await press(t, 'Supprimer la classe');
      await press(t, 'Annuler');
      expect(exists, isTrue);
      await press(t, 'Supprimer la classe');
      await press(t, 'Confirmer');
      expect(actions, [
        'summary',
        'createClass',
        'classCode',
        'cancelClassCode',
        'deleteClass'
      ]);
    });
  });
  testWidgets('Un enseignant voit les bilans sans pouvoir inviter ni exclure',
      (t) async {
    await asUser(
        t,
        (body) => {
              'classes': [
                {
                  'id': 'group',
                  'school': 'École test',
                  'name': '3e B',
                  'role': 'teacher',
                  'members': [
                    {'id': 'a', 'role': 'owner', 'alias': 'direction'},
                    {'id': 'b', 'role': 'teacher', 'alias': 'lea'},
                    {
                      'id': 'c',
                      'role': 'student',
                      'alias': 'fatou',
                      'report': report
                    },
                  ],
                }
              ]
            }, () async {
      await open(t, 123);
      expect(find.text('Inviter un élève'), findsNothing);
      await press(t, 'fatou');
      expect(find.text('Retirer de la classe'), findsNothing);
      await press(t, 'Résultats');
      await press(t, 'fatou');
      expect(find.textContaining('60 %'), findsOneWidget);
    });
  });
}
