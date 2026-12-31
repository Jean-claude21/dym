part of 'chat_views.dart';

String _clockOf(Duration d) {
  final s = d.inSeconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Vocal en cours : point rouge, secondes qui défilent, onde du micro.
/// Tenu : « glisse pour annuler » et cadenas ; verrouillé : corbeille et
/// envoi.
class _RecordingBar extends StatelessWidget {
  const new({
    required this.vm,
    required this.held,
    required this.drag,
    required this.onHoldMove,
    required this.onHoldEnd,
  });

  final ChatViewModel vm;
  final bool held;
  final Offset drag;
  final GestureLongPressMoveUpdateCallback onHoldMove;
  final VoidCallback onHoldEnd;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final elapsed = Semantics(
      liveRegion: true,
      label: l10n.chatVoiceRecording,
      child: Text(
        _clockOf(vm.recordElapsed),
        style: t.title.copyWith(
          fontSize: 18,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
    final dot = _Blink(
      child: Icon(
        Icons.fiber_manual_record_rounded,
        color: c.pimentStrong,
        size: 18,
      ),
    );
    if (!vm.recordLocked) {
      // Doigt sur le micro : le bouton reste sous le doigt.
      final cancelProgress = (drag.dx / -110).clamp(0.0, 1.0);
      return Row(
        children: [
          dot,
          const SizedBox(width: DymTokenSpace.s1),
          elapsed,
          const SizedBox(width: DymTokenSpace.s2),
          Expanded(
            child: Opacity(
              opacity: 1 - cancelProgress * 0.7,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.chevron_left_rounded, color: c.textSecondary),
                  Flexible(
                    child: Text(
                      l10n.chatVoiceSlideCancel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.label.copyWith(color: c.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.lock_outline_rounded,
                color: c.textSecondary,
                semanticLabel: l10n.chatVoiceLock,
              ),
              Icon(Icons.keyboard_arrow_up_rounded, color: c.textSecondary),
            ],
          ),
          const SizedBox(width: DymTokenSpace.s1),
          GestureDetector(
            onLongPressMoveUpdate: onHoldMove,
            onLongPressEnd: (_) => onHoldEnd(),
            child: Transform.translate(
              offset: Offset(drag.dx.clamp(-110, 0), drag.dy.clamp(-80, 0)),
              child: CircleAvatar(
                radius: 30,
                backgroundColor: c.brand,
                child: Icon(Icons.mic_rounded, color: c.onBrand, size: 30),
              ),
            ),
          ),
        ],
      );
    }
    return Row(
      children: [
        IconButton(
          tooltip: l10n.chatVoiceCancel,
          onPressed: vm.cancelRecording,
          icon: Icon(Icons.delete_rounded, color: c.pimentStrong),
        ),
        dot,
        const SizedBox(width: DymTokenSpace.s1),
        elapsed,
        const SizedBox(width: DymTokenSpace.s2),
        Expanded(
          child: _Wave(levels: vm.recordLevels, color: c.brandDeep),
        ),
        const SizedBox(width: DymTokenSpace.s2),
        IconButton.filled(
          tooltip: l10n.chatVoiceSend,
          style: IconButton.styleFrom(
            backgroundColor: c.brand,
            minimumSize: const Size(52, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(DymTokenRadius.button),
            ),
          ),
          onPressed: vm.stopAndSendRecording,
          icon: Icon(Icons.send_rounded, color: c.onBrand),
        ),
      ],
    );
  }
}

/// Onde : barres verticales à partir des niveaux (0 à 1).
class _Wave extends StatelessWidget {
  const new({required this.levels, required this.color, this.progress});

  final List<double> levels;
  final Color color;

  /// Partie déjà lue (vocal reçu), nulle pendant l'enregistrement.
  final double? progress;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 32,
    width: double.infinity,
    child: CustomPaint(
      painter: _WavePainter(
        levels: levels.isEmpty ? const [0.1] : levels,
        color: color,
        progress: progress,
      ),
    ),
  );
}

class _WavePainter extends CustomPainter {
  new({required this.levels, required this.color, this.progress});

  final List<double> levels;
  final Color color;
  final double? progress;

  @override
  void paint(Canvas canvas, Size size) {
    const bar = 3.0;
    const gap = 2.0;
    final count = (size.width / (bar + gap)).floor();
    if (count <= 0) return;
    final played = Paint()..color = color;
    final rest = Paint()..color = color.withValues(alpha: 0.35);
    for (var i = 0; i < count; i++) {
      // Barres réparties sur les niveaux connus (les plus récents à droite).
      final index = (i * levels.length / count).floor().clamp(
        0,
        levels.length - 1,
      );
      final h = (0.15 + levels[index] * 0.85) * size.height;
      final x = i * (bar + gap);
      final p = progress;
      final paint = p == null || i / count <= p ? played : rest;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, (size.height - h) / 2, bar, h),
          const Radius.circular(2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.levels != levels || old.progress != progress || old.color != color;
}

/// Clignotement doux (désactivé si l'appareil réduit les animations).
class _Blink extends StatefulWidget {
  const new({required this.child});

  final Widget child;

  @override
  State<_Blink> createState() => _BlinkState();
}

class _BlinkState extends State<_Blink> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween<double>(begin: 1, end: 0.25).animate(_c),
    child: widget.child,
  );
}
