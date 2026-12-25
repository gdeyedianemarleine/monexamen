part of 'practice.dart';

/// Un double appui ou une même frappe ne déclenche qu’une seule étape.
mixin _Pace<T extends StatefulWidget> on State<T> {
  Timer? _hold;
  bool get held => _hold?.isActive ?? false;
  void hold() {
    _hold?.cancel();
    _hold = Timer(const Duration(milliseconds: 250), () {});
  }

  void release() => _hold?.cancel();
}

/// Entrée douce d’une question ou d’une correction.
class _Enter extends StatelessWidget {
  const _Enter({super.key, required this.child, this.shift = 22});
  final Widget child;
  final double shift;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(
          milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 240),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (_, t, child) => Opacity(
          opacity: .25 + .75 * t,
          child: Transform.translate(
              offset: Offset(shift * (1 - t), 0), child: child)));
}

/// Léger rebond pour une bonne réponse, secousse brève pour une erreur.
class _Verdict extends StatelessWidget {
  const _Verdict({required this.ok, required this.child});
  final bool? ok;
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: ok == null ? 0 : 1),
      duration: Duration(
          milliseconds:
              MediaQuery.disableAnimationsOf(context) || ok == null ? 0 : 380),
      child: child,
      builder: (_, t, child) => ok == false
          ? Transform.translate(
              offset: Offset(7 * (1 - t) * math.sin(t * math.pi * 5), 0),
              child: child)
          : Transform.scale(
              scale: 1 + .025 * math.sin(t * math.pi), child: child));
}

class _ScoreRing extends StatelessWidget {
  const _ScoreRing(this.value);
  final double value;
  @override
  Widget build(BuildContext context) => Semantics(
      label: 'Points obtenus : ${(value * 100).round()} %',
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value),
          duration: Duration(
              milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 900),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => CustomPaint(
              painter: _Ring(v),
              child: SizedBox.square(
                  dimension: 96,
                  child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: FittedBox(
                          child: Text('${(v * 100).round()} %',
                              style: _h.copyWith(fontSize: 24))))))));
}

class _Ring extends CustomPainter {
  _Ring(this.value);
  final double value;
  @override
  bool shouldRepaint(_Ring old) => old.value != value;
  @override
  void paint(Canvas canvas, Size size) {
    final area = (Offset.zero & size).deflate(6);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xffe6e2fa);
    canvas.drawArc(area, 0, math.pi * 2, false, paint);
    if (value > 0)
      canvas.drawArc(area, -math.pi / 2, math.pi * 2 * value, false,
          paint..color = _purple);
  }
}
