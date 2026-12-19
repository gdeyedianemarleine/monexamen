import 'package:flutter/material.dart';
import 'catalog.dart';
import 'design.dart';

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
              connectedLabels[i] ?? titles[i - 1],
              groups[(i - 1) ~/ 10],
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
                                      value: i,
                                      child: Text(i == 7
                                          ? 'Défis et progression'
                                          : groups[i]))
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
                                                child: Text(
                                                    g == 7
                                                        ? 'Défis et progression'
                                                        : groups[g],
                                                    style: const TextStyle(
                                                        color: iris,
                                                        fontSize: 16,
                                                        fontWeight:
                                                            FontWeight.w800))),
                                          ListTile(
                                              leading: Text(
                                                  'E' +
                                                      i
                                                          .toString()
                                                          .padLeft(3, '0'),
                                                  style: const TextStyle(
                                                      fontSize: 12,
                                                      color:
                                                          Color(0xff706b86))),
                                              title: Text(connectedLabels[i] ??
                                                  titles[i - 1]),
                                              subtitle: i >= 131
                                                  ? const Text('Accès réservé')
                                                  : i <= 6
                                                      ? const Text(
                                                          'Parcours d’entrée')
                                                      : null,
                                              trailing: Icon(
                                                  i >= 131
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
