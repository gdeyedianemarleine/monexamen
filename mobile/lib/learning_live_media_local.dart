import 'package:flutter/material.dart';
import 'capsules.dart';
import 'lab.dart';
import 'lab3d.dart';

/// Films du site qui ont une capsule équivalente.
const _films = ['tir', 'tangente', 'proportion'];

/// Closed lookup. A remote or unknown URI never becomes a player in offline mode.
Widget localMedia(Uri source, bool video) {
  for (final id in _films) {
    if (video &&
        source.toString() == 'https://monexamen.vercel.app/media/$id.mp4') {
      return CapsuleView(capsuleById(id)!, key: ValueKey(id));
    }
  }
  return const Text('Ce média ne fait pas partie des animations embarquées.');
}

class OfflineAnimations extends StatelessWidget {
  const OfflineAnimations({super.key});
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
        appBar: AppBar(title: const Text('Animations')),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 1120 : 760),
                    child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
                        children: [
                          const CapsuleGallery(),
                          const SizedBox(height: 16),
                          Text('À toi de manipuler',
                              style: Theme.of(context).textTheme.titleLarge),
                          const SizedBox(height: 6),
                          FilledButton.icon(
                              icon: const Icon(Icons.view_in_ar),
                              label: const Text('Laboratoire 3D'),
                              onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                      builder: (_) => const Lab3D()))),
                          for (final item in const {
                            'projectile': 'Trajectoire et énergie',
                            'derivative': 'Pente de la tangente',
                            'lens': 'Lentille convergente',
                            'ohm': 'Circuit électrique',
                            'foodweb': 'Réseau du manioc'
                          }.entries)
                            Card(
                                child: ExpansionTile(
                                    title: Text(item.value),
                                    childrenPadding: const EdgeInsets.all(14),
                                    children: [ScienceLab(model: item.key)])),
                        ])))));
  }
}
