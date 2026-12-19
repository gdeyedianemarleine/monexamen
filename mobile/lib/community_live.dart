import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'account.dart' show account;
import 'api_config.dart' show endpoint, offline;
import 'community.dart' show communityScreen;
import 'community_api.dart';
import 'design.dart';

part 'community_live_work.dart';
part 'community_live_follow.dart';

typedef _Json = Map<String, dynamic>;

const _families = {
  101: 'Vue d’ensemble',
  102: 'Associer',
  103: 'Résultats',
  104: 'Rapport',
  105: 'Alertes',
  106: 'Objectifs',
  107: 'Offre famille',
  108: 'Accès',
  109: 'Confidentialité',
  110: 'Mon compte',
};
const _teaching = {
  111: 'Mon activité',
  112: 'Mes cours',
  113: 'Studio de leçon',
  114: 'Exercice',
  115: 'Devoir',
  116: 'Ressources',
  117: 'Relecture',
  118: 'Correction',
  119: 'Analyse',
  120: 'Mon rôle',
};
const _schools = {
  121: 'Mes classes',
  122: 'Créer ou rejoindre',
  123: 'Élèves',
  124: 'Enseignants',
  125: 'Travaux',
  126: 'Notes',
  127: 'Résultats',
  128: 'Listes CSV',
  129: 'Capacité',
  130: 'Réglages',
};
const _staff = {131: 'Pilotage', 136: 'Modération', 147: 'Journal'};
final liveCommunityRoutes = {
  ..._families.keys,
  ..._schools.keys,
  ..._teaching.keys,
  ..._staff.keys,
};

const _areas = {
  101: ('Famille', 'Partage encadré', Icons.family_restroom_rounded, iris),
  111: (
    'Enseignement',
    'Devoirs et corrections',
    Icons.edit_note_rounded,
    Color(0xff7440bd)
  ),
  121: ('Établissements', 'Classes et résultats', Icons.domain_rounded, jade),
  131: (
    'Administration',
    'Accès protégé',
    Icons.verified_user_outlined,
    Color(0xff963a65)
  ),
};

const _localAreas = {
  101: (
    'Famille',
    'Bilan à partager sur cet appareil',
    Icons.family_restroom_rounded,
    iris
  ),
  111: (
    'Studio local',
    'Cours et exercices à préparer',
    Icons.edit_note_rounded,
    Color(0xff7440bd)
  ),
  121: ('Classe', 'Préparer une séance', Icons.domain_rounded, jade),
};

class CommunityShortcuts extends StatelessWidget {
  final ValueChanged<int> go;
  const CommunityShortcuts({super.key, required this.go});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Famille et école', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth >= 670 &&
              MediaQuery.textScalerOf(context).scale(16) < 20;
          return Wrap(spacing: 10, children: [
            for (final item in (offline ? _localAreas : _areas).entries)
              SizedBox(
                  width: wide ? (box.maxWidth - 10) / 2 : box.maxWidth,
                  child: Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                          onTap: () => go(item.key),
                          child: Padding(
                              padding: const EdgeInsets.all(15),
                              child: Row(children: [
                                _badge(item.value.$3, item.value.$4),
                                const SizedBox(width: 12),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text(item.value.$1,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium),
                                      Text(item.value.$2,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall),
                                    ])),
                                const Icon(Icons.chevron_right),
                              ]))))),
          ]);
        }),
      ]));
}

Widget _badge(IconData icon, Color color) => DecoratedBox(
    decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(13)),
    child: Padding(
        padding: const EdgeInsets.all(10),
        child: Icon(icon, color: color, size: 22)));

/// Le compte élève et le guichet administratif ont des cycles de vie distincts.
Widget communityLive(int id, ValueChanged<int> go) => offline
    ? communityScreen(id, go)
    : _staff.containsKey(id)
        ? _Space(key: ValueKey(id), initial: id, go: go)
        : ListenableBuilder(
            listenable: account,
            builder: (_, child) =>
                _Space(key: ValueKey((account.id, id)), initial: id, go: go));

class _Space extends StatefulWidget {
  final int initial;
  final ValueChanged<int> go;
  const _Space({super.key, required this.initial, required this.go});
  @override
  State<_Space> createState() => _SpaceState();
}

