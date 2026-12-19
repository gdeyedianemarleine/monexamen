import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

const ink = Color(0xff162348);
const iris = Color(0xff5145cd);
const jade = Color(0xff08776e);
const sun = Color(0xffffc95e);
const mist = Color(0xfff4f6fc);
const edge = Color(0xffdce2f1);

ThemeData missionTheme({bool dark = false, bool contrast = false}) {
  final base = ThemeData(
      useMaterial3: true,
      fontFamily: 'Roboto',
      fontFamilyFallback: const ['DejaVu'],
      colorScheme: ColorScheme.fromSeed(
          seedColor: iris,
          brightness: dark ? Brightness.dark : Brightness.light,
          contrastLevel: contrast ? 1 : 0));
  final cs = dark || contrast
      ? base.colorScheme
      : base.colorScheme.copyWith(
          primary: iris,
          secondary: jade,
          onSurface: ink,
          surface: Colors.white,
          outlineVariant: edge,
          primaryContainer: const Color(0xffeae7ff),
          onPrimaryContainer: const Color(0xff332591));
  final surface = cs.surface;
  final curve = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  OutlineInputBorder outline(Color color, [double width = 1]) =>
      OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: color, width: width));
  return base.copyWith(
      colorScheme: cs,
      scaffoldBackgroundColor: dark ? const Color(0xff101327) : mist,
      textTheme: base.textTheme
          .apply(bodyColor: cs.onSurface, displayColor: cs.onSurface)
          .copyWith(
              headlineSmall: base.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.65,
                  color: cs.onSurface),
              titleLarge: base.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.45,
                  color: cs.onSurface),
              titleMedium: base.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700, color: cs.onSurface)),
      appBarTheme: AppBarThemeData(
          backgroundColor: dark ? cs.surface : mist,
          surfaceTintColor: Colors.transparent,
          foregroundColor: cs.onSurface,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -.45,
              color: cs.onSurface)),
      cardTheme: CardThemeData(
          elevation: 0,
          color: surface,
          margin: const EdgeInsets.symmetric(vertical: 5),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(21),
              side:
                  BorderSide(color: cs.outlineVariant.withValues(alpha: .64)))),
      inputDecorationTheme: InputDecorationThemeData(
          filled: true,
          fillColor: surface,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
          border: outline(cs.outlineVariant),
          enabledBorder: outline(cs.outlineVariant),
          focusedBorder: outline(cs.primary, 2),
          errorBorder: outline(cs.error),
          focusedErrorBorder: outline(cs.error, 2)),
      navigationBarTheme: NavigationBarThemeData(
          height: 72,
          backgroundColor: surface,
          indicatorColor: cs.primaryContainer,
          elevation: 0,
          labelTextStyle: WidgetStatePropertyAll(TextStyle(
              fontFamily: 'Roboto',
              color: cs.onSurface,
              fontWeight: FontWeight.bold,
              fontSize: 12))),
      listTileTheme: ListTileThemeData(
          shape: curve,
          iconColor: cs.primary,
          titleTextStyle: TextStyle(
              fontFamily: 'Roboto',
              color: cs.onSurface,
              fontWeight: FontWeight.w600,
              fontSize: 16)),
      dividerTheme: DividerThemeData(color: cs.outlineVariant, thickness: 1),
      expansionTileTheme: ExpansionTileThemeData(
          shape: curve, collapsedShape: curve, iconColor: cs.primary),
      chipTheme: base.chipTheme.copyWith(
          backgroundColor: surface,
          selectedColor: cs.primaryContainer,
          side: BorderSide(color: cs.outlineVariant),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              shape: curve,
              textStyle: const TextStyle(fontFamily: 'Roboto', fontSize: 15, fontWeight: FontWeight.bold))),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48), shape: curve, side: BorderSide(color: cs.outlineVariant))),
      snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: ink, contentTextStyle: const TextStyle(fontFamily: 'Roboto', color: Colors.white, fontSize: 15, height: 1.38), shape: curve, actionTextColor: sun, elevation: 4, showCloseIcon: true, closeIconColor: Colors.white),
      dialogTheme: DialogThemeData(backgroundColor: surface, elevation: 12, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)), titleTextStyle: TextStyle(fontFamily: 'Roboto', color: cs.onSurface, fontSize: 21, fontWeight: FontWeight.bold)),
      bottomSheetTheme: BottomSheetThemeData(showDragHandle: true, backgroundColor: surface, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26)))),
      progressIndicatorTheme: ProgressIndicatorThemeData(linearTrackColor: cs.primaryContainer, color: cs.primary, linearMinHeight: 7, borderRadius: BorderRadius.circular(12)),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder()
      }));
}

class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.child, this.millis = 430});
  final Widget child;
  final int millis;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: millis),
        curve: Curves.easeOutCubic,
        child: child,
        builder: (_, t, c) => Transform.translate(
            offset: Offset(0, 14 * (1 - t)),
            child: Opacity(opacity: .3 + .7 * t, child: c)));
  }
}

void missionToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
        content: Row(children: [
      const Icon(Icons.info_outline_rounded, color: sun, size: 21),
      const SizedBox(width: 10),
      Expanded(child: Text(message))
    ])));
}

class GlassSheet extends StatelessWidget {
  const GlassSheet({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5), child: child);
  }
}

