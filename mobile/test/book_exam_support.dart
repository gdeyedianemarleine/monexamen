import 'dart:convert';
import 'package:mission_reader/books_model.dart';

/// Livre d’essai : chaque chapitre a neuf questions courtes, une question
/// ouverte et une situation d’évaluation de 30 minutes.
Book sampleBook(
        {int chapters = 3,
        String level = 'BEPC',
        String subject = 'Mathématiques',
        List<String> Function(int c)? series,
        List<String> Function(int c)? workshops}) =>
    Book.parse(jsonEncode({
      'schema': 1,
      'level': level,
      'subject': subject,
      'title': '$subject d’essai',
      'chapters': [
        for (var c = 0; c < chapters; c++)
          {
            'id': 'chapitre-$c',
            'title': 'Chapitre numéro $c avec un titre assez long',
            'theme': 'Thème commun',
            'series': level == 'BEPC' ? [] : (series?.call(c) ?? ['C']),
            'refs': ['X'],
            'ateliers': workshops?.call(c) ?? [],
            'habiletes': [
              {'verbe': 'Calculer', 'contenu': 'une valeur'}
            ],
            'situation': 'Situation $c',
            'sections': [
              {
                'title': 'Cours',
                'blocks': [
                  {'type': 'p', 'text': 'Texte'}
                ]
              }
            ],
            'retenir': ['Règle'],
            'glossaire': [
              {'mot': 'Mot', 'sens': 'Sens'}
            ],
            'exercices': [
              for (var e = 0; e < 9; e++)
                {
                  'id': 'c$c-e$e',
                  'niveau': e ~/ 3 + 1,
                  'kind': const ['choice', 'boolean', 'gap'][e % 3],
                  'text': 'Question $e du chapitre $c',
                  'points': e ~/ 3 + 1,
                  if (e % 3 == 0) 'options': ['bonne $c$e', 'piège', 'leurre'],
                  'answer': e % 3 == 2 ? 'été' : 0,
                  'feedback': 'Explication $c$e'
                },
              {
                'id': 'c$c-o',
                'niveau': 3,
                'kind': 'open',
                'text': 'Démontre $c',
                'points': 4,
                'solution': ['Étape une', 'Étape deux']
              }
            ],
            'evaluation': {
              'minutes': 30,
              'contexte': 'Contexte du chapitre $c',
              'questions': [
                for (var q = 0; q < 4; q++)
                  {
                    'text': 'Tâche $q du chapitre $c',
                    'points': 5,
                    'solution': ['Corrigé $q']
                  }
              ]
            }
          }
      ]
    }));

Map<String, dynamic> sampleWorkshop(String id,
        {String level = 'BEPC',
        String subject = 'Mathématiques',
        List<String> series = const [],
        String? choice}) =>
    {
      'id': id,
      'series': series,
      'version': 1,
      'content': {
        'title': 'Atelier $id',
        'subject': subject,
        'level': level,
        'skill': 'Notion',
        'blocks': [
          {
            'type': 'choice',
            'settings': {'points': 1},
            'data': {
              'text': choice ?? 'Choix de $id',
              'options': ['bonne 00', 'non', 'jamais'],
              'answer': 0,
              'feedback': 'Parce que'
            }
          },
          {
            'type': 'gap',
            'settings': {'points': 1},
            'data': {
              'text': 'Trou de $id',
              'answer': '12',
              'feedback': 'Calcul'
            }
          }
        ]
      }
    };
