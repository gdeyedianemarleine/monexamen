import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A sandbox for role-specific workflows. No real account, payment or school
/// records are touched. Its lifetime is the current application process.
Widget communityScreen(int id, void Function(int) go) =>
    _Community(key: ValueKey(id), id: id, go: go);

const _titles = [
  'Accueil parent',
  'Lien familial',
  'Suivi de l’enfant',
  'Rapport familial',
  'Alertes parent',
  'Objectifs partagés',
  'Offre famille',
  'Autorisations',
  'Confidentialité famille',
  'Compte parent',
  'Accueil enseignant',
  'Mes cours',
  'Studio de leçon',
  'Création de question',
  'Composition de sujet',
  'Médiathèque',
  'Relecture',
  'Correction humaine',
  'Analyse pédagogique',
  'Profil enseignant',
  'Accueil école',
  'Classes',
  'Élèves',
  'Équipe scolaire',
  'Évaluation locale',
  'Notes de classe',
  'Rapports école',
  'Import de listes',
  'Licences',
  'Fiche école',
  'Pilotage opérationnel',
  'Comptes',
  'Rôles',
  'Droits',
  'Publication',
  'Modération',
  'Rapprochement',
  'Journal financier',
  'Campagnes',
  'Tickets',
  'Pilotage global',
  'Territoires',
  'Référentiels',
  'Gestion des séries',
  'Pondérations',
  'Fournisseurs IA',
  'Journal d’audit',
  'Protection des accès',
  'Sauvegardes',
  'Supervision',
];
const _spaces = [
  'Famille',
  'Enseignement',
  'Établissement',
  'Administration',
  'Supervision'
];
const _icons = [
  Icons.people_outline,
  Icons.menu_book,
  Icons.school_outlined,
  Icons.tune,
  Icons.shield_outlined
];
const _subjects = [
  'Mathématiques',
  'Physique-Chimie',
  'SVT',
  'Français',
  'Anglais',
  'Espagnol',
  'Allemand',
  'Histoire-Géographie',
  'EDHC',
  'Philosophie',
  'Arts plastiques',
  'Éducation musicale',
  'EPS'
];
const _periods = ['7 jours', '30 jours', 'Trimestre'];
const _years = ['2026–2027', '2027–2028'];
const _children = ['Profil A', 'Profil B'];

class _Sandbox {
  final values = <String, String>{};
  final records = <String, List<String>>{};
  final audit = <String>['Système · Début de démonstration'];

  final spentCodes = <String>{};
  final codeExpiry = DateTime.now().add(const Duration(minutes: 15));
  final expiry = <String, DateTime>{};
  final marks = <String, int>{};
  int revision = 1;
  int refunded = 0;
  int requests = 0;
  String submittedCourse = '';
  String acceptedCourse = 'La proportionnalité';
  String submission = '';
  String accepted = 'V1 · La proportionnalité';
}

final _demo = _Sandbox();

class _Community extends StatefulWidget {
  const _Community({super.key, required this.id, required this.go});
  final int id;
  final void Function(int) go;
  @override
  State<_Community> createState() => _CommunityState();
}

