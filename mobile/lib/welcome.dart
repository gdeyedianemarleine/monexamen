import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' show ClientException;
import 'package:shared_preferences/shared_preferences.dart';
import 'account.dart';
import 'api_config.dart' show offline;
import 'series.dart' show bacSeries;
import 'study.dart';

part 'welcome_art.dart';
part 'welcome_access.dart';

const _ink = Color(0xff181626);
const _purple = Color(0xff6746f6);
const _gold = Color(0xffffc04d);
const _muted = Color(0xff605d71);
const _fog = Color(0xfff5f3ff);
const _line = Color(0xffe1dfee);
const _sunrise =
    LinearGradient(colors: [_purple, Color(0xffd82b88), Color(0xffff8149)]);
const _tourSeen = 'mission.welcome.v1';

class WelcomeFlow extends StatefulWidget {
  const WelcomeFlow({super.key, required this.child});
  final Widget child;
  @override
  State<WelcomeFlow> createState() => _WelcomeFlowState();
}

enum _Stage {
  splash,
  tour,
  access,
  saveCode,
  syncing,
  unavailable,
  choice,
  ready
}

class _WelcomeFlowState extends State<WelcomeFlow> {
  _Intent nextMode = _Intent.login;
  _Stage stage = _Stage.splash;
  String recovery = '';
  int request = 0;
  @override
  void initState() {
    super.initState();
    if (offline) {
      study.addListener(onLocalClear);
    } else {
      account.addListener(onSession);
    }
    initialize();
  }

  @override
  void dispose() {
    study.removeListener(onLocalClear);
    account.removeListener(onSession);
    recovery = '';
    super.dispose();
  }

  void onLocalClear() {
    if (stage == _Stage.ready && study.exam.isEmpty) {
      setState(() => stage = _Stage.choice);
    }
  }

  void onSession() {
    // L'inscription déclenche aussi notifyListeners, avant que le code ait
    // été remis à l'interface. Le formulaire gère lui-même cette transition.
    if (account.id != null) return;
    request++;
    study.clear();
    setState(() {
      recovery = '';
      stage = _Stage.access;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && account.id == null) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    });
  }

  SharedPreferences? preferences;
  Future<void> initialize() async {
    if (offline) {
      await study.load();
      if (mounted)
        setState(
            () => stage = study.exam.isEmpty ? _Stage.choice : _Stage.ready);
      return;
    }
    bool seen = false;
    try {
      preferences = await SharedPreferences.getInstance();
      seen = preferences?.getBool(_tourSeen) ?? false;
    } catch (_) {
      // Le stockage du navigateur peut être désactivé.
    }
    if (!mounted || stage != _Stage.splash) return;
    if (account.id != null) {
      sync();
      return;
    }
    setState(() => stage = seen ? _Stage.access : _Stage.tour);
  }

  Future<void> finishTour() async {
    setState(() => stage = _Stage.access);
    try {
      await preferences?.setBool(_tourSeen, true);
    } catch (_) {
      // L'accès reste disponible si la préférence ne peut être écrite.
    }
  }

  void authenticated(String? code) {
    if (account.id == null) return;
    nextMode = _Intent.login;
    if (code == null) {
      sync();
      return;
    }
    setState(() {
      recovery = code;
      stage = _Stage.saveCode;
    });
  }

  Future<void> sync() async {
    final current = ++request;
    setState(() {
      recovery = '';
      stage = _Stage.syncing;
    });
    try {
      await study.load();
      if (!mounted || current != request) return;
      setState(() => stage = study.exam.isEmpty ? _Stage.choice : _Stage.ready);
    } catch (_) {
      if (mounted && current == request)
        setState(() => stage = _Stage.unavailable);
    }
  }

  @override
  Widget build(BuildContext context) => switch (stage) {
        _Stage.splash => const _Splash(),
        _Stage.tour => _Intro(onDone: finishTour),
        _Stage.access => _AccessForm(
            initial: nextMode,
            onSuccess: authenticated,
            onTour: () => setState(() => stage = _Stage.tour)),
        _Stage.saveCode => _RecoveryCard(code: recovery, onDone: sync),
        _Stage.syncing => const Scaffold(
            backgroundColor: Colors.white,
            body: Center(child: CircularProgressIndicator(color: _purple))),
        _Stage.unavailable => _Sheet(children: [
            _brand(),
            _heading('Ton profil est indisponible'),
            _copy(
                'Vérifie ta connexion pour retrouver ton parcours et tes résultats.'),
            _cta('Réessayer', sync),
            _exit(),
          ]),
        _Stage.choice =>
          StudyChoice(onDone: () => setState(() => stage = _Stage.ready)),
        _Stage.ready =>
          KeyedSubtree(key: ValueKey(account.id), child: widget.child),
      };
}

