part of 'community.dart';

/// One local plan. Store aggregate counts, never a roster or individual marks.
extension OfflineSchool on _CommunityState {
  List<Widget> schoolLocal() {
    const prefix = 'schoolLocal/';
    const goals = [
      'Découvrir une notion',
      'Appliquer une méthode',
      'Corriger une erreur',
      'Réviser avant une épreuve'
    ];
    const formats = [
      'Résoudre un exercice',
      'Analyser un document',
      'Comparer deux solutions',
      'Créer un quiz'
    ];
    const roles = [
      'Animation',
      'Prise de notes',
      'Restitution',
      'Gestion du temps'
    ];
    const levels = ['3e · BEPC', 'Terminale · BAC'];
    Widget jump(int page) => nav(page, schoolLabels[page]);
    Widget number(String key, String label, int initial) => TextFormField(
          key: ValueKey(key),
          initialValue: get(key, '$initial'),
          decoration: InputDecoration(
              labelText: label, border: const OutlineInputBorder()),
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(3)
          ],
          onChanged: (v) => localChange(() {
            put(key, v);
            notice = '';
          }),
        );
    final n = numOf('localHeadcount', 24);
    final cap = numOf('localGroup', 4);
    final valid = n >= 1 && n <= 500 && cap >= 1 && cap <= n;
    final groups = valid ? (n + cap - 1) ~/ cap : 0;
    final base = valid ? n ~/ groups : 0;
    final large = valid ? n % groups : 0;
    int size(int i) => base + (i <= large ? 1 : 0);
    String group(int i) {
      final first = (i - 1) * base + (i - 1).clamp(0, large) + 1;
      return 'Groupe $i · places $first à ${first + size(i) - 1}';
    }

