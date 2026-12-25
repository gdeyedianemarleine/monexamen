import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Demande confirmation avant de quitter une série en cours.
class LeaveGuard extends StatefulWidget {
  const LeaveGuard(
      {super.key,
      required this.active,
      required this.message,
      this.what = 'série',
      required this.child});
  final bool active;
  final String message;

  /// Nom féminin de ce que l’élève quitte.
  final String what;
  final Widget child;
  @override
  State<LeaveGuard> createState() => _LeaveGuardState();
}

class _LeaveGuardState extends State<LeaveGuard>
    with AutomaticKeepAliveClientMixin {
  BuildContext? _dialog;
  bool _asking = false;

  // Dans une liste, la garde reste en place même hors de l’écran.
  @override
  bool get wantKeepAlive => true;

  @override
  void didUpdateWidget(LeaveGuard old) {
    super.didUpdateWidget(old);
    if (old.active && !widget.active) _dismiss();
  }

  @override
  void dispose() {
    _dismiss();
    super.dispose();
  }

  // Le temps écoulé ou la fin de session rend la question sans objet.
  void _dismiss() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final dialog = _dialog;
        if (dialog != null && dialog.mounted) Navigator.of(dialog).pop(false);
      });

  Future<void> _ask() async {
    if (_asking) return;
    _asking = true;
    final navigator = Navigator.of(context);
    final leave = await showDialog<bool>(
        context: context,
        animationStyle: MediaQuery.disableAnimationsOf(context)
            ? AnimationStyle.noAnimation
            : null,
        builder: (ctx) {
          _dialog = ctx;
          return AlertDialog(
              scrollable: true,
              title: Text('Quitter cette ${widget.what} ?'),
              content: Text(widget.message),
              actions: [
                TextButton(
                    style:
                        TextButton.styleFrom(minimumSize: const Size(48, 48)),
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Quitter sans terminer')),
                FilledButton(
                    style:
                        FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                    autofocus: true,
                    onPressed: () => Navigator.pop(ctx, false),
                    child: Text(
                        'Continuer l${'aeéiou'.contains(widget.what[0]) ? '’' : 'a '}${widget.what}')),
              ]);
        });
    _asking = false;
    _dialog = null;
    if (leave != true || !mounted) return;
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      await SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return PopScope(
        canPop: !widget.active,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _ask();
        },
        child: widget.child);
  }
}