Widget _brand() =>
    Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 11, children: [
      _logo(38),
      const Text('MISSION BEPC & BAC',
          style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              letterSpacing: -.3,
              color: _ink))
    ]);

Widget _heading(String value, {bool centered = false}) => Semantics(
    header: true,
    child: Text(value,
        textAlign: centered ? TextAlign.center : TextAlign.start,
        style: const TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: -1.1,
            height: 1.09,
            color: _ink,
            fontSize: 33)));

Widget _copy(String value, {bool center = false, Color color = _muted}) =>
    Text(value,
        textAlign: center ? TextAlign.center : TextAlign.start,
        style: TextStyle(height: 1.45, fontSize: 16, color: color));

Widget _cta(String label, VoidCallback? action,
        {IconData icon = Icons.arrow_forward_rounded, bool busy = false}) =>
    SizedBox(
        width: double.infinity,
        child: FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: _purple,
                foregroundColor: Colors.white,
                minimumSize: const Size(48, 56),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18))),
            onPressed: busy ? null : action,
            child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [
                  Text(label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700)),
                  if (busy)
                    const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                  else
                    Icon(icon, size: 20)
                ])));

Widget _exit() => TextButton(
    onPressed: () async {
      try {
        await account.logout();
      } catch (_) {/* La session locale a été fermée. */}
    },
    child: const Text('Se déconnecter'));

Widget _notice(String message) => Semantics(
    liveRegion: true,
    child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: const Color(0xffffedf3),
            borderRadius: BorderRadius.circular(16)),
        child: Text(message,
            style: const TextStyle(color: Color(0xff971441), height: 1.4))));

Widget _art(int index, {double beat = 0}) => AspectRatio(
    aspectRatio: 1.2,
    child: RepaintBoundary(
        child: CustomPaint(painter: _Scene(index, beat: beat))));

/// En hauteur réduite le formulaire reste intégralement accessible au défilement.
class _Sheet extends StatelessWidget {
  final List<Widget> children;
  final int? art;
  const _Sheet({required this.children, this.art});
  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(child: LayoutBuilder(builder: (context, box) {
        final split = art != null && box.maxWidth >= 870;
        final content = ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 470),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < children.length; i++) ...[
                    if (i > 0) const SizedBox(height: 16),
                    children[i]
                  ]
                ]));
        return SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Center(
                    child: Padding(
                        padding: EdgeInsets.symmetric(
                            horizontal: box.maxWidth < 360 ? 18 : 26,
                            vertical: 24),
                        child: split
                            ? ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 1060),
                                child: Row(children: [
                                  Expanded(
                                      child: Container(
                                          decoration: BoxDecoration(
                                              color: _fog,
                                              borderRadius:
                                                  BorderRadius.circular(42)),
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 55, horizontal: 15),
                                          child: _art(art!))),
                                  const SizedBox(width: 64),
                                  Expanded(child: content),
                                ]))
                            : content))));
      })));
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
          child: Center(
              child: SingleChildScrollView(
                  child: Column(children: [
        ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340), child: _art(-1)),
        const Text('MISSION',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 18,
                letterSpacing: 6,
                fontWeight: FontWeight.w900,
                color: _purple)),
        const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 26),
            child: FittedBox(
                child: Text('BEPC & BAC',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: _ink,
                        fontSize: 43,
                        letterSpacing: -1.6)))),
        const SizedBox(
            width: 170,
            child: LinearProgressIndicator(
                semanticsLabel: 'Ouverture de ton espace',
                color: _purple,
                backgroundColor: _fog)),
      ])))));
}

