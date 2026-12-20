import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Placed on the root page so dialogs and pushed routes pop normally.
class ExitGuard extends StatefulWidget {
  const ExitGuard({super.key, required this.child});
  final Widget child;
  @override
  State<ExitGuard> createState() => _ExitGuardState();
}

class _ExitGuardState extends State<ExitGuard> with WidgetsBindingObserver {
  static const interval = Duration(seconds: 2);
  final timer = Stopwatch();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) timer.stop();
  }

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).platform != TargetPlatform.android) {
      return widget.child;
    }
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || !mounted) return;
        final messenger = ScaffoldMessenger.of(context);
        messenger.removeCurrentSnackBar();
        if (timer.isRunning && timer.elapsed < interval) {
          timer.stop();
          SystemNavigator.pop();
          return;
        }
        timer
          ..reset()
          ..start();
        messenger.showSnackBar(
          const SnackBar(
            duration: interval,
            behavior: SnackBarBehavior.floating,
            content: Text('Press Back again to exit Kizuna'),
          ),
        );
      },
      child: Listener(onPointerDown: (_) => timer.stop(), child: widget.child),
    );
  }
}
