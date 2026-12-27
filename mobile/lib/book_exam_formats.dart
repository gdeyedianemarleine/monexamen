import 'books_model.dart' show Chapter;

/// Structures d’épreuves relevées dans les formats publiés par la DPFC
/// (BEPC, et mathématiques au BAC, CPN du 27 novembre 2019). Seul ce qui est
/// écrit figure ici. Aucun format trouvé : [publishedFormat] donne null.
enum TaskKind { test, practice, deep, situation }

/// Une tâche que les livres savent fournir.
class FormatTask {
  const FormatTask(this.kind, this.label,
      {this.domain, this.turn, this.levels = const {1, 2}});
  final TaskKind kind;
  final String label;

  /// Domaine imposé par le format, sinon null.
  final int? domain;

  /// Rang dans la rotation des domaines, quand le format demande seulement
  /// de tous les couvrir. Null : tout le programme.
  final int? turn;

  /// Niveaux des questions d’un test objectif.
  final Set<int> levels;
}

class FormatPart {
  const FormatPart(this.name, this.nature, this.points,
      [this.tasks = const []]);
  final String name, nature;

  /// Tel que publié : un nombre, ou une fourchette comme « 3 à 4 ».
  final String points;
  final List<FormatTask> tasks;
}

class PublishedFormat {
  const PublishedFormat(this.level, this.subject, this.minutes, this.parts,
      {this.series = '',
      this.coefficient,
      this.domains = const [],
      this.missing = ''});
  final String level, series, subject, missing;
  final int minutes;

  /// Null quand le format ne le précise pas.
  final int? coefficient;
  final List<FormatPart> parts;

  /// Thèmes ou identifiants de chapitres, une entrée par compétence ou
  /// discipline du format.
  final List<Set<String>> domains;

  /// Vrai si les livres ont de quoi suivre toutes les parties.
  bool get followable => parts.every((p) => p.tasks.isNotEmpty);

  bool inDomain(Chapter c, int i) =>
      domains[i].contains(c.theme) || domains[i].contains(c.id);
}

PublishedFormat? publishedFormat(String level, String series, String subject) {
  for (final f in publishedFormats) {
    if (f.level == level &&
        f.subject == subject &&
        (level == 'BEPC' || f.series == series)) {
      return f;
    }
  }
  return null;
}

const _loose =
    'Les exercices de renforcement et d’approfondissement réunissent ici des questions séparées, pas un problème suivi.';

const _reading =
    'Le texte à lire est court et ses questions ne suivent pas le découpage du format. Les questions courtes viennent de tous les chapitres choisis.';

const _tests = FormatPart('Exercices 1 et 2', 'deux tests objectifs', '4', [
  FormatTask(TaskKind.test, 'Exercice 1 · Test objectif'),
  FormatTask(TaskKind.test, 'Exercice 2 · Test objectif', levels: {1, 2, 3}),
]);

/// Séries A1 et A2 : cinq exercices.
const _short = [
  _tests,
  FormatPart('Exercices 3 et 4',
      'un renforcement, puis un renforcement ou un approfondissement', '11', [
    FormatTask(TaskKind.practice, 'Exercice 3 · Renforcement', turn: 0),
    FormatTask(TaskKind.deep, 'Exercice 4 · Approfondissement', turn: 1),
  ]),
  FormatPart('Exercice 5', 'une situation complexe', '5', [
    FormatTask(TaskKind.situation, 'Exercice 5 · Situation complexe', turn: 2),
  ]),
];

/// Séries C et D : six exercices.
const _long = [
  _tests,
  FormatPart('Exercices 3, 4 et 5',
      'un renforcement, puis deux approfondissements', '11', [
    FormatTask(TaskKind.practice, 'Exercice 3 · Renforcement', turn: 0),
    FormatTask(TaskKind.deep, 'Exercice 4 · Approfondissement', turn: 1),
    FormatTask(TaskKind.deep, 'Exercice 5 · Approfondissement', turn: 2),
  ]),
  FormatPart('Exercice 6', 'une situation complexe', '5', [
    FormatTask(TaskKind.situation, 'Exercice 6 · Situation complexe', turn: 3),
  ]),
];