    final recap = valid
        ? '$n participants · $groups groupes de $cap au maximum.'
        : 'Prévoyez de 1 à 500 participants et une taille de groupe comprise entre 1 et l’effectif.';
    final objective = [
      get('${prefix}level', levels.first),
      get('${prefix}subject', _subjects.first),
      get('${prefix}goal', goals.first),
      get('${prefix}format', formats.first)
    ].join(' · ');
    final duration = numOf('localDuration', 45);
    final minutes = duration ~/ 5;
    final timing = duration < 5 || duration > 480
        ? null
        : [
            '0 à $minutes min · Rappel des prérequis',
            '$minutes à ${duration - minutes} min · ${get('${prefix}format', formats.first)}',
            '${duration - minutes} à $duration min · Restitution et correction',
          ].join('\n');
    final assessed = numOf('${prefix}assessed', 0);
    final passed = numOf('${prefix}passed', 0);
    final resultsValid =
        assessed >= 0 && assessed <= n && passed >= 0 && passed <= assessed;
    final summary = !resultsValid
        ? 'Vérifiez que les réussites ne dépassent pas les copies évaluées et que celles-ci ne dépassent pas l’effectif.'
        : assessed == 0
            ? 'Aucune copie évaluée.'
            : '$passed réussites sur $assessed copies · ${(100 * passed / assessed).toStringAsFixed(1).replaceAll(".", ",")} %\n${assessed - passed} copies à reprendre · ${n - assessed} participants non évalués.';
    final seats = numOf('${prefix}seats', 30);
    final capacity = seats < 1 || seats > 500
        ? null
        : '${(n + seats - 1) ~/ seats} séance(s) de $seats places au maximum · ${(n - 1) % seats + 1} participants à la dernière séance.';
    final handouts = flag('${prefix}shared', true) ? groups : n;
    final equipment =
        '$handouts fiches de travail · ${flag('${prefix}scratch', true) ? n : 0} feuilles de brouillon · ${flag('${prefix}guide') ? groups : 0} corrigés de groupe.';
    if (id == 121)
      return [
        number('localHeadcount', 'Nombre de participants', 24),
        number('localGroup', 'Taille maximale du groupe', 4),
        box(valid ? 'Organisation locale' : 'Vérifier la saisie', recap),
        const Text(
            'La fiche se conserve sur cet appareil. Seuls les effectifs sont nécessaires.'),
        for (final page in schoolLabels.keys.skip(1)) jump(page),
        nav(111, 'Studio local'),
      ];
    if (!valid && id != 130)
      return [box('Effectif à vérifier', recap), jump(121)];
    switch (id) {
      case 122:
        return [
          choose('${prefix}level', 'Niveau', levels),
          choose('${prefix}subject', 'Discipline', _subjects),
          choose('${prefix}goal', 'Objectif', goals),
          choose('${prefix}format', 'Travail demandé', formats),
          box('Consigne de départ', objective),
          jump(125),
          nav(115, 'Composer une activité'),
        ];
      case 123:
        final list = [for (var i = 1; i <= groups; i++) group(i)].join('\n');
        return [
          box('Groupes équilibrés',
              'Numérotez les places de 1 à $n.\n${large > 0 ? "$large groupe(s) de ${base + 1} et " : ""}${groups - large} groupe(s) de $base.'),
          action('Copier la répartition', () => copy(list)),
          jump(121),
          jump(124),
          SelectableText(list),
        ];
      case 124:
        final i = numOf('${prefix}team', 1);
        final turn = numOf('${prefix}turn', 1);
        final ok = i >= 1 && i <= groups && turn >= 1 && turn <= 999;
        return [
          number('${prefix}team', 'Groupe de 1 à $groups', 1),
          Text('Tour $turn'),
          if (ok) ...[
            box(
                group(i),
                [
                  for (final role in roles.indexed)
                    '${role.$2} · place ${(i - 1) * base + (i - 1).clamp(0, large) + 1 + (turn - 1 + role.$1) % size(i)}'
                ].join('\n')),
            const Text(
                'Les rôles tournent à chaque tour. Dans un petit groupe, une même place peut cumuler plusieurs rôles.'),
            action(
                'Revenir au premier tour',
                turn > 1
                    ? () => save('${prefix}turn', 1, 'Premier tour')
                    : null,
                false),
            action(
                'Tour suivant',
                turn < 999
                    ? () => save('${prefix}turn', turn + 1, 'Tour ${turn + 1}')
                    : null),
          ] else
            const Text(
                'Choisissez un groupe existant et un numéro de tour valide.'),
          jump(123),
        ];
      case 125:
        return [
          number('localDuration', 'Durée en minutes', 45),
          box('Déroulement proposé',
              timing ?? 'Saisissez une durée de 5 à 480 minutes.'),
          if (timing != null)
            action('Copier le déroulement', () => copy('$objective\n$timing')),
          jump(122),
          jump(128),
        ];
      case 126:
        return [
          box('Critère commun',
              'Sur $n participants, comptez les copies qui atteignent le seuil choisi. Aucun nom ni résultat individuel.'),
          choose('${prefix}threshold', 'Seuil de réussite',
              ['10/20', '12/20', '14/20']),
          number('${prefix}assessed', 'Copies évaluées', 0),
          number('${prefix}passed', 'Copies au seuil ou au-dessus', 0),
          box('Contrôle des effectifs', summary),
          if (resultsValid) jump(127),
        ];
      case 127:
        return [
          box('Seuil de réussite · ${get('${prefix}threshold', '10/20')}',
              summary),
          if (resultsValid && assessed > 0) ...[
            bar('Participation', (100 * assessed / n).round()),
            bar('Réussite parmi les copies évaluées',
                (100 * passed / assessed).round()),
            choose('${prefix}next', 'Suite à donner', [
              'Correction collective',
              'Atelier de reprise',
              'Exercice de transfert'
            ]),
            action(
                'Copier le bilan',
                () => copy(
                    '$objective\nSeuil · ${get('${prefix}threshold', '10/20')}\n$summary\n${get('${prefix}next', 'Correction collective')}')),
          ],
          jump(126),
          jump(130),
        ];
      case 128:
        return [
          box('Pour toute la classe', recap),
          toggle('${prefix}shared',
              'Une fiche par groupe au lieu d’une par personne', true),
          toggle('${prefix}scratch', 'Brouillon individuel', true),
          toggle('${prefix}guide', 'Un corrigé par groupe'),
          box('Liste de préparation', equipment),
          action('Copier la liste', () => copy(equipment)),
          jump(129),
        ];
      case 129:
        return [
          number('${prefix}seats', 'Places disponibles', 30),
          box('Accueil de $n participants',
              capacity ?? 'Prévoyez de 1 à 500 places.'),
          if (capacity != null && seats < n)
            const Text(
                'Si la classe est divisée, préparez les groupes séparément pour chaque séance.'),
          jump(121),
          jump(130),
        ];
      default:
        final ready = valid && timing != null && capacity != null;
        final sheet = [
          objective,
          recap,
          if (timing != null) timing,
          equipment,
          if (capacity != null) capacity
        ].join('\n\n');
        return [
          if (ready)
            exportText(sheet)
          else
            box('Fiche à compléter',
                'Vérifiez l’effectif, la durée et les places disponibles.'),
          jump(121),
          jump(125),
          jump(129),
          action(
              'Réinitialiser la séance',
              () => confirm(
                      'Effacer les paramètres et résultats de cette séance sur cet appareil ?',
                      () {
                    _demo.values.removeWhere((k, _) =>
                        k.startsWith(prefix) ||
                        const [
                          'localHeadcount',
                          'localGroup',
                          'localDuration',
                          'localTopic',
                          'localInstructions'
                        ].contains(k));
                    result('Séance réinitialisée.');
                  }),
              false),
        ];
    }
  }
}