class _SpaceState extends State<_Space> with WidgetsBindingObserver {
  late int page = widget.initial;
  bool get staff => _staff.containsKey(page);
  bool get family => _families.containsKey(page);
  int get start => staff
      ? 131
      : family
          ? 101
          : _teaching.containsKey(page)
              ? 111
              : 121;
  Color get accent => _areas[start]!.$4;
  Map<int, String> get tabs => staff
      ? _staff
      : family
          ? _families
          : start == 111
              ? _teaching
              : _schools;
  final code = TextEditingController();
  final school = TextEditingController();
  final name = TextEditingController();
  final secret = TextEditingController();
  String adminKey = '';
  final gateway = LessonGateway(Uri.parse(endpoint).resolve('community'));
  _Json? summary, work;
  String? classId;
  int threshold = 60;
  final dismissed = <String>{};
  String? issued, issuedFor, error;
  int offset = 0, generation = 0;
  bool busy = false;
  Timer? expiry;
  DateTime? expires;
  List<_Json> rows(String key) =>
      (summary?[key] as List? ?? const []).cast<_Json>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!staff && account.id != null) send();
  }

  void forgetCode() {
    issued = null;
    issuedFor = null;
    expiry?.cancel();
    code.clear();
  }

  void lock() {
    generation++;
    busy = false;
    summary = null;
    error = null;
    adminKey = '';
    search = '';
    event = '';
    secret.clear();
    forgetCode();
    offset = 0;
    page = 131;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      if (staff) {
        setState(lock);
      } else {
        setState(forgetCode);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    expiry?.cancel();
    adminKey = '';
    summary = null;
    for (final c in [code, school, name, secret]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> requestWork(String action, String id,
      [_Json fields = const {}]) async {
    if (busy || !mounted) return;
    final stamp = ++generation;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final data = await userRequest({'action': action, 'id': id, ...fields});
      if (!mounted || stamp != generation) return;
      if (data['tasks'] is! List) throw const FormatException();
      work = data;
      if (!['work', 'taskView'].contains(action))
        missionToast(context, 'Modification enregistrée.');
    } catch (e) {
      if (!mounted || stamp != generation) return;
      error = e is LessonFailure
          ? e.message
          : 'Connexion interrompue. Actualisez avant de réessayer.';
      if (e is LessonFailure && [401, 403, 404].contains(e.status)) {
        work = null;
        classId = null;
        summary = null;
      }
    } finally {
      if (mounted && stamp == generation) setState(() => busy = false);
    }
  }

  void resetClass() => setState(() {
        classId = null;
        work = null;
      });
  void applyThreshold(int value) => setState(() => threshold = value);
  void dismiss(String value) => setState(() => dismissed.add(value));
  void switchTo(int n) {
    if (busy || page == n) return;
    setState(() {
      page = n;
      work = null;
      classId = null;
      search = '';
      event = '';
      error = null;
      forgetCode();
    });
  }

  Future<_Json> userRequest(_Json body) async {
    final response = await account.community(body: body);
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode != 200) {
      throw LessonFailure(
          response.statusCode, decoded is String ? decoded : 'Action refusée.');
    }
    return decoded as _Json;
  }

  Future<void> send(
      {String? action,
      _Json args = const {},
      String? issuance,
      int? next,
      String? message,
      int? from}) async {
    if (busy) return;
    final current = ++generation;
    final isStaff = staff;
    final read = action == null;
    final key = adminKey.isNotEmpty ? adminKey : secret.text.trim();
    final skip = from ?? offset;
    final body = <String, dynamic>{
      'action': action ?? (isStaff ? 'admin' : 'summary'),
      if (isStaff && read) 'offset': skip,
      ...args
    };
    secret.clear();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final data =
          isStaff ? await gateway.request(key, body) : await userRequest(body);
      if (!mounted || current != generation) return;
      for (final field in isStaff
          ? ['classes', 'families', 'audit']
          : ['classes', 'parents', 'children']) {
        if (data[field] is! List) throw const FormatException();
      }
      if (isStaff) {
        adminKey = key;
        offset = read ? skip : 0;
      }
      forgetCode();
      if (issuance != null) {
        expires = DateTime.fromMillisecondsSinceEpoch(
            (data['expires'] as int) * 1000,
            isUtc: true);
        issued = data['code'] as String;
        issuedFor = issuance;
        expiry = Timer(expires!.difference(DateTime.now().toUtc()), () {
          if (mounted) setState(forgetCode);
        });
      }
      // Le code n’appartient pas au bilan conservé pendant la consultation.
      data.remove('code');
      data.remove('expires');
      summary = data;
      work = null;
      classId = null;
      if (action == 'createClass') {
        school.clear();
        name.clear();
      }
      if (next != null) page = next;
      if (message != null) missionToast(context, message);
    } catch (e) {
      if (!mounted || current != generation) return;
      if (isStaff) {
        setState(lock);
      } else if (read ||
          (e is LessonFailure && [401, 403, 404].contains(e.status))) {
        summary = null;
        forgetCode();
      }
      error = e is LessonFailure
          ? e.message
          : 'Impossible de joindre le service. Actualisez avant de réessayer.';
    } finally {
      if (mounted && current == generation) setState(() => busy = false);
    }
  }

  Future<void> confirm(String heading, String detail, String action,
      {_Json args = const {},
      String? issuance,
      int? next,
      String? done,
      bool remove = false}) async {
    final stamp = generation;
    final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(heading),
              content: SingleChildScrollView(child: Text(detail)),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Annuler')),
                FilledButton(
                    style: remove
                        ? FilledButton.styleFrom(
                            backgroundColor:
                                Theme.of(context).colorScheme.error)
                        : null,
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Confirmer')),
              ],
            ));
    if (!mounted || stamp != generation || ok != true) return;
    await send(
        action: action,
        args: args,
        issuance: issuance,
        next: next,
        message: done);
  }

  Widget panel(List<Widget> items, {Color? color}) => Card(
      color: color,
      child: Padding(
          padding: const EdgeInsets.all(17),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final child in items) ...[
              if (child != items.first) const SizedBox(height: 12),
              child
            ]
          ])));
  Widget heading(String value) =>
      Text(value, style: Theme.of(context).textTheme.titleMedium);
  Widget btn(String label, VoidCallback onTap,
          {bool main = false, bool danger = false}) =>
      main
          ? FilledButton(
              style: FilledButton.styleFrom(backgroundColor: accent),
              onPressed: busy ? null : onTap,
              child: Text(label, textAlign: TextAlign.center))
          : OutlinedButton(
              style: danger
                  ? OutlinedButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error)
                  : null,
              onPressed: busy ? null : onTap,
              child: Text(label, textAlign: TextAlign.center));
  Widget actions(List<Widget> children) =>
      Wrap(spacing: 8, runSpacing: 8, children: children);
  Widget input(String label, TextEditingController controller,
          {bool hidden = false, int? length}) =>
      TextField(
          controller: controller,
          enabled: !busy,
          autocorrect: false,
          enableSuggestions: false,
          autofillHints: null,
          enableIMEPersonalizedLearning: false,
          obscureText: hidden,
          maxLength: length,
          decoration: InputDecoration(labelText: label, counterText: ''));
  Widget stat(String label, Object value) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
          color: accent.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$value',
            style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w900,
                color: Theme.of(context).colorScheme.onSurface)),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ]));
  Widget reference(String label, String id) => SelectableText('$label · $id',
      style: Theme.of(context).textTheme.bodySmall);
  String time(DateTime date) =>
      '${date.toIso8601String().substring(0, 16).replaceAll("T", " ")} UTC';

  Widget codePanel() => panel([
        heading(issuedFor!),
        const Text(
            'Code à usage unique. Transmettez-le en privé à la personne concernée.'),
        SelectableText(issued!,
            style: const TextStyle(
                fontWeight: FontWeight.w900, fontSize: 21, letterSpacing: 1.5)),
        Text('Expire le ${time(expires!)}. Une actualisation masque ce code.'),
        btn('Copier le code', () async {
          try {
            await Clipboard.setData(ClipboardData(text: issued!));
            if (mounted)
              missionToast(context,
                  'Code copié. Effacez le presse-papiers après envoi.');
          } catch (_) {
            if (mounted)
              missionToast(context, 'Sélectionnez le code pour le copier.');
          }
        }),
      ], color: Theme.of(context).colorScheme.secondaryContainer);

  static const shareFields =
      'pseudonyme, tentatives, bonnes réponses, bilans de quiz et simulations sauvegardés';
  static const reportsInfo =
      'Ces compteurs proviennent de la dernière sauvegarde envoyée par l’élève. Une valeur nulle peut aussi indiquer l’absence de sauvegarde.';

  Widget report(_Json person) {
    final data = person['report'] as _Json?;
    if (data == null) return const Text('Bilan non disponible.');
    final attempts = data['attempts'] as int;
    final correct = data['correct'] as int;
    final fraction = attempts > 0 ? correct / attempts : 0.0;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
          attempts == 0
              ? 'Aucune tentative enregistrée'
              : '$correct bonnes réponses sur $attempts tentatives · ${(fraction * 100).round()} %',
          style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 10),
      LinearProgressIndicator(
          value: fraction.clamp(0.0, 1.0),
          color: accent,
          borderRadius: BorderRadius.circular(10)),
      const SizedBox(height: 13),
      actions([
        stat('Bilans de quiz', data['results']),
        stat('Simulations', data['exams'])
      ]),
    ]);
  }

  void join(bool parent) {
    final value = code.text.trim();
    if (value.length != 16 ||
        !(parent ? value.startsWith('P') : ['S', 'T'].contains(value[0]))) {
      setState(() => error = parent
          ? 'Saisissez le code familial de 16 caractères commençant par P.'
          : 'Utilisez une invitation de classe de 16 caractères commençant par S ou T.');
      return;
    }
    final teacher = value.startsWith('T');
    confirm(
        parent
            ? 'Associer ce compte enfant ?'
            : teacher
                ? 'Rejoindre comme enseignant ?'
                : 'Rejoindre comme élève ?',
        parent
            ? 'Votre pseudonyme sera visible par cet enfant. Vous pourrez consulter ses compteurs sauvegardés. Les deux comptes pourront retirer le lien.'
            : teacher
                ? 'Le responsable et les autres enseignants verront votre pseudonyme. Vous pourrez consulter les pseudonymes, les compteurs, les copies et les corrections des élèves. Vérifiez la provenance de cette invitation.'
                : 'Le responsable de la classe et ses enseignants verront vos données de suivi ($shareFields), vos copies et les corrections de classe. Vous pourrez quitter la classe à tout moment. Acceptez uniquement un code de votre établissement.',
        parent ? 'linkParent' : 'joinClass',
        args: {'code': value},
        next: parent ? 103 : 121,
        done: parent ? 'Lien familial créé.' : 'Classe rejointe.');
  }

  Widget linkForm(bool parent) => panel([
        heading(parent ? 'Côté parent' : 'Rejoindre une classe'),
        Text(parent
            ? 'Saisissez le code transmis par votre enfant. Son accord est nécessaire.'
            : 'Demandez au responsable un code élève (S) ou enseignant (T). Ce code détermine votre rôle.'),
        input(parent ? 'Code familial' : 'Invitation de classe', code),
        btn(parent ? 'Associer un enfant' : 'Vérifier mon rôle',
            () => join(parent),
            main: true),
      ]);

  Widget familyMember(_Json item, bool child) => panel([
        heading('${child ? "Enfant" : "Parent"} · ${item['alias']}'),
        if (child && page == 103) report(item),
        if (page == 108) ...[
          reference('Référence du lien', item['id']),
          btn(
              'Retirer le lien',
              () => confirm(
                  'Retirer le lien avec ${item['alias']} ?',
                  'Le parent perdra son accès au bilan. Vos activités, copies et corrections associées seront supprimées, y compris les copies des élèves sur vos activités. Une nouvelle invitation sera nécessaire pour rétablir le lien.',
                  'unlink',
                  args: {'id': item['id']},
                  done: 'Lien supprimé.',
                  remove: true),
              danger: true),
        ],
      ]);

  List<Widget> familyPages() {
    final parents = rows('parents');
    final children = rows('children');
    if (page >= 104 && page != 108) return followPages(parents, children);
    switch (page) {
      case 101:
        return [
          panel([
            heading('Mes liens de confiance'),
            actions([
              stat('Parents', parents.length),
              stat('Enfants', children.length)
            ]),
            actions([
              btn('Associer un compte', () => switchTo(102), main: true),
              if (children.isNotEmpty)
                btn('Voir les bilans', () => switchTo(103)),
            ]),
          ]),
          for (final p in parents) familyMember(p, false),
          for (final c in children) familyMember(c, true),
          panel([
            heading('Mon partage'),
            const Text(
                'Un parent associé voit uniquement votre $shareFields. Les notes personnelles et les réponses détaillées restent privées.'),
            actions([
              btn('Gérer les accès', () => switchTo(108)),
              btn('Mes sauvegardes', () => widget.go(13)),
            ]),
          ]),
        ];
      case 102:
        return [
          panel([
            heading('Côté élève'),
            const Text(
                'Créez un code pour un parent de confiance. Il sera valable 10 minutes et ne pourra servir qu’une fois.'),
            btn(
                'Inviter un parent',
                () => confirm(
                    'Autoriser le suivi familial ?',
                    'Le parent qui utilisera ce code pourra voir vos données de suivi ($shareFields). Vous pourrez retirer cet accès dans l’onglet Accès. Un nouveau code remplace le précédent.',
                    'parentCode',
                    issuance: 'Invitation parent'),
                main: true),
            btn(
                'Annuler le code familial',
                () => send(
                    action: 'cancelParentCode',
                    message: 'Invitation familiale annulée.')),
          ]),
          linkForm(true),
        ];
      case 103:
        return [
          panel([heading('Progression des enfants'), const Text(reportsInfo)]),
          if (children.isEmpty)
            panel([
              const Text('Aucun enfant associé.'),
              btn('Associer un compte', () => switchTo(102))
            ]),
          for (final c in children) familyMember(c, true),
        ];
      default:
        return [
          panel([
            heading('Qui peut consulter les bilans ?'),
            const Text(
                'Chaque parent ou enfant peut mettre fin au partage. La référence du lien permet de le signaler à l’assistance. Ne communiquez jamais un code actif au support.'),
            actions([
              btn('Vie privée', () => widget.go(13)),
              btn('Assistance', () => widget.go(100))
            ]),
          ]),
          if (parents.isEmpty && children.isEmpty)
            panel([const Text('Aucun lien familial actif.')]),
          for (final p in parents) familyMember(p, false),
          for (final c in children) familyMember(c, true),
        ];
    }
  }

  String role(String kind) => switch (kind) {
        'teacher' => 'Enseignant',
        'owner' => 'Responsable',
        _ => 'Élève'
      };

  Widget invitation(_Json group, String kind) {
    final args = {'id': group['id'], 'kind': kind};
    final teacher = kind == 'teacher';
    return actions([
      btn(
          teacher ? 'Inviter un enseignant' : 'Inviter un élève',
          () => confirm(
              'Inviter dans ${group['name']} ?',
              teacher
                  ? 'Toute personne qui utilise cette invitation enseignant verra les pseudonymes et les compteurs des élèves. Vérifiez son identité avant de transmettre le code. Le code remplace le précédent pour ce rôle.'
                  : 'L’élève pourra rejoindre cette classe et partager son bilan avec vous et les enseignants. Le code remplace le précédent pour ce rôle.',
              'classCode',
              args: args,
              issuance:
                  '${role(kind)} · ${group['school']} · ${group['name']}'),
          main: true),
      btn(
          'Annuler le code',
          () => send(
              action: 'cancelClassCode', args: args, message: 'Code annulé.')),
    ]);
  }

  Widget classPanel(_Json group) {
    final members = (group['members'] as List).cast<_Json>();
    final owner = group['role'] == 'owner';
    final student = group['role'] == 'student';
    final mine = members.where((m) => m['alias'] == account.alias).firstOrNull;
    final teachers = page == 124;
    final students = members.where((m) => m['role'] == 'student');
    final staffList = members.where((m) => m['role'] == 'teacher');
    final roster = teachers ? staffList : students;
    final manager = members.where((m) => m['role'] == 'owner').firstOrNull;
    return panel([
      Text('${group["school"]} · ${role(group["role"])}',
          style: Theme.of(context).textTheme.bodySmall),
      heading(group['name']),
      if (manager != null && !owner) Text('Responsable · ${manager['alias']}'),
      if (page == 121) ...[
        if (student)
          const Text(
              'Le responsable et les enseignants ont accès à votre pseudonyme, à vos compteurs sauvegardés et à vos copies et corrections dans cette classe.')
        else
          actions([
            stat('Élèves', students.length),
            stat('Enseignants', staffList.length)
          ]),
        reference('Référence de classe', group['id']),
        actions([
          btn('Travaux de classe', () => openClass(group, 125)),
          if (!student) ...[
            btn('Effectif', () => switchTo(123)),
            btn('Équipe', () => switchTo(124)),
          ],
          if (student)
            btn('Mes résultats', () => widget.go(16))
          else
            btn('Bilans', () => switchTo(127)),
        ]),
        if (owner)
          btn(
              'Supprimer la classe',
              () => confirm(
                  'Supprimer ${group['name']} ?',
                  'Toutes les activités, copies, corrections, adhésions et invitations de cette classe seront supprimées. Cette action est irréversible.',
                  'deleteClass',
                  args: {'id': group['id']},
                  remove: true,
                  done: 'Classe supprimée.'),
              danger: true)
        else if (mine != null)
          btn(
              'Quitter la classe',
              () => confirm(
                  'Quitter ${group['name']} ?',
                  'Le partage lié à cette adhésion prendra fin. Vos activités, copies et corrections associées seront supprimées, y compris les copies des élèves sur vos activités. Une nouvelle invitation sera nécessaire pour revenir.',
                  'removeMember',
                  args: {'id': mine['id']},
                  remove: true,
                  done: 'Adhésion retirée.'),
              danger: true),
      ] else if (student)
        btn('Mes résultats', () => widget.go(16))
      else ...[
        if (page == 127 && students.isNotEmpty) export(students.toList()),
        if (owner && page != 127)
          invitation(group, teachers ? 'teacher' : 'student'),
        if (roster.isEmpty)
          Text(teachers
              ? 'Aucun enseignant invité actuellement.'
              : 'Aucun élève dans cette classe.'),
        for (final member in roster)
          ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 12),
              title: Text(member['alias']),
              subtitle: Text(role(member['role'])),
              children: [
                if (page == 127)
                  report(member)
                else ...[
                  reference('Adhésion', member['id']),
                  if (owner)
                    btn(
                        'Retirer de la classe',
                        () => confirm(
                            'Retirer ${member['alias']} ?',
                            'Le partage associé à cette adhésion dans ${group['name']} prendra fin. Les activités de ce membre avec leurs copies, ses propres copies et ses corrections seront supprimées.',
                            'removeMember',
                            args: {'id': member['id']},
                            remove: true,
                            done: 'Membre retiré.'),
                        danger: true),
                ]
              ]),
      ],
    ]);
  }

  List<Widget> classPages() {
    final classes = rows('classes');
    if (start == 111 || page == 125 || page == 126)
      return teachingPages(classes);
    if (page >= 128) return settingsPages(classes);
    if (page == 122)
      return [
        linkForm(false),
        panel([
          heading('Créer une classe'),
          const Text(
              'Vous en serez responsable. Utilisez des libellés reconnus par votre établissement, sans données privées d’élèves.'),
          input('Établissement', school, length: 80),
          input('Nom de la classe', name, length: 80),
          btn('Créer la classe', () {
            if (school.text.trim().isEmpty || name.text.trim().isEmpty) {
              setState(() => error =
                  'Précisez le nom de l’établissement et de la classe.');
              return;
            }
            send(
                action: 'createClass',
                args: {'school': school.text.trim(), 'name': name.text.trim()},
                next: 121,
                message:
                    'Classe créée. Invitez ses membres dans Élèves ou Enseignants.');
          }, main: true),
        ]),
      ];
    final visible = classes
        .where((c) => page == 121 || page == 127 || c['role'] != 'student');
    return [
      if (page == 121)
        panel([
          heading('Mes établissements'),
          actions([
            stat('Classes', classes.length),
            stat('Sous ma responsabilité',
                classes.where((c) => c['role'] == 'owner').length)
          ]),
          btn('Créer ou rejoindre une classe', () => switchTo(122), main: true),
        ]),
      if (page == 127)
        panel([
          heading('Bilans individuels'),
          const Text(reportsInfo),
          btn('Mes sauvegardes', () => widget.go(13))
        ]),
      if (visible.isEmpty)
        panel([
          Text(classes.isEmpty
              ? 'Aucune adhésion pour le moment.'
              : 'Les listes de classe sont réservées aux responsables et enseignants.'),
        ]),
      for (final group in visible) classPanel(group),
    ];
  }

  static const operations = {
    'publishTask': 'Publication dans une classe',
    'submitPaper': 'Remise de copie',
    'gradePaper': 'Correction de copie',
    'deleteTask': 'Suppression d’activité',
    'closeTask': 'Clôture de devoir',
    'proposeGoal': 'Proposition d’objectif',
    'answerGoal': 'Réponse à un objectif',
    'removeGoal': 'Retrait d’objectif',
    'renameClass': 'Modification de classe',
    'adminDelete': 'Suppression administrative de classe',
    'adminRevoke': 'Révocation administrative de lien',
    'parentCode': 'Création d’une invitation parent',
    'cancelParentCode': 'Annulation d’une invitation parent',
    'linkParent': 'Association familiale',
    'unlink': 'Fin de partage familial',
    'createClass': 'Création de classe',
    'classCode': 'Création d’une invitation de classe',
    'cancelClassCode': 'Annulation d’une invitation de classe',
    'joinClass': 'Nouvelle adhésion',
    'removeMember': 'Fin d’adhésion',
    'deleteClass': 'Suppression de classe',
  };
  String search = '';
  String event = '';
  bool matches(_Json row) =>
      ['id', 'name', 'school', 'target'].any((k) => (row[k] ?? '')
          .toString()
          .toLowerCase()
          .contains(search.trim().toLowerCase()));

  List<Widget> adminPages() {
    final data = summary!;
    if (page == 131)
      return [
        panel([
          heading('Activité du service'),
          actions([
            stat('Comptes', data['accounts']),
            stat('Sessions actives', data['sessions']),
            stat('Liens familiaux', data['links']),
            stat('Classes', data['classCount']),
          ]),
          const Text(
              'Les sessions actives incluent toutes les connexions non expirées. Une personne peut en avoir plusieurs.'),
          actions([
            btn('Modérer les accès', () => switchTo(136), main: true),
            btn('Consulter le journal', () => switchTo(147)),
          ]),
        ]),
        panel([
          heading('Périmètre de contrôle'),
          if (data['teaching'] case final _Json counts)
            actions([
              for (final item in const {
                'tasks': 'Activités',
                'papers': 'Copies',
                'grades': 'Corrections',
                'teachers': 'Adhésions enseignantes',
                'students': 'Adhésions élèves',
                'owners': 'Responsabilités',
                'invitations': 'Codes actifs'
              }.entries)
                stat(item.value, counts[item.key])
            ]),
          const Text(
              'Le tableau présente les effectifs, les références des liens et les opérations de partage. Les comptes individuels et les résultats des élèves restent séparés de cet espace.'),
        ]),
      ];
    final classes = rows('classes').where(matches);
    final links = rows('families').where(matches);
    final audit = rows('audit').where(
        (item) => matches(item) && (event.isEmpty || event == item['action']));
    if (page == 147)
      return [
        panel([
          heading('100 dernières opérations'),
          const Text(
              'Le journal conserve les actions et les références concernées, sans code d’invitation.'),
          searchField('Rechercher une référence'),
          DropdownButton<String>(
            isExpanded: true,
            value: event,
            items: [
              const DropdownMenuItem(
                  value: '', child: Text('Toutes les opérations')),
              for (final type in operations.entries)
                DropdownMenuItem(
                    value: type.key,
                    child: Text(type.value, overflow: TextOverflow.ellipsis)),
            ],
            onChanged:
                busy ? null : (value) => setState(() => event = value ?? ''),
          ),
        ]),
        if (audit.isEmpty)
          panel([const Text('Aucune opération correspondante.')]),
        for (final row in audit)
          panel([
            heading(operations[row['action']] ?? row['action']),
            Text(time(DateTime.fromMillisecondsSinceEpoch(row['at'] * 1000,
                isUtc: true))),
            reference('Objet', row['target']),
          ]),
      ];

    return [
      panel([
        heading('Examiner un signalement'),
        const Text(
            'Vérifiez la référence communiquée au support avant de retirer un lien ou de supprimer une classe. Chaque action est journalisée.'),
        searchField('Nom ou référence sur cette page'),
        actions([
          if (offset > 0) btn('Précédente', () => send(from: offset - 50)),
          Text('Page ${offset ~/ 50 + 1}'),
          if (data['more'] == true)
            btn('Suivante', () => send(from: offset + 50)),
        ]),
      ]),
      if (classes.isEmpty && links.isEmpty)
        panel([const Text('Aucun résultat sur cette page.')]),
      for (final group in classes)
        panel([
          heading('${group['school']} · ${group['name']}'),
          Text(
              '${group['students']} élèves · ${group['teachers']} enseignants'),
          reference('Classe', group['id']),
          btn(
              'Supprimer la classe',
              () => confirm(
                  'Supprimer cette classe ?',
                  '${group['school']} · ${group['name']}\n${group['id']}\nToutes les activités, copies, corrections, invitations et adhésions seront supprimées définitivement.',
                  'adminDelete',
                  args: {'id': group['id']},
                  remove: true,
                  done: 'Classe supprimée.'),
              danger: true),
        ]),
      for (final link in links)
        panel([
          reference('Lien familial', link['id']),
          btn(
              'Révoquer le lien',
              () => confirm(
                  'Révoquer ce lien familial ?',
                  '${link['id']}\nLe parent ne pourra plus consulter ce bilan. Vos activités, copies et corrections associées seront supprimées, y compris les copies des élèves sur vos activités. Une nouvelle invitation sera nécessaire.',
                  'adminRevoke',
                  args: {'id': link['id']},
                  remove: true,
                  done: 'Lien révoqué.'),
              danger: true),
        ]),
    ];
  }

  Widget searchField(String label) => TextFormField(
        initialValue: search,
        key: ValueKey(page),
        decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search), labelText: label),
        onChanged: (value) => setState(() => search = value),
      );

  Widget banner() {
    final area = _areas[start]!;
    return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
              colors: [Color.lerp(ink, accent, .25)!, accent],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(area.$3, color: sun),
            const SizedBox(width: 10),
            Expanded(
                child: Text(
                    staff
                        ? 'GESTION DES ACCÈS'
                        : '${account.alias ?? 'ESPACE PERSONNEL'}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        letterSpacing: .8))),
          ]),
          const SizedBox(height: 16),
          Text(tabs[page]!,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 26)),
          const SizedBox(height: 6),
          Text(
              staff
                  ? 'Espace séparé des comptes personnels.'
                  : family
                      ? 'Choisissez avec qui partager vos progrès.'
                      : 'Accompagnez une classe ou rejoignez votre équipe.',
              style: const TextStyle(
                  color: Colors.white, fontSize: 15, height: 1.35)),
        ]));
  }

  @override
  Widget build(BuildContext context) {
    final anonymous = !staff && account.id == null;
    return Scaffold(
        appBar: AppBar(
          title: Text(_areas[start]!.$1),
          actions: [
            if (summary != null)
              IconButton(
                  tooltip: 'Actualiser',
                  onPressed: busy ? null : () => send(),
                  icon: const Icon(Icons.refresh)),
            if (staff && (summary != null || busy))
              IconButton(
                  tooltip: 'Fermer la session',
                  onPressed: () => setState(lock),
                  icon: const Icon(Icons.lock_outline)),
            IconButton(
                tooltip: 'Accueil',
                icon: const Icon(Icons.home_outlined),
                onPressed: () {
                  if (staff) setState(lock);
                  widget.go(0);
                }),
          ],
        ),
        body: SafeArea(
            child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 770),
                    child: ListView(
                        key: ValueKey((
                          page,
                          issued != null,
                          offset,
                          classId,
                          work?['selected']
                        )),
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 60),
                        children: [
                          Reveal(child: banner()),
                          const SizedBox(height: 12),
                          if (summary != null)
                            actions([
                              for (final tab in tabs.entries)
                                ChoiceChip(
                                  showCheckmark: false,
                                  selected: tab.key == page,
                                  onSelected:
                                      busy ? null : (_) => switchTo(tab.key),
                                  label: Text(tab.value),
                                ),
                            ]),
                          const SizedBox(height: 10),
                          if (busy) const LinearProgressIndicator(),
                          if (error != null)
                            Semantics(
                                liveRegion: true,
                                child: panel([
                                  Text(error!,
                                      style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .error)),
                                  if (!staff && !anonymous)
                                    actions([
                                      btn('Réessayer', () => send()),
                                      btn('Connexion', () => widget.go(3)),
                                    ])
                                ])),
                          if (anonymous)
                            panel([
                              heading('Retrouvez votre espace'),
                              const Text(
                                  'Connectez-vous avec votre propre pseudonyme. Chaque personne utilise un compte distinct.'),
                              btn('Se connecter', () => widget.go(3),
                                  main: true),
                              btn('Créer un compte', () => widget.go(4)),
                            ])
                          else if (staff && summary == null)
                            panel([
                              heading('Accès réservé'),
                              const Text(
                                  'Utilisez votre clé d’administration. Elle reste en mémoire uniquement pendant cette session et sera effacée en quittant cet espace.'),
                              input('Clé d’administration', secret,
                                  hidden: true),
                              btn('Ouvrir la session', () => send(),
                                  main: true),
                            ])
                          else if (summary != null) ...[
                            if (issued != null) codePanel(),
                            if (staff)
                              ...adminPages()
                            else if (family)
                              ...familyPages()
                            else
                              ...classPages(),
                          ],
                        ])))));
  }
}
