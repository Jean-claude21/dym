import 'package:dym_core/dym_core.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

AppLifecycleListener? _life;

/// Relie [AppPresence] à l'app : premier plan, arrière-plan et gestes. Sans
/// effet au second appel.
void watchPresence() {
  if (_life != null) return;
  final presence = AppPresence.instance;
  _life = AppLifecycleListener(
    onResume: () => presence.foreground = true,
    onHide: () => presence.foreground = false,
  );
  GestureBinding.instance.pointerRouter.addGlobalRoute((event) {
    if (event is PointerDownEvent || event is PointerSignalEvent) {
      presence.touch();
    }
  });
}