class _CommunityState extends State<_Community> {
  int get id => widget.id;
  int get group => (id - 101) ~/ 10;
  String get child => get('child', _children.first);
  String get year => get('year', _years.first);
  String get school => get('school', 'Campus Nord');
  String get scope => '$school/$year';
  String get period => get('period', _periods.first);
  String get(String k, [String fallback = '']) => _demo.values[k] ?? fallback;
  int numOf(String k, [int fallback = 0]) =>
      int.tryParse(get(k, '$fallback')) ?? -1;
  bool flag(String k, [bool fallback = false]) => get(k, '$fallback') == 'true';
  List<String> rows(String k, [List<String> seed = const []]) =>
      _demo.records.putIfAbsent(k, () => List.of(seed));
  void put(String k, Object value) => _demo.values[k] = value.toString();
  String notice = '';
  bool warning = false;
  void result(String text, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      notice = text;
      warning = error;
      if (!error) {
        final now = DateTime.now().toIso8601String().substring(0, 16);
        _demo.audit.insert(0, '$now · ${_spaces[group]} · E$id · $text');
      }
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void reject(String reason) => result(reason, error: true);
  void save(String key, Object value, String text) {
    put(key, value);
    result(text);
  }

  Future<void> confirm(String text, VoidCallback action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmer la simulation'),
        content: Text(text),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirmer')),
        ],
      ),
    );
    if (mounted && ok == true) action();
  }

  Future<void> copy(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      result('Copie dans le presse-papiers effectuée.');
    } catch (_) {
      reject('Presse-papiers indisponible. Sélectionnez le texte.');
    }
  }

  Widget field(String key, String label,
          [String initial = '', int lines = 1]) =>
      TextFormField(
        key: ValueKey(key),
        initialValue: get(key, initial),
        minLines: lines,
        maxLines: lines,
        decoration: InputDecoration(
            labelText: label, border: const OutlineInputBorder()),
        onChanged: (v) => setState(() {
          put(key, v);
          notice = '';
        }),
      );

  Widget choose(String key, String label, List<String> options) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelLarge),
          Wrap(spacing: 6, children: [
            for (final v in options)
              ChoiceChip(
                label: Text(v),
                selected: get(key, options.first) == v,
                onSelected: (_) => setState(() {
                  put(key, v);
                  notice = '';
                }),
              ),
          ]),
        ],
      );

  Widget toggle(String key, String label, [bool initial = false]) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        value: flag(key, initial),
        onChanged: (v) => setState(() {
          put(key, v);
          notice = '';
        }),
      );

  Widget action(String label, VoidCallback? fn, [bool primary = true]) =>
      primary
          ? FilledButton(onPressed: fn, child: Text(label))
          : OutlinedButton(onPressed: fn, child: Text(label));
  Widget nav(int n, [String? label]) => Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          title: Text(label ?? _titles[n - 101]),
          trailing: const Icon(Icons.arrow_forward_rounded),
          onTap: () => widget.go(n),
        ),
      );
  Widget box(String title, String details) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xffeef2ff),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Color(0xff312e81))),
          const SizedBox(height: 6),
          SelectableText(details,
              style: const TextStyle(color: Color(0xff334155), height: 1.55)),
        ]),
      );
  Widget bar(String label, int percent) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$label · $percent %'),
          const SizedBox(height: 7),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: percent / 100),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 300),
            builder: (_, v, child) =>
                LinearProgressIndicator(value: v, minHeight: 8),
          ),
        ],
      );
  Widget exportText(String text) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          box('Aperçu', text),
          const SizedBox(height: 10),
          action('Copier l’export', () => copy(text)),
        ],
      );
  Widget get periods => choose('period', 'Période', _periods);
  Widget get subject => choose('subject', 'Discipline', _subjects);

  @override
  Widget build(BuildContext context) {
    final body = switch (group) {
      0 => family(),
      1 => teachers(),
      2 => schools(),
      3 => operations(),
      _ => supervision(),
    };
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
            icon: const Icon(Icons.grid_view_rounded),
            tooltip: 'Index des écrans',
            onPressed: () => widget.go(0)),
        title: Text(_spaces[group]),
        actions: [
          IconButton(
              tooltip: 'Écran précédent',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => widget.go(id - 1)),
          IconButton(
              tooltip: 'Écran suivant',
              icon: const Icon(Icons.chevron_right),
              onPressed: () => widget.go(id + 1)),
        ],
      ),
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 80),
          children: [
            Row(children: [
              CircleAvatar(child: Icon(_icons[group])),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(_titles[id - 101],
                      style: Theme.of(context).textTheme.headlineSmall)),
            ]),
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                    'E$id · Simulation locale en mémoire. Données fictives uniquement.',
                    style: Theme.of(context).textTheme.bodySmall)),
            if (notice.isNotEmpty)
              Text(notice,
                  style: TextStyle(
                      color: warning
                          ? Colors.red.shade800
                          : Colors.teal.shade800)),
            for (final item in body)
              Padding(padding: const EdgeInsets.only(bottom: 14), child: item),
          ],
        ),
      ))),
    );
  }

  List<Widget> family() {
    final pick = choose('child', 'Profil actif', _children);
    final days = _periods.indexOf(period);
    final score = (child == _children.first ? 74 : 58) + days * 3;
    final minutes = (child == _children.first ? 130 : 90) * [1, 4, 12][days];
    final expiry = _demo.expiry[child];
    final allowed = flag('linked$child', true) &&
        flag('access$child', true) &&
        !flag('revoked') &&
        (expiry == null || expiry.isAfter(DateTime.now()));
    final showTime = flag('time$child', true);
    final showScore = flag('score$child', true);
    final overview = [
      if (showScore) 'Réussite · $score %',
      if (showTime) 'Temps · $minutes min',
      if (!showScore && !showTime) 'Aucune donnée partagée.',
    ].join('\n');
    final report =
        '$child · $period · ${get("subject", _subjects.first)}\n$overview';
    final offer = rows('familyPlan');
    final due = _demo.expiry['alert$child'];
    if ([103, 104, 105, 106].contains(id) && !allowed) {
      return [
        pick,
        box('Accès interrompu',
            'Vérifiez le lien, la session et les autorisations.'),
        nav(108),
        nav(110)
      ];
    }
    switch (id) {
      case 101:
        return [
          pick,
          periods,
          if (allowed) ...[
            box(child, overview),
            if (showScore) bar('Objectif de réussite', score),
            if (showScore &&
                score < numOf('threshold$child', 65) &&
                (due == null || due.isBefore(DateTime.now())))
              nav(105, 'Alerte · Revoir le seuil'),
            nav(103),
          ] else
            box('Aucune donnée', 'Lien suspendu ou autorisation expirée.'),
          nav(102),
          nav(106),
          nav(107),
          nav(108),
          nav(109),
          nav(110),
        ];
      case 102:
        const code = 'ECOLE26';
        return [
          pick,
          box('Invitation temporaire',
              'Code de démonstration $code · 15 minutes\n${get("request$child", "Aucune demande")}'),
          field('invite', 'Code temporaire'),
          action('Envoyer la demande', () {
            if (get('invite') != code ||
                DateTime.now().isAfter(_demo.codeExpiry) ||
                !_demo.spentCodes.add(code)) {
              reject('Code invalide, expiré ou déjà utilisé.');
              return;
            }
            save('request$child', 'En attente',
                'Demande transmise en simulation.');
          }),
          action(
              'Retirer le lien',
              () => confirm('Dissocier $child ?', () {
                    put('request$child', 'Retirée');
                    save('linked$child', false, 'Lien retiré.');
                  }),
              false),
          nav(108),
        ];
      case 103:
        return [
          pick,
          periods,
          box('Bilan de $child', overview),
          if (showScore) ...[
            bar('Calculer', score - 8),
            bar('Argumenter', score + 5)
          ],
          nav(104),
        ];
      case 104:
        return [
          pick,
          periods,
          subject,
          choose('format', 'Format', ['Texte', 'CSV']),
          action('Générer le rapport',
              () => save('report$child', report, 'Rapport généré.')),
          if (get('report$child') == report)
            exportText(get('format') == 'CSV'
                ? report.replaceAll(' · ', ',')
                : report),
          nav(109),
        ];
      case 105:
        return [
          pick,
          field('threshold$child', 'Seuil de réussite (%)', '65'),
          choose('channel$child', 'Canal', ['Application', 'Courriel']),
          choose('rate$child', 'Fréquence', ['Jour', 'Semaine']),
          if (due != null && due.isAfter(DateTime.now()))
            box('Alerte acquittée',
                'Prochaine vérification le ${due.toString().substring(0, 16)}')
          else
            action('Acquitter et temporiser', () {
              final t = numOf('threshold$child', 65);
              if (t < 0 || t > 100) {
                reject('Entrez un seuil de 0 à 100.');
                return;
              }
              _demo.expiry['alert$child'] = DateTime.now()
                  .add(Duration(days: get('rate$child') == 'Semaine' ? 7 : 1));
              result('Alerte acquittée.');
            }),
        ];
      case 106:
        return [
          pick,
          field('goal$child', 'Objectif', 'Réviser les fractions'),
          field('duration$child', 'Durée en minutes', '15'),
          choose('due$child', 'Échéance', ['Demain', 'Dans 7 jours']),
          box('Planning', get('plan$child', 'Aucun changement')),
          action('Proposer', () {
            if (numOf('duration$child', 15) < 1 ||
                get('goal$child', 'Réviser les fractions').trim().isEmpty) {
              reject('Précisez un objectif et une durée positive.');
              return;
            }
            save(
                'proposal$child',
                '${get("goal$child", "Réviser les fractions")} · ${numOf("duration$child", 15)} min · ${get("due$child", "Demain")}',
                'En attente de réponse.');
          }),
          if (get('proposal$child').isNotEmpty) ...[
            box('En attente', get('proposal$child')),
            action('Simuler l’accord', () {
              put('plan$child', get('proposal$child'));
              save('proposal$child', '', 'Objectif planifié.');
            }),
            action('Simuler le refus',
                () => save('proposal$child', '', 'Planning conservé.'), false),
          ],
        ];
      case 107:
        return [
          box('Pass famille · ${offer.length}/1',
              'Fin le 31 août 2027\n${offer.join(", ")}'),
          pick,
          action(
              'Affecter',
              offer.isNotEmpty
                  ? null
                  : () {
                      offer.add(child);
                      result('Place affectée.');
                    }),
          if (offer.contains(child))
            action('Libérer', () {
              offer.remove(child);
              result('Place libérée.');
            }),
          nav(93, 'Consulter les offres'),
        ];
      case 108:
        return [
          pick,
          box('Accès aux bilans',
              '${allowed ? "Actif" : "Inactif"} · ${get("request$child", "Accord initial simulé")}'),
          choose('days$child', 'Durée en jours', ['7', '30', '90']),
          action('Simuler un accord', () {
            if (!flag('linked$child', true) &&
                get('request$child') != 'En attente') {
              reject('Un nouveau lien est nécessaire.');
              return;
            }
            put('linked$child', true);
            put('request$child',
                'Accord simulé le ${DateTime.now().toString().substring(0, 10)}');
            _demo.expiry[child] =
                DateTime.now().add(Duration(days: numOf('days$child', 7)));
            save('access$child', true, 'Accord enregistré.');
          }),
          action(
              'Révoquer',
              () => confirm('Couper l’accès aux rapports ?',
                  () => save('access$child', false, 'Accès révoqué.')),
              false),
          nav(102),
          nav(104),
        ];
      case 109:
        return [
          pick,
          toggle('time$child', 'Partager le temps de travail', true),
          toggle('score$child', 'Partager les résultats', true),
          if (allowed)
            exportText(report)
          else
            const Text('Export indisponible.'),
        ];
      default:
        return [
          field('parent', 'Pseudonyme fictif', 'Parent 01'),
          toggle('notifications', 'Recevoir les notifications'),
          box('Session de démonstration',
              flag('revoked') ? 'Fermée' : 'Active'),
          if (flag('revoked'))
            action('Simuler une nouvelle connexion',
                () => save('revoked', false, 'Nouvelle session.'))
          else
            action(
                'Fermer la session',
                () => confirm('Révoquer la session ?',
                    () => save('revoked', true, 'Session révoquée.'))),
          nav(104),
        ];
    }
  }

  List<Widget> teachers() {
    final copies = rows('courses', ['La proportionnalité']);
    final course = get('selectedCourse', 'La proportionnalité');
    const initialBlocks = ['Situation', 'Objectif', 'Exemple', 'Quiz'];
    final blocks = rows('blocks/$course', initialBlocks);
    final questions =
        rows('questions', ['Calculer 4 × 200', 'Définir un prix unitaire']);
    final parts = rows('parts');
    final question = get('question', questions.first);
    final assignments = rows('copies', ['Copie 017', 'Copie 024']);
    final options = [get('a', '800'), get('b', '600'), get('c', '200')];
    final media = get('file', 'triangle.svg');
    final focus = get('focus', questions.first);
    final presented = 15 * (_periods.indexOf(period) + 1);
    final hits = presented - (focus == questions.first ? 3 : 7);
    final snapshot = [
      get('title/$course', course),
      for (final b in blocks)
        '$b · ${get("body/$course/$b", _defaults[b] ?? b)}',
      'Source · ${get("source/$course", "Création originale")}',
    ].join('\n');
    switch (id) {
      case 111:
        return [
          box('3ᵉ A · classe attribuée',
              '${assignments.length} copies à corriger · ${copies.length} cours'),
          for (final n in [112, 113, 114, 115, 116, 117, 118, 119, 120]) nav(n),
          nav(151, 'Consulter la bibliothèque')
        ];
      case 112:
        return [
          for (final c in List.of(copies)) ...[
            box(c,
                'Auteur 01 · Mathématiques · ${c == _demo.acceptedCourse ? _demo.accepted : "Brouillon"}'),
            Wrap(spacing: 6, children: [
              action('Éditer', () {
                put('selectedCourse', c);
                widget.go(113);
              }),
              action('Dupliquer', () {
                final duplicate = '$c · copie ${numOf("copyNo") + 1}';
                copies.add(duplicate);
                final originalBlocks = rows('blocks/$c', initialBlocks);
                rows('blocks/$duplicate', originalBlocks);
                put('source/$duplicate',
                    get('source/$c', 'Création originale'));
                for (final block in originalBlocks) {
                  put('body/$duplicate/$block',
                      get('body/$c/$block', _defaults[block] ?? block));
                }
                put('copyNo', numOf('copyNo') + 1);
                result('Brouillon distinct ajouté.');
              }, false),
              action(
                  'Archiver',
                  () => confirm('Archiver ce cours ?', () {
                        copies.remove(c);
                        if (c == course)
                          put('selectedCourse',
                              copies.isEmpty ? 'Nouveau cours' : copies.first);
                        rows('archived').add(c);
                        result('Cours archivé.');
                      }),
                  false),
            ]),
          ],
          if (rows('archived').isNotEmpty)
            box('Archives', rows('archived').join('\n')),
          nav(113),
        ];
      case 113:
        return [
          field('title/$course', 'Titre', course),
          field('source/$course', 'Source', 'Création originale'),
          for (final b in blocks)
            Card(
                key: ValueKey(b),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(children: [
                    field('body/$course/$b', b, _defaults[b] ?? b, 2),
                    Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                      for (final delta in [-1, 1])
                        IconButton(
                            tooltip: delta < 0 ? 'Monter' : 'Descendre',
                            icon: Icon(delta < 0
                                ? Icons.arrow_upward
                                : Icons.arrow_downward),
                            onPressed: () {
                              final to = blocks.indexOf(b) + delta;
                              if (to >= 0 && to < blocks.length)
                                setState(() {
                                  blocks.remove(b);
                                  blocks.insert(to, b);
                                });
                            }),
                    ]),
                  ]),
                )),
          if (!blocks.contains('LaTeX'))
            action('Ajouter une formule LaTeX',
                () => setState(() => blocks.add('LaTeX')), false),
          toggle('preview', 'Aperçu textuel'),
          if (flag('preview')) box('Vue élève', snapshot),
          action('Soumettre pour relecture', () {
            if (get('title/$course', course).trim().isEmpty ||
                get('source/$course', 'Création originale').trim().isEmpty ||
                blocks.any((b) =>
                    get('body/$course/$b', _defaults[b] ?? b).trim().isEmpty)) {
              reject('Complétez les blocs et la source.');
              return;
            }
            _demo.submission = snapshot;
            _demo.submittedCourse = course;
            result('Version soumise.');
          }),
          nav(117),
          nav(152, 'Explorer les simulations'),
        ];
      case 114:
        return [
          choose('kind', 'Format', ['QCM simple', 'Réponse courte']),
          field('prompt', 'Énoncé', 'Calculer 4 × 200'),
          if (get('kind') != 'Réponse courte') ...[
            for (var i = 0; i < 3; i++)
              field(['a', 'b', 'c'][i], 'Choix ${i + 1}', options[i]),
            choose('correct', 'Une seule bonne réponse', ['1', '2', '3']),
          ] else
            field('solution', 'Solution', '800'),
          field('points', 'Barème', '2'),
          action('Tester comme élève', () {
            if (get('prompt', 'Calculer 4 × 200').trim().isEmpty ||
                numOf('points', 2) < 1 ||
                (get('kind') == 'Réponse courte'
                    ? get('solution', '800').trim().isEmpty
                    : options.any((v) => v.trim().isEmpty) ||
                        options.map((v) => v.trim()).toSet().length != 3)) {
              reject('Vérifiez le barème et les réponses distinctes.');
              return;
            }
            save('testSnapshot', _questionState(), 'Test prêt.');
          }),
          if (get('testSnapshot') == _questionState()) ...[
            box('Test', get('prompt', 'Calculer 4 × 200')),
            if (get('kind') != 'Réponse courte')
              for (var i = 0; i < 3; i++)
                action(
                    options[i],
                    () => result(numOf('correct', 1) == i + 1
                        ? 'Exact !'
                        : 'Réessayez.'),
                    false)
            else ...[
              field('attempt', 'Votre réponse'),
              action(
                  'Vérifier',
                  () => result(get('attempt') == get('solution', '800')
                      ? 'Exact !'
                      : 'Réessayez.'))
            ],
            action('Soumettre la question', () {
              final q = get('prompt', 'Calculer 4 × 200');
              if (!questions.contains(q)) questions.add(q);
              result('Question ajoutée à la banque locale.');
            }),
          ],
          nav(115),
        ];
      case 115:
        return [
          field('minutes', 'Durée en minutes', '60'),
          field('instructions', 'Consignes', 'Justifiez vos réponses.'),
          choose('question', 'Banque de questions', questions),
          action('Ajouter au sujet', () {
            if (parts.contains(question)) {
              reject('Question déjà présente.');
              return;
            }
            parts.add(question);
            result('Question ajoutée.');
          }),
          for (final q in parts)
            ListTile(
                title: Text(q),
                trailing: IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () => setState(() => parts.remove(q)))),
          if (parts.isNotEmpty && numOf('minutes', 60) > 0)
            box('Aperçu · ${numOf("minutes", 60)} min · ${parts.length * numOf("points", 2)} pts',
                '${get("instructions", "Justifiez vos réponses.")}\n${parts.join("\n")}'),
          nav(125),
        ];
      case 116:
        return [
          field('file', 'Nom de fichier fictif', 'triangle.svg'),
          field('license', 'Licence'),
          field('alt', 'Texte alternatif'),
          field('tags', 'Mots-clés'),
          toggle('rights', 'Autorisation vérifiée'),
          action('Simuler l’import et insérer', () {
            if (media.trim().isEmpty ||
                !flag('rights') ||
                get('license').trim().isEmpty ||
                get('alt').trim().isEmpty) {
              reject(
                  'Média maintenu en brouillon. Complétez les droits et la description.');
              return;
            }
            if (!blocks.contains('Média')) blocks.add('Média');
            save(
                'body/$course/Média',
                '$media · ${get("alt")} · ${get("license")}',
                'Référence ajoutée au studio.');
          }),
          nav(113)
        ];
      case 117:
        return [
          box('Version validée', _demo.accepted),
          if (_demo.submission.isNotEmpty) ...[
            box('Soumission de l’auteur 01', _demo.submission),
            choose('reviewer', 'Identité simulée', ['Auteur 01', 'Expert 02']),
            field('opinion', 'Motif ou avis'),
            for (final approve in [true, false])
              action(approve ? 'Valider' : 'Renvoyer', () {
                if (get('reviewer') != 'Expert 02') {
                  reject(
                      'Une personne indépendante doit relire cette version.');
                  return;
                }
                if (!approve && get('opinion').trim().isEmpty) {
                  reject('Précisez le motif du retour.');
                  return;
                }
                if (approve) {
                  _demo.accepted = 'V${++_demo.revision} · ${_demo.submission}';
                  _demo.acceptedCourse = _demo.submittedCourse;
                }
                _demo.submission = '';
                result(
                    approve ? 'Validation enregistrée.' : 'Retour à l’auteur.');
              }, approve),
          ] else
            const Text('Aucune soumission en attente.'),
          nav(113),
          nav(135)
        ];
      case 118:
        return [
          if (assignments.isNotEmpty) ...[
            box(assignments.first,
                '4 × 200 = 800 F CFA\nCalcul et unité · 2 points'),
            field('note', 'Note sur 2'),
            field('comment', 'Commentaire', '', 2),
            action('Transmettre', () {
              final value = numOf('note', -1);
              if (value < 0 || value > 2) {
                reject('La note doit être comprise entre 0 et 2.');
                return;
              }
              _demo.marks[assignments.removeAt(0)] = value;
              result('Copie corrigée.');
            }),
          ] else
            const Text('Toutes les copies sont corrigées.'),
          nav(111)
        ];
      case 119:
        return [
          periods,
          choose('focus', 'Item analysé', questions.take(2).toList()),
          bar('Réussite', (100 * hits / presented).round()),
          box('Réponses présentées',
              '$hits sur $presented réussites.\nDistracteur fréquent · ${focus == questions.first ? "600" : "Le prix total"}'),
          action('Réviser la question', () {
            put('prompt', focus);
            widget.go(114);
          })
        ];
      default:
        return [
          subject,
          field('qualification', 'Qualification'),
          field('proof', 'Référence fictive privée'),
          action('Soumettre à vérification', () {
            if (get('qualification').trim().isEmpty ||
                get('proof').trim().isEmpty) {
              reject('Qualification et justificatif requis.');
              return;
            }
            result('Vérification locale demandée. Aucun fichier transmis.');
          })
        ];
    }
  }

  String _questionState() => [
        'kind',
        'prompt',
        'a',
        'b',
        'c',
        'correct',
        'points',
        'solution'
      ].map((k) => get(k)).join('|');
  static const _defaults = {
    'Situation': 'Trois mangues coûtent 600 F CFA.',
    'Objectif': 'Calculer le prix unitaire.',
    'Exemple': '600 ÷ 3 = 200',
    'Quiz': 'Combien coûtent quatre mangues ?',
    'LaTeX': r'\frac{600}{3}=200'
  };

  List<Widget> schools() {
    final units = rows('units$scope', ['3A', '3B']);
    final archived = rows('archived$scope');
    final active = units.where((v) => !archived.contains(v)).toList();
    final group = get('unit$scope', '3A');
    final unit = choose('unit$scope', 'Classe', active);
    final enrolled = rows('students$scope', ['EL01', 'EL02', 'EL03']);
    final grades = {'EL01': '15', 'EL02': 'Absent', 'EL03': '0'};
    final members =
        enrolled.where((v) => get('$scope/$v', '3A') == group).toList();
    final report = [
      '$school · $year · $period · $group',
      for (final v in members) '$v · ${grades[v] ?? "Non évalué"}',
    ].join('\n');
    final licenses = rows('license$scope');
    final csv = get('csv', 'EL04,3A\nEL05,3B').trim();
    final lines = csv.split('\n').map((l) => l.trim().split(',')).toList();
    final selected = choose('school', 'École', ['Campus Nord', 'Campus Sud']);
    final years = choose('year', 'Année', _years);
    final code = get('code$scope').trim().toUpperCase();
    final pupil = get('student$scope', 'EL01').trim().toUpperCase();
    final email = get('email$scope').trim().toLowerCase();
    final planned = get('exam$scope', 'Non planifiée');
    final status = box(get('name$school', school), year);
    if (active.isEmpty && ![121, 122, 130].contains(id))
      return [status, nav(122, 'Créer une classe')];
    switch (id) {
      case 121:
        return [
          selected,
          years,
          box(get('name$school', school),
              '${enrolled.length} élèves · ${active.length} classes\n${licenses.length}/2 licences affectées'),
          bar('Copies notées', (200 / enrolled.length).round()),
          for (final n in [122, 123, 124, 125, 126, 127, 128, 129, 130]) nav(n)
        ];
      case 122:
        return [
          status,
          years,
          field('code$scope', 'Code de classe'),
          choose('serie$scope', 'Série', ['Collège', 'A', 'C', 'D']),
          field('head$scope', 'Responsable', 'Prof 01'),
          action('Créer la classe', () {
            if (!RegExp(r'^[A-Z0-9-]+$').hasMatch(code) ||
                units.contains(code)) {
              reject('Code invalide ou déjà utilisé cette année.');
              return;
            }
            units.add(code);
            put('unit$scope', code);
            save('head$scope/$code', get('head$scope', 'Prof 01'),
                'Classe créée.');
          }),
          for (final c in active)
            ListTile(
                title: Text(c),
                subtitle: Text(get('head$scope/$c', 'Prof 01')),
                trailing: IconButton(
                    icon: const Icon(Icons.archive_outlined),
                    tooltip: 'Archiver',
                    onPressed: () => confirm('Archiver $c ?', () {
                          archived.add(c);
                          active.remove(c);
                          if (active.isNotEmpty)
                            put('unit$scope', active.first);
                          result('Classe archivée.');
                        }))),
          nav(123)
        ];
      case 123:
        return [
          status,
          unit,
          field('student$scope', 'Identifiant interne', 'EL01'),
          action(enrolled.contains(pupil) ? 'Transférer' : 'Inscrire', () {
            if (!RegExp(r'^[A-Z0-9-]+$').hasMatch(pupil)) {
              reject('Identifiant requis.');
              return;
            }
            if (!enrolled.contains(pupil)) {
              enrolled.add(pupil);
            } else {
              rows('history$scope/$pupil').add(get('$scope/$pupil', '3A'));
            }
            save('$scope/$pupil', group, 'Inscription active dans $group.');
          }),
          box('Classe $group',
              members.isEmpty ? 'Aucun élève' : members.join(', ')),
          box('Historique de $pupil', rows('history$scope/$pupil').join(' → ')),
          nav(126)
        ];
      case 124:
        return [
          status,
          unit,
          field('email$scope', 'Courriel fictif'),
          subject,
          choose('role$scope', 'Fonction', ['Professeur', 'Coordinateur']),
          box('Accès local', get('staff$scope/$email', 'Non attribué')),
          action('Inviter', () {
            if (!email.contains('@')) {
              reject('Courriel invalide.');
              return;
            }
            save(
                'staff$scope/$email', 'Invité · $group', 'Invitation simulée.');
          }),
          action(
              'Suspendre',
              email.isEmpty
                  ? null
                  : () => confirm(
                      'Retirer les droits locaux ?',
                      () => save('staff$scope/$email', 'Suspendu',
                          'Accès local retiré.')),
              false)
        ];
      case 125:
        return [
          status,
          unit,
          field('subject$scope', 'Sujet', 'Test de calcul'),
          field('slot$scope', 'Horaire', '08:30'),
          toggle('extra$scope', 'Temps supplémentaire'),
          box('Évaluation', planned),
          action(
              'Planifier',
              () => save(
                  'exam$scope',
                  'Planifiée · $group · ${get("slot$scope", "08:30")}',
                  'Planification enregistrée.')),
          if (planned.startsWith('Planifiée')) ...[
            action('Notifier la classe', () => result('Notification simulée.')),
            action(
                'Annuler',
                () =>
                    save('exam$scope', 'Annulée', 'Nouveaux départs bloqués.'),
                false),
          ],
          action(
              'Simuler le départ',
              planned.startsWith('Planifiée')
                  ? () => result('Épreuve démarrée.')
                  : null,
              false)
        ];
      case 126:
        return [
          status,
          unit,
          choose('filter', 'Afficher', ['Tout', 'Absences', 'Notes']),
          field('coefficient$scope', 'Coefficient', '1'),
          for (final p in members)
            if ((get('filter') != 'Absences' || grades[p] == 'Absent') &&
                (get('filter') != 'Notes' ||
                    int.tryParse(grades[p] ?? '') != null))
              ListTile(
                  title: Text(p),
                  subtitle: Text(grades[p] ?? 'Non évalué'),
                  onTap: () => save(
                      'check$scope', '$p · ${grades[p]}', 'Détail ouvert.')),
          if (members.any((v) => get('check$scope').startsWith('$v ·')))
            box('Copie', get('check$scope')),
          nav(127)
        ];
      case 127:
        return [
          status,
          periods,
          unit,
          choose('format', 'Format', ['Texte', 'CSV']),
          exportText(
              get('format') == 'CSV' ? report.replaceAll(' · ', ',') : report)
        ];
      case 128:
        return [
          status,
          field('csv', 'CSV · identifiant,classe', 'EL04,3A\nEL05,3B', 4),
          action('Simuler', () {
            if (lines.any((v) =>
                v.length != 2 ||
                !RegExp(r'^[A-Z0-9-]+$').hasMatch(v.first) ||
                !active.contains(v.last))) {
              reject('Vérifiez les identifiants et les classes actives.');
              return;
            }
            save('simulation$scope', csv, 'Colonnes valides.');
          }),
          if (get('simulation$scope') == csv && csv.isNotEmpty) ...[
            box('Aperçu', csv),
            action('Confirmer', () {
              final before = enrolled.length;
              for (final line in lines) {
                if (!enrolled.contains(line.first)) {
                  enrolled.add(line.first);
                  put('$scope/${line.first}', line.last);
                }
              }
              result('${enrolled.length - before} nouvelle(s) inscription(s).');
            }),
          ],
          nav(123)
        ];
      case 129:
        return [
          status,
          box('Fin le 31 août 2027', '${licenses.length} / 2 places utilisées'),
          for (final v in enrolled)
            ListTile(
                title: Text(v),
                trailing: TextButton(
                    onPressed: () {
                      if (licenses.remove(v)) {
                        result('Place libérée.');
                        return;
                      }
                      if (licenses.length >= 2) {
                        reject('Quota atteint.');
                        return;
                      }
                      licenses.add(v);
                      result('Licence affectée.');
                    },
                    child: Text(licenses.contains(v) ? 'Libérer' : 'Affecter')))
        ];
      default:
        return [
          selected,
          years,
          field('schoolName$school', 'Nom', school),
          field('logo$school', 'Initiales du logo', 'CN'),
          field('contact$school', 'Contact fictif'),
          box(get('schoolName$school', school),
              '${get("logo$school", "CN")} · $year · ${get("contact$school")}'),
          action(
              'Enregistrer',
              () => save('name$school', get('schoolName$school', school),
                  'Fiche mise à jour.')),
          nav(121)
        ];
    }
  }

  List<Widget> operations() {
    final roles = rows('roles', ['Lecteur', 'Relecteur']);
    final role = get('role', roles.first);
    final users = {'Compte A': 'Parent', 'Compte B': 'Enseignant'};
    final paid = 1500;
    final balance = paid - _demo.refunded;
    final ledger = rows('ledger', ['R01 · Vente · +1500 FCFA']);
    final ticket = get('ticket', 'Ouvert');
    final status = get('moderation', 'En attente');
    final visibility = get('publication', 'Non programmée');
    final audience = flag('consent', true) ? 2 : 1;
    switch (id) {
      case 131:
        return [
          periods,
          box('Files · $period',
              '${ticket == "Clos" ? 0 : 1} ticket actif · ${status == "En attente" ? 1 : 0} signalement en attente'),
          nav(140, 'Ticket · $ticket'),
          nav(136, 'Modération · $status'),
          nav(137, 'Anomalie · écart de 50 FCFA'),
          for (final n in [132, 133, 134, 135, 138, 139]) nav(n)
        ];
      case 132:
        return [
          field('find', 'Rechercher un compte'),
          choose('roleFilter', 'Rôle', ['Tous', ...users.values]),
          field('reason', 'Motif de suspension'),
          for (final e in users.entries)
            if (e.key.toLowerCase().contains(get('find').toLowerCase()) &&
                (get('roleFilter', 'Tous') == 'Tous' ||
                    get('roleFilter') == e.value)) ...[
              box(e.key, '${e.value} · ${get(e.key, "Actif")}'),
              action(get(e.key) == 'Suspendu' ? 'Réactiver' : 'Suspendre', () {
                final active = get(e.key) != 'Suspendu';
                if (active && get('reason').trim().isEmpty) {
                  reject('Motif obligatoire.');
                  return;
                }
                confirm(
                    'Modifier le statut de ${e.key} ?',
                    () => save(e.key, active ? 'Suspendu' : 'Actif',
                        '${e.key} · ${active ? "Suspension · ${get("reason")}" : "Réactivation"}'));
              }),
            ],
          nav(147)
        ];
      case 133:
        return [
          choose('role', 'Modèle', roles),
          field('roleName', 'Nouveau libellé'),
          choose('roleScope', 'Périmètre', ['École', 'Classe']),
          action('Cloner le modèle', () {
            final name = get('roleName').trim();
            if (name.isEmpty || roles.contains(name)) {
              reject('Libellé manquant ou déjà utilisé.');
              return;
            }
            roles.add(name);
            put('role', name);
            save('role/$name', get('role/$role', 'Lecture'),
                'Copie créée sans modifier le modèle.');
          }),
          nav(134)
        ];
      case 134:
        return [
          choose('role', 'Rôle', roles),
          toggle('read/$role', 'Cours · lire', true),
          toggle('edit/$role', 'Cours · éditer'),
          toggle('grant/$role', 'Comptes · administrer (hors périmètre)'),
          box('Comparaison',
              'Actuel · ${get("role/$role", "Lecture")}\nProposé · ${rights(role)}'),
          action('Confirmer', () {
            if (roles.take(2).contains(role)) {
              reject('Clonez ce modèle système.');
              return;
            }
            if (flag('grant/$role')) {
              reject('Délégation hors périmètre interdite.');
              return;
            }
            confirm('Appliquer les droits proposés ?',
                () => save('role/$role', rights(role), 'Matrice mise à jour.'));
          }),
          nav(133)
        ];
      case 135:
        return [
          box('Version validée', _demo.accepted),
          box('Diffusion', visibility),
          choose('audience', 'Visibilité', ['Classe', 'École']),
          field('date', 'Date de publication', '2027-01-15'),
          action('Programmer la version validée', () {
            final date = DateTime.tryParse(get('date', '2027-01-15'));
            if (date == null) {
              reject('Date invalide.');
              return;
            }
            save(
                'publication',
                'V${_demo.revision} · ${get("date", "2027-01-15")} · ${get("audience", "Classe")}',
                'Publication programmée en simulation.');
          }),
          action(
              'Retirer',
              () => confirm('Retirer la version ?',
                  () => save('publication', 'Retirée', 'Diffusion suspendue.')),
              false),
          nav(117)
        ];
      case 136:
        return [
          box('Signalement 01 · $status',
              'Message public simulé · « Découvrez mon lien commercial »\nMotif · publicité'),
          choose('urgency', 'Urgence', ['Normale', 'Haute']),
          for (final v in ['Masqué', 'Escaladé', 'Rétabli'])
            action(
                'Décider · $v',
                () => confirm('Statut $v ?',
                    () => save('moderation', v, 'Signalement · $v')),
                v == 'Masqué')
        ];
      case 137:
        return [
          box('Référence R01',
              'Payé · $paid FCFA\nPrestataire · 1450 FCFA\nÉcart · 50 FCFA\nReste remboursable · $balance FCFA'),
          field('refund', 'Demande en FCFA'),
          action('Soumettre à approbation', () {
            final n = numOf('refund');
            if (n < 1 || n > paid - _demo.refunded) {
              reject('Montant invalide ou supérieur au solde.');
              return;
            }
            _demo.refunded += n;
            result('Demande de $n FCFA réservée en simulation.');
          }),
          nav(138)
        ];
      case 138:
        final report = [
          'Période · $period',
          'Référence · R01',
          ...ledger.where((l) => l.contains(
              get('category', 'Tout') == 'Tout' ? '' : get('category')))
        ].join('\n');
        return [
          periods,
          choose('category', 'Catégorie', ['Tout', 'Vente', 'Correction']),
          exportText(report),
          field('evidence', 'Référence de justificatif'),
          action(
              'Contrepasser R01',
              ledger.length != 1
                  ? null
                  : () {
                      if (get('evidence').trim().isEmpty) {
                        reject('Justificatif requis.');
                        return;
                      }
                      confirm('Créer une écriture inverse ?', () {
                        ledger.add('C01 · Correction R01 · -1500 FCFA');
                        result('Vente initiale conservée.');
                      });
                    })
        ];
      case 139:
        return [
          toggle('consent', 'Accord du second destinataire', true),
          choose('campaign', 'Canal', ['Application', 'Courriel']),
          field('sendAt', 'Date', '2027-01-15'),
          field('message', 'Message', 'Un nouveau cours est disponible.', 2),
          box('Aperçu · $audience destinataire(s)',
              '${get("message", "Un nouveau cours est disponible.")}\n${get("campaignStatus", "Brouillon")}'),
          action('Planifier', () {
            if (get('message', 'Un nouveau cours est disponible.')
                    .trim()
                    .isEmpty ||
                DateTime.tryParse(get('sendAt', '2027-01-15')) == null) {
              reject('Vérifiez le texte et la date.');
              return;
            }
            save('campaignStatus', 'Planifiée',
                'Audience recalculée avant chaque envoi simulé.');
          }),
          action('Annuler',
              () => save('campaignStatus', 'Annulée', 'Envoi annulé.'), false)
        ];
      default:
        return [
          box('Ticket T01 · $ticket', 'Je ne retrouve plus mon cours.'),
          choose('priority', 'Priorité', ['Standard', 'Urgente']),
          choose('agent', 'Responsable', ['Agent 01', 'Agent 02']),
          action(
              'Affecter',
              () => save('ticket', 'Confié à ${get("agent", "Agent 01")}',
                  'Responsable affecté.')),
          field('private', 'Note interne'),
          field('answer', 'Réponse publique', '', 2),
          box('Aperçu demandeur', get('sent', 'Aucune réponse')),
          action('Répondre et clôturer', () {
            if (get('answer').trim().isEmpty) {
              reject('Précisez la réponse.');
              return;
            }
            put('sent', get('answer'));
            save('ticket', 'Clos', 'Réponse simulée.');
          }),
          if (ticket == 'Clos')
            action('Rouvrir', () => save('ticket', 'Ouvert', 'Ticket rouvert.'))
        ];
    }
  }

  String rights(String role) => [
        if (flag('read/$role', true)) 'Lecture',
        if (flag('edit/$role')) 'Édition',
        if (flag('grant/$role')) 'Administration',
      ].join(', ');

  List<Widget> supervision() {
    final countries = rows('countries', ['CI', 'SN']);
    final country = get('country', 'CI');
    final series = rows('series', ['A', 'C', 'D']);
    final seriesCode = get('seriesCode', 'A');
    final weights = rows('weights');
    final metrics =
        (countries.indexOf(country) + 1) * (_periods.indexOf(period) + 1);
    final item =
        '${get("exam", "BAC")} · $seriesCode · $year · ${get("subject", _subjects.first)}';
    final coeff = numOf('weight', 2);
    final budget = numOf('budget', 100);
    final quota = numOf('quota', 10);
    final stale = flag('offline');
    final version = numOf('reference', 1);
    final attempt = get('running', 'Aucune session');
    final territory = get('codeCountry').trim().toUpperCase();
    switch (id) {
      case 141:
        return [
          choose('country', 'Pays', countries),
          periods,
          box('Activité · $country · $period',
              '${metrics * 712} sessions\n${metrics * 3200} FCFA de coût IA\n${metrics * 70000} FCFA de recettes\n$metrics incident(s)'),
          for (final n in [142, 143, 144, 145, 146, 147, 148, 149, 150]) nav(n)
        ];
      case 142:
        return [
          field('codeCountry', 'Code pays'),
          field('currency', 'Devise', 'XOF'),
          field('zone', 'Fuseau', 'Africa/Abidjan'),
          field('language', 'Langue', 'Français'),
          action('Créer le territoire', () {
            if (!RegExp(r'^[A-Z]{2}$').hasMatch(territory) ||
                countries.contains(territory)) {
              reject('Code à deux lettres unique requis.');
              return;
            }
            countries.add(territory);
            save(
                'settings$territory',
                '${get("currency", "XOF")} · ${get("zone", "Africa/Abidjan")} · ${get("language", "Français")}',
                'Territoire ajouté.');
          }),
          for (final c in countries)
            toggle('active$c',
                '$c · ${get("settings$c", "XOF · UTC · Français")}', true),
          nav(141)
        ];
      case 143:
        return [
          field('refSource', 'Source pédagogique'),
          choose('year', 'Millésime', _years),
          choose('cycle', 'Cycle', ['Collège', 'Lycée']),
          field('skill', 'Compétence'),
          box('Version $version',
              get('ref$version', 'Référence de démonstration')),
          box('Projet V${version + 1}',
              '${get("refSource")} · $year · ${get("cycle", "Collège")} · ${get("skill")}'),
          action(
              'Démarrer une session',
              () => save('running', 'Session associée à V$version',
                  'Référentiel figé.')),
          box('Session en cours', attempt),
          action('Publier la version', () {
            if (get('refSource').trim().isEmpty ||
                get('skill').trim().isEmpty) {
              reject('Source et compétence requises.');
              return;
            }
            put('ref${version + 1}',
                '${get("refSource")} · $year · ${get("cycle", "Collège")} · ${get("skill")}');
            save('reference', version + 1,
                'Nouvelle version publiée localement.');
          })
        ];
      case 144:
        return [
          field('newSeries', 'Code de série'),
          subject,
          field('options', 'Options'),
          choose('year', 'Année de validité', _years),
          action('Associer', () {
            final code = get('newSeries').trim().toUpperCase();
            if (code.isEmpty || series.contains(code)) {
              reject('Code vide ou déjà affecté.');
              return;
            }
            series.add(code);
            save(
                'series$code',
                '${get("subject", _subjects.first)} · ${get("options")} · $year',
                'Série ajoutée.');
          }),
          for (final code in series)
            ListTile(
                title: Text(code),
                subtitle: Text(get('series$code', 'Série de démonstration')),
                trailing: flag('closed$code')
                    ? const Text('Archive')
                    : IconButton(
                        tooltip: 'Archiver',
                        icon: const Icon(Icons.archive_outlined),
                        onPressed: () =>
                            save('closed$code', true, 'Série archivée.'))),
          nav(145)
        ];
      case 145:
        return [
          choose('exam', 'Examen', ['BAC', 'BEPC']),
          choose('seriesCode', 'Série', series),
          choose('year', 'Année', _years),
          subject,
          field('weight', 'Coefficient', '2'),
          box(
              'Simulation · 12/20',
              coeff > 0
                  ? '${12 * coeff} / ${20 * coeff} points'
                  : 'Coefficient invalide'),
          action('Soumettre à validation', () {
            if (coeff < 1 ||
                weights.any((w) => w.startsWith('$item =')) ||
                flag('closed$seriesCode')) {
              reject(
                  'Coefficient positif, série active et combinaison unique requis.');
              return;
            }
            weights.add('$item = $coeff');
            result('Pondération soumise.');
          }),
          box('Demandes', weights.join('\n'))
        ];
      case 146:
        return [
          choose('model', 'Modèle fictif', ['A', 'B']),
          field('budget', 'Budget FCFA', '100'),
          field('quota', 'Appels maximum', '10'),
          choose('fallback', 'Repli', ['Aide locale', 'Pause']),
          box('Consommation simulée',
              '${_demo.requests} appels · ${_demo.requests * 10} FCFA'),
          action('Tester avec des données fictives', () {
            if (_demo.requests >= quota || (_demo.requests + 1) * 10 > budget) {
              put('aiStatus', false);
              reject('Limite atteinte · ${get("fallback", "Aide locale")}');
              return;
            }
            _demo.requests++;
            save('testedModel', get('model', 'A'),
                'Test réussi · aucun appel réseau.');
          }),
          action(
              'Activer en simulation',
              get('testedModel') == get('model', 'A') &&
                      _demo.requests < quota &&
                      (_demo.requests + 1) * 10 <= budget
                  ? () => save('aiStatus', true, 'Modèle actif en simulation.')
                  : null)
        ];
      case 147:
        final cutoff = DateTime.now()
            .subtract(Duration(days: [7, 30, 90][_periods.indexOf(period)]));
        final logs = _demo.audit.where((e) =>
            e.toLowerCase().contains(get('query').toLowerCase()) &&
            (!e.contains(' · E') ||
                DateTime.tryParse(e.split(' · ').first)?.isAfter(cutoff) ==
                    true));
        return [
          periods,
          field('query', 'Acteur, action ou référence'),
          exportText(logs.join('\n'))
        ];
      case 148:
        return [
          box('Alerte de connexion',
              'Session parent · ${flag("revoked") ? "Révoquée" : "Active"}'),
          toggle('mfa', 'Second facteur validé en simulation'),
          field('verify', 'Saisir RÉVOQUER pour confirmer'),
          action(
              'Révoquer',
              flag('revoked')
                  ? null
                  : () {
                      if (!flag('mfa') || get('verify') != 'RÉVOQUER') {
                        reject('Confirmation renforcée requise.');
                        return;
                      }
                      confirm('Fermer la session parent ?',
                          () => save('revoked', true, 'Session rejetée.'));
                    }),
          nav(104, 'Tester l’accès au rapport')
        ];
      case 149:
        return [
          box('Instantané de démonstration',
              '${DateTime.now().toString().substring(0, 10)} · restauration isolée'),
          choose('retention', 'Rétention', ['7 jours', '30 jours']),
          toggle('corrupt', 'Simuler une corruption'),
          action('Tester la restauration', () {
            final values = Map.of(_demo.values);
            if (flag('corrupt')) values.clear();
            if (values.length != _demo.values.length) {
              reject('Contrôle échoué. Données source intactes.');
              return;
            }
            result('Copie isolée vérifiée · ${values.length} paramètres.');
          })
        ];
      default:
        return [
          toggle('offline', 'Interrompre le flux de démonstration'),
          box(stale ? 'Mesures périmées' : 'Mesures simulées',
              '${stale ? get("last", "Dernier relevé indisponible") : DateTime.now().toString().substring(0, 19)}\nLatence · 280 ms\nErreurs · 3 %\nFile · 42 tâches'),
          bar('Capacité occupée', 84),
          if (!stale)
            action(
                'Actualiser',
                () => save('last', DateTime.now().toString().substring(0, 19),
                    'Relevé actualisé.')),
          ExpansionTile(title: const Text('Alerte de capacité'), children: [
            const Text('Le taux d’occupation dépasse 80 %.'),
            action(
                flag('ack') ? 'Acquittée' : 'Acquitter',
                flag('ack')
                    ? null
                    : () => save('ack', true, 'Alerte acquittée.')),
          ])
        ];
    }
  }
}
