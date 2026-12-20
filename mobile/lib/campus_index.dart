import 'school_labels.dart' show schoolLabels;
import 'family_labels.dart' show familyLabels;
import 'audit_labels.dart' show auditLabels;
import 'review_labels.dart' show reviewLabels;
import 'help_labels.dart' show helpLabels;
import 'design.dart';
import 'package:flutter/material.dart';
import 'catalog.dart';
import 'api_config.dart' show offline;

const offlineLabels = <int, String>{
  1: 'Démarrage',
  3: 'Profil local',
  4: 'Configurer mes révisions',
  5: 'Confidentialité locale',
  6: 'Retrouver mes activités',
  57: 'Question écrite',
  70: 'Note de relecture',
  71: 'Mes records',
  72: 'Mes disciplines',
  73: 'Mes activités',
  74: 'Mes parcours',
  100: 'Aide hors ligne',
  111: 'Studio local',
  24: 'Animations scientifiques',
  26: 'Tous les documents numérisés',
  51: 'Guide des cours',
  52: 'Questions sur mes cours',
  53: 'Guides par matière',
  54: 'Photo d’un énoncé',
  55: 'Relire ma transcription',
  56: 'Analyse de texte',
  58: 'Archives du guide',
  59: 'Passages cités',
  60: 'Préférences du guide',
  86: 'Laboratoire de sciences',
  87: 'Simulations interactives',
};

String _label(int i) {
  if (!offline) return connectedLabels[i] ?? titles[i - 1];
  return helpLabels[i] ??
      familyLabels[i] ??
      reviewLabels[i] ??
      schoolLabels[i] ??
      auditLabels[i] ??
      offlineLabels[i] ??
      titles[i - 1];
}

String _group(int i) => offline
    ? switch (i) {
        0 => 'Premiers pas',
        5 => 'Guide de révision',
        9 => 'Accès gratuit et assistance',
        13 => 'Administration locale',
        14 => 'Outils de gestion locale',
        _ => groups[i],
      }
    : (i == 7 ? 'Défis et progression' : groups[i]);

const connectedLabels = <int, String>{
  5: 'Code de récupération',
  54: 'Photo et transcription',
  55: 'Lecture de texte',
  56: 'Documents du guide',
  69: 'Correction de ma session',
  24: 'Ressources vidéo',
  25: 'Lecture audio',
  51: 'Guide de révision',
  52: 'Questions sur mes cours',
  53: 'Guides par matière',
  61: 'Examens blancs',
  71: 'Mes records',
  72: 'Mes disciplines',
  73: 'Mes activités',
  74: 'Mes parcours',
  86: 'Laboratoire de sciences',
  87: 'Simulations interactives',
  98: 'Inviter un camarade',
  107: 'Droits et offre familiale',
  120: 'Mon rôle enseignant',
  128: 'Effectifs et export CSV',
  129: 'Capacité des classes',
  132: 'Comptes et sessions',
  133: 'Rôles des classes',
  134: 'Autorisations des services',
  137: 'Totaux de paiement',
  139: 'Campagnes de réduction',
  142: 'Territoire du rapport',
  143: 'Référentiel du rapport',
  144: 'Répartition par série',
  145: 'Coefficients de travail',
  146: 'État du fournisseur IA',
  148: 'Révoquer des sessions',
  149: 'Versions de configuration',
  150: 'Supervision du service',
};

class CampusIndex extends StatefulWidget {
  const CampusIndex(this.go, {super.key});
  final ValueChanged<int> go;
  @override
  State<CampusIndex> createState() => _IndexState();
}

class _IndexState extends State<CampusIndex> {
  String search = '';
  int group = -1;
  String norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[èéêë]'), 'e')
      .replaceAll(RegExp('[àâ]'), 'a');
  @override
  Widget build(BuildContext context) {
    final ids = [
      for (int i = 1; i <= 150; i++)
        if ((group == -1 || (i - 1) ~/ 10 == group) &&
            norm([
              _label(i),
              _group((i - 1) ~/ 10),
              'E' + i.toString().padLeft(3, '0')
            ].join(' '))
                .contains(search))
          i
    ];
    return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
            title: const Text('Tous les espaces'),
            backgroundColor: Colors.white),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 800),
                    child: Column(children: [
                      Padding(
                          padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
                          child: TextField(
                              autofocus: false,
                              decoration: const InputDecoration(
                                  prefixIcon: Icon(Icons.search),
                                  hintText: 'Cours, activités, numéro…'),
                              onChanged: (v) =>
                                  setState(() => search = norm(v.trim())))),
                      Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: DropdownButton<int>(
                              isExpanded: true,
                              value: group,
                              items: [
                                const DropdownMenuItem(
                                    value: -1,
                                    child: Text('Toutes les rubriques')),
                                for (int i = 0; i < groups.length; i++)
                                  DropdownMenuItem(
                                      value: i, child: Text(_group(i)))
                              ],
                              onChanged: (i) =>
                                  setState(() => group = i ?? -1))),
                      Expanded(
                          child: ids.isEmpty
                              ? const Center(
                                  child: Text('Aucune rubrique trouvée.'))
                              : ListView.builder(
                                  itemCount: ids.length,
                                  itemBuilder: (context, n) {
                                    final i = ids[n], g = (i - 1) ~/ 10;
                                    return Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (n == 0 ||
                                              (ids[n - 1] - 1) ~/ 10 != g)
                                            Padding(
                                                padding:
                                                    const EdgeInsets.fromLTRB(
                                                        18, 18, 18, 8),
                                                child: Text(_group(g),
                                                    style: const TextStyle(
                                                        color: iris,
                                                        fontSize: 16,
                                                        fontWeight:
                                                            FontWeight.w800))),
                                          ListTile(
                                              key: ValueKey(
                                                  'E${i.toString().padLeft(3, '0')}'),
                                              leading: Icon(
                                                  i < 21
                                                      ? Icons.person_outline
                                                      : i < 41
                                                          ? Icons
                                                              .menu_book_outlined
                                                          : i < 81
                                                              ? Icons
                                                                  .assignment_outlined
                                                              : i < 101
                                                                  ? Icons
                                                                      .extension_outlined
                                                                  : Icons
                                                                      .workspaces_outline,
                                                  color: iris),
                                              title: Text(_label(i)),
                                              subtitle: !offline && i >= 131
                                                  ? const Text('Accès réservé')
                                                  : i <= 6
                                                      ? const Text(
                                                          'Parcours d’entrée')
                                                      : null,
                                              trailing: Icon(
                                                  !offline && i >= 131
                                                      ? Icons.lock_outline
                                                      : Icons
                                                          .arrow_forward_ios_rounded,
                                                  size: 16),
                                              onTap: () => widget.go(i))
                                        ]);
                                  }))
                    ])))));
  }
}