/// Two separate, rotating elliptical orbits surround an open book.
class StudyArt extends StatelessWidget {
  const StudyArt({super.key});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
      child: RepaintBoundary(
          child: TweenAnimationBuilder<double>(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 2100),
              curve: Curves.easeOutCubic,
              tween: Tween(begin: 0, end: 1),
              builder: (_, v, child) => CustomPaint(
                  painter: _StudyPainter(v), size: Size.infinite))));
}

class _StudyPainter extends CustomPainter {
  _StudyPainter(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final c = canvas;
    c.translate(size.width / 2, size.height / 2);
    final k = math.min(size.width / 240, size.height / 210);
    c.scale(k);
    c.translate(0, 15 * (1 - t));
    final brush = Paint()..isAntiAlias = true;
    void fill(Path p, Color color) {
      c.drawPath(p, brush..color = color);
    }

    void dot(double x, double y, double r, Color color) {
      c.drawCircle(Offset(x, y), r, brush..color = color);
    }

    void star(double x, double y, double r, Color color) {
      c.save();
      c.translate(x, y);
      c.rotate((1 - t) * 1.6);
      fill(
          Path()
            ..moveTo(0, -r)
            ..quadraticBezierTo(1, -1, r, 0)
            ..quadraticBezierTo(1, 1, 0, r)
            ..quadraticBezierTo(-1, 1, -r, 0)
            ..quadraticBezierTo(-1, -1, 0, -r),
          color);
      c.restore();
    }

    dot(0, 0, 85, const Color(0x164cdfef));
    for (int i = 0; i < 2; i++) {
      c.save();
      c.rotate(i == 0 ? -.52 : .54);
      c.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 231, height: 106),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.35
            ..color = const Color(0x54ffffff));
      final a = 3.6 * t + i * 3.1;
      dot(115 * math.cos(a), 53 * math.sin(a), 5,
          i == 0 ? sun : const Color(0xff68efda));
      c.restore();
    }
    c.save();
    c.rotate(-.12 * (1 - t));
    c.translate(0, 6 * math.sin(t * math.pi));
    for (final side in [-1.0, 1.0]) {
      c.save();
      c.scale(side, 1);
      Path leaf(double d, double w) => Path()
        ..moveTo(0, 27 + d)
        ..quadraticBezierTo(33, 3 + d, w, 8 + d)
        ..lineTo(w - 10, 62 + d)
        ..quadraticBezierTo(32, 58 + d, 0, 79 + d)
        ..close();
      fill(leaf(8, 88), const Color(0xff171366));
      fill(leaf(4, 87), const Color(0xff55e3cb));
      fill(leaf(0, 81), const Color(0xffc6c8ff));
      fill(leaf(-4, 80), side < 0 ? Colors.white : const Color(0xffeeecff));
      for (int i = 0; i < 3; i++) {
        final y = 30.0 + i * 10;
        c.drawPath(
            Path()
              ..moveTo(11, y)
              ..quadraticBezierTo(32, y - 13, 60 - i * 4, y - 12),
            Paint()
              ..strokeCap = StrokeCap.round
              ..strokeWidth = 3
              ..color = const Color(0xffbfc1f5)
              ..style = PaintingStyle.stroke);
      }
      c.restore();
    }
    c.restore();
    c.save();
    c.translate(0, -33 + 14 * (1 - t));
    c.rotate(-.12);
    fill(
        Path()
          ..moveTo(-38, 2)
          ..lineTo(-38, 28)
          ..quadraticBezierTo(0, 52, 38, 28)
          ..lineTo(38, 2)
          ..close(),
        const Color(0xff211e72));
    fill(
        Path()
          ..moveTo(-67, 0)
          ..lineTo(0, -27)
          ..lineTo(67, 0)
          ..lineTo(0, 29)
          ..close(),
        const Color(0xffffa330));
    fill(
        Path()
          ..moveTo(-67, -5)
          ..lineTo(0, -32)
          ..lineTo(67, -5)
          ..lineTo(0, 22)
          ..close(),
        sun);
    c.drawPath(
        Path()
          ..moveTo(0, -6)
          ..lineTo(53, 3)
          ..lineTo(53, 31),
        Paint()
          ..strokeWidth = 3
          ..color = const Color(0xff783c27)
          ..style = PaintingStyle.stroke);
    dot(0, -6, 5, ink);
    dot(53, 31, 4, sun);
    fill(
        Path()
          ..moveTo(53, 30)
          ..lineTo(47, 44)
          ..lineTo(59, 44)
          ..close(),
        sun);
    c.restore();
    star(-75, -49, 13, Colors.white);
    star(76, -67, 11, const Color(0xff77fae2));
    star(93, 37, 11, sun);
    star(-76, 72, 9, Colors.white);
  }

  @override
  bool shouldRepaint(_StudyPainter old) => old.t != t;
}

Future<T?> missionDialog<T>(
        {required BuildContext context, required WidgetBuilder builder}) =>
    showGeneralDialog<T>(
        context: context,
        barrierDismissible: true,
        barrierLabel:
            MaterialLocalizations.of(context).modalBarrierDismissLabel,
        barrierColor: const Color(0x68142040),
        transitionDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 280),
        pageBuilder: (ctx, _, __) =>
            GlassSheet(child: Builder(builder: builder)),
        transitionBuilder: (_, a, __, child) => FadeTransition(
            opacity: a,
            child: ScaleTransition(
                scale: Tween<double>(begin: .95, end: 1).animate(
                    CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
                child: child)));