const _literary = [
  {
    'Étude de fonctions',
    'Primitives et intégrales',
    'Fonctions logarithme et exponentielle',
    'Systèmes et décisions',
    'bac-maths-a-suites'
  },
  {'Probabilités', 'bac-maths-a-statistique-double'},
];
const _analysis = {'Analyse', 'bac-maths-cd-complexes'};
const _chance = {'Hasard et données'};
const _space = {
  'Géométrie du plan et de l’espace',
  'bac-maths-cd-complexes-geometrie'
};

const publishedFormats = [
  PublishedFormat(
      'BEPC',
      'Mathématiques',
      120,
      [
        FormatPart('Exercices 1 et 2',
            'deux tests objectifs, le second en géométrie', '5', [
          FormatTask(TaskKind.test, 'Exercice 1 · Test objectif', domain: 0),
          FormatTask(TaskKind.test, 'Exercice 2 · Test objectif',
              domain: 1, levels: {1, 2, 3}),
        ]),
        FormatPart(
            'Exercices 3, 4 et 5',
            'deux renforcements, dont un en géométrie, puis un approfondissement',
            '11', [
          FormatTask(TaskKind.practice, 'Exercice 3 · Renforcement', domain: 0),
          FormatTask(TaskKind.practice, 'Exercice 4 · Renforcement', domain: 1),
          FormatTask(TaskKind.deep, 'Exercice 5 · Approfondissement', turn: 0),
        ]),
        FormatPart('Exercice 6', 'une situation d’évaluation', '4', [
          FormatTask(TaskKind.situation, 'Exercice 6 · Situation d’évaluation',
              turn: 1),
        ]),
      ],
      domains: [
        {
          'Calculs algébriques',
          'Organisation des données',
          'bepc-maths-applications-affines',
          'bepc-maths-systemes'
        },
        {
          'Géométrie du plan',
          'Géométrie de l’espace',
          'bepc-maths-coordonnees-vecteurs',
          'bepc-maths-equations-droites'
        },
      ],
      missing: _loose),
  // Le coefficient figure dans l’exemple d’épreuve du format.
  PublishedFormat(
      'BEPC',
      'Physique-Chimie',
      120,
      [
        FormatPart('Exercice 1, physique', 'des questions courtes', '5', [
          FormatTask(TaskKind.test, 'Exercice 1 · Physique', domain: 0),
        ]),
        FormatPart('Exercice 1, chimie', 'des questions courtes', '3', [
          FormatTask(TaskKind.test, 'Exercice 1 · Chimie', domain: 1),
        ]),
        FormatPart('Exercice 2', 'une situation de physique', '7', [
          FormatTask(TaskKind.situation, 'Exercice 2 · Situation de physique',
              domain: 0),
        ]),
        FormatPart('Exercice 3', 'une situation de chimie', '5', [
          FormatTask(TaskKind.situation, 'Exercice 3 · Situation de chimie',
              domain: 1),
        ]),
      ],
      coefficient: 1,
      domains: [
        {'Mécanique', 'Optique', 'Électricité'},
        {'Transformations chimiques', 'Réactions et solutions'},
      ]),
  PublishedFormat(
      'BEPC',
      'Sciences de la Vie et de la Terre',
      90,
      [
        FormatPart('Exercice 1', 'un test objectif', '6', [
          FormatTask(TaskKind.test, 'Exercice 1 · Test objectif', turn: 0),
        ]),
        FormatPart('Exercice 2', 'un test objectif', '6', [
          FormatTask(TaskKind.test, 'Exercice 2 · Test objectif', turn: 1),
        ]),
        FormatPart('Exercice 3', 'une situation d’évaluation', '8', [
          FormatTask(TaskKind.situation, 'Exercice 3 · Situation d’évaluation',
              turn: 2),
        ]),
      ],
      domains: [
        {'Nutrition humaine'},
        {'Santé reproductive'},
        {'Caractéristiques des sols', 'Préservation des sols'},
      ],
      missing:
          'Le format prévoit un schéma obligatoire dans l’un des exercices. Il n’y en a pas ici : entraîne-toi à annoter ceux de ton cours.'),
  PublishedFormat(
      'BEPC',
      'Histoire-Géographie',
      90,
      [
        FormatPart('Exercice 1',
            'un test objectif, en histoire et en géographie', '4'),
        FormatPart('Exercice 2',
            'un commentaire de document ou une situation d’évaluation', '10'),
        FormatPart('Exercice 3',
            'une activité de construction : graphique, carte ou frise', '6'),
      ],
      missing:
          'Les documents à commenter sont courts et n’apparaissent que dans certains sujets. Il n’y a pas d’exercice de construction noté sur 6.'),
  PublishedFormat(
      'BEPC',
      'EDHC',
      90,
      [
        FormatPart('Exercice 1', 'des questions à réponses courtes', '3 à 4'),
        FormatPart('Exercice 2', 'un texte de 10 à 15 lignes et ses questions',
            '7 à 8'),
        FormatPart('Exercice 3', 'une situation d’évaluation', '8 à 9'),
      ],
      missing:
          'Il n’y a pas de texte de 10 à 15 lignes suivi de questions de compréhension.'),
  // Deux épreuves de 2 h. Points et coefficient des exemples validés.
  PublishedFormat(
      'BEPC',
      'Français',
      120,
      [
        FormatPart(
            'Orthographe, 2 h',
            'une dictée, puis des questions de compréhension (4), de vocabulaire (4) et de maniement de la langue (12)',
            '20'),
        FormatPart(
            'Composition française, 2 h, premier sujet',
            'un texte argumentatif : type de texte (2), thèse (4), production (14)',
            '20'),
        FormatPart(
            'Composition française, 2 h, deuxième sujet',
            'le résumé d’un texte argumentatif : questions (6), résumé (14)',
            '20'),
      ],
      coefficient: 1,
      missing:
          'Il n’y a pas de dictée. Un texte à résumer ou un sujet argumentatif n’apparaît que dans certains sujets, sous une forme plus courte.'),
  PublishedFormat(
      'BEPC',
      'Anglais',
      120,
      [
        FormatPart('Partie 1',
            'un texte, avec vocabulaire (4) et compréhension (4)', '8'),
        FormatPart('Partie 2', 'une expression écrite', '6'),
        FormatPart('Partie 3', 'une activité de maniement de la langue', '6'),
      ],
      coefficient: 1,
      missing: _reading),
  PublishedFormat(
      'BEPC',
      'Allemand',
      90,
      [
        FormatPart(
            'Partie 1',
            'la compétence linguistique : vocabulaire (3), actes de parole (2), grammaire (3), traduction (2)',
            '10'),
        FormatPart('Partie 2', 'la compréhension d’un texte écrit', '6'),
        FormatPart('Partie 3', 'une production écrite', '4'),
      ],
      missing: _reading),
  PublishedFormat(
      'BEPC',
      'Espagnol',
      90,
      [
        FormatPart('Partie A',
            'la compréhension d’un texte, en trois exercices', '10'),
        FormatPart('Partie B',
            'le maniement de la langue : vocabulaire et grammaire', '5'),
        FormatPart('Partie C', 'une expression écrite', '5'),
      ],
      missing: _reading),
  PublishedFormat(
      'BEPC',
      'Arts plastiques',
      90,
      [
        FormatPart('Exercice 1', 'quatre questions de cours', '8'),
        FormatPart('Exercice 2', 'une production plastique', '12'),
      ],
      missing:
          'La production plastique, notée sur 12, n’est pas évaluée. Entraîne-toi aussi à dessiner et à peindre.'),
  PublishedFormat(
      'BEPC',
      'Éducation musicale',
      90,
      [
        FormatPart('Solfège', 'des questions courtes', '8'),
        FormatPart('Audition', 'des questions courtes', '7'),
        FormatPart('Chant',
            'une situation d’évaluation avec une partition ou un texte', '5'),
      ],
      missing:
          'Il n’y a ni partition à lire ni mélodie à écrire. Un texte de chanson n’apparaît que dans certains sujets.'),
  PublishedFormat('BAC', 'Mathématiques', 180, _short,
      series: 'A1', coefficient: 3, domains: _literary, missing: _loose),
  PublishedFormat('BAC', 'Mathématiques', 120, _short,
      series: 'A2', coefficient: 2, domains: _literary, missing: _loose),
  PublishedFormat('BAC', 'Mathématiques', 240, _long,
      series: 'C',
      coefficient: 5,
      domains: [
        _analysis,
        _chance,
        _space,
        {'bac-maths-c-arithmetique'}
      ],
      missing: _loose),
  PublishedFormat('BAC', 'Mathématiques', 240, _long,
      series: 'D',
      coefficient: 4,
      domains: [_analysis, _chance, _space],
      missing: _loose),
];