const _slides = [
  (
    'Apprends à ton rythme',
    'Choisis ton examen et retrouve les chapitres qui correspondent à ton parcours.'
  ),
  (
    'Fais parler les sciences',
    'Change une valeur au laboratoire et observe ce qui se passe. Teste ensuite ton hypothèse.'
  ),
  (
    'Mesure tes progrès',
    'Entraîne-toi sur les quiz et les annales, puis relis tes corrections pour préparer la suite.'
  ),
];

class _Intro extends StatefulWidget {
  final VoidCallback onDone;
  const _Intro({required this.onDone});
  @override
  State<_Intro> createState() => _IntroState();
}

class _IntroState extends State<_Intro> {
  final pages = PageController();
  int step = 0;
  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  void jump(int value) {
    if (value >= _slides.length) {
      widget.onDone();
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      pages.jumpToPage(value);
      return;
    }
    pages.animateToPage(value,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic);
  }

  Widget slide(int index, BoxConstraints box) {
    final split = box.maxWidth > 740;
    final picture = ConstrainedBox(
        constraints: BoxConstraints(
            maxWidth: split
                ? 480
                : math.min(385, math.max(185, box.maxHeight * .68))),
        child: _art(index));
    final message = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment:
            split ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          Text(['LES COURS', 'LE LABORATOIRE', 'LES RÉSULTATS'][index],
              style: const TextStyle(
                  color: _purple,
                  letterSpacing: 1.8,
                  fontSize: 12,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 11),
          _heading(_slides[index].$1, centered: !split),
          const SizedBox(height: 14),
          _copy(_slides[index].$2, center: !split),
        ]);
    return SingleChildScrollView(
        child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Center(
                child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 25, vertical: 10),
                    child: split
                        ? Row(children: [
                            Expanded(child: picture),
                            const SizedBox(width: 40),
                            Expanded(child: message)
                          ])
                        : Column(mainAxisSize: MainAxisSize.min, children: [
                            picture,
                            const SizedBox(height: 18),
                            message
                          ])))));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 980),
                  child: Column(children: [
                    Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 16, 0),
                        child: Row(children: [
                          Expanded(
                              child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: _brand())),
                          TextButton(
                              onPressed: widget.onDone,
                              child: const Text('Passer'))
                        ])),
                    Expanded(
                        child: LayoutBuilder(
                            builder: (context, box) => PageView.builder(
                                controller: pages,
                                itemCount: _slides.length,
                                onPageChanged: (index) =>
                                    setState(() => step = index),
                                itemBuilder: (_, index) => slide(index, box)))),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      for (var i = 0; i < _slides.length; i++)
                        Semantics(
                            button: true,
                            selected: step == i,
                            label: 'Page ${i + 1}',
                            child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => jump(i),
                                child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 5, vertical: 15),
                                    child: AnimatedContainer(
                                        duration: Duration(
                                            milliseconds:
                                                MediaQuery.disableAnimationsOf(
                                                        context)
                                                    ? 0
                                                    : 220),
                                        width: i == step ? 34 : 9,
                                        height: 8,
                                        decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(9),
                                            gradient:
                                                i == step ? _sunrise : null,
                                            color:
                                                i == step ? null : _line))))),
                    ]),
                    ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 490),
                        child: Padding(
                            padding: const EdgeInsets.fromLTRB(22, 6, 22, 18),
                            child: _cta(step == 2 ? 'Commencer' : 'Suivant',
                                () => jump(step + 1)))),
                  ])))));
}

Widget onboardingTour() =>
    Builder(builder: (context) => _Intro(onDone: () => Navigator.pop(context)));

Future<void> returnToEntry(BuildContext context, int id) async {
  final state = context.findAncestorStateOfType<_WelcomeFlowState>();
  if (state == null) return;
  final next = id == 4
      ? _Intent.register
      : id == 6 || id == 5
          ? _Intent.recover
          : _Intent.login;
  final choice = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
              title: const Text('Quitter la session ?'),
              content: Text(id == 5
                  ? 'Le code de récupération est affiché une seule fois après inscription ou réinitialisation. Utilise ton code pour renouveler ton accès.'
                  : 'Cette action te déconnectera du compte actuel.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Annuler')),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Continuer'))
              ]));
  if (choice != true || !context.mounted) return;
  state.nextMode = next;
  try {
    await account.logout();
  } catch (_) {/* Local credentials are cleared by logout. */}
}
