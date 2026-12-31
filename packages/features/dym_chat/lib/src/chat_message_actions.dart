part of 'chat_views.dart';

/// Réactions sous une bulle : emoji et nombre ; la mienne est entourée.
class _ReactionsRow extends StatelessWidget {
  const new({required this.message, required this.vm});

  final ChatMessage message;
  final ChatViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final mine = message.reactionOf(vm.role);
    return Semantics(
      label: DymLocalizations.of(context).chatReactions,
      child: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Wrap(
          spacing: 4,
          children: [
            for (final r in message.reactions)
              Material(
                color: r.emoji == mine ? c.muted : c.card,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: r.emoji == mine ? c.brand : c.hairline,
                  ),
                ),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => unawaited(vm.react(message, r.emoji)),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 32),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(r.emoji, style: const TextStyle(fontSize: 16)),
                          if (r.count > 1) ...[
                            const SizedBox(width: 2),
                            Text('${r.count}', style: t.label),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Glisser une bulle vers la droite pour y répondre.
class _SwipeToReply extends StatefulWidget {
  const new({required this.onReply, required this.child, this.enabled = true});

  final VoidCallback onReply;
  final Widget child;
  final bool enabled;

  @override
  State<_SwipeToReply> createState() => _SwipeToReplyState();
}

class _SwipeToReplyState extends State<_SwipeToReply> {
  double _dx = 0;
  bool _fired = false;
  static const _trigger = 64.0;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    final c = context.dym.colors;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragUpdate: (d) {
        setState(() => _dx = (_dx + d.delta.dx).clamp(0, _trigger + 16));
        if (!_fired && _dx >= _trigger) {
          _fired = true;
          unawaited(HapticFeedback.selectionClick());
        }
      },
      onHorizontalDragEnd: (_) {
        if (_fired) widget.onReply();
        setState(() {
          _dx = 0;
          _fired = false;
        });
      },
      onHorizontalDragCancel: () => setState(() {
        _dx = 0;
        _fired = false;
      }),
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          if (_dx > 8)
            Opacity(
              opacity: (_dx / _trigger).clamp(0, 1),
              child: CircleAvatar(
                radius: 16,
                backgroundColor: c.muted,
                child: Icon(Icons.reply_rounded, size: 18, color: c.brandDeep),
              ),
            ),
          Transform.translate(offset: Offset(_dx, 0), child: widget.child),
        ],
      ),
    );
  }
}

/// Appui long : réactions rapides, puis répondre, copier, transférer,
/// supprimer.
Future<void> _messageActions(
  BuildContext context,
  ChatViewModel vm,
  ChatMessage m,
) async {
  final c = context.dym.colors;
  final l10n = DymLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final current = m.reactionOf(vm.role);
  unawaited(HapticFeedback.mediumImpact());
  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    backgroundColor: c.card,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: DymTokenLayout.formMax),
    builder: (sheet) => _ActionsSheet(
      vm: vm,
      message: m,
      current: current,
      onPick: (value) => Navigator.pop(sheet, value),
    ),
  );
  if (choice == null || !context.mounted) return;
  if (choice.startsWith('emoji:')) {
    await vm.react(m, choice.substring(6));
    return;
  }
  switch (choice) {
    case 'reply':
      vm.startReply(m);
    case 'copy':
      await Clipboard.setData(ClipboardData(text: m.body ?? ''));
      messenger.showSnackBar(SnackBar(content: Text(l10n.chatCopied)));
    case 'forward':
      final targets = await vm.forwardTargets();
      if (!context.mounted) return;
      if (targets.isEmpty) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.chatForwardNone)));
        return;
      }
      final target = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        backgroundColor: c.card,
        isScrollControlled: true,
        constraints: const BoxConstraints(maxWidth: DymTokenLayout.formMax),
        builder: (sheet) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheet).height * 0.7,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: DymTokenSpace.s3,
                  ),
                  child: Text(
                    l10n.chatForwardTo,
                    style: sheet.dym.text.title.copyWith(fontSize: 22),
                  ),
                ),
                for (final conv in targets)
                  ListTile(
                    minTileHeight: DymTokenSize.touchMin + 8,
                    leading: _Avatar(name: conv.title(vm.role), radius: 20),
                    title: Text(conv.title(vm.role)),
                    onTap: () => Navigator.pop(sheet, conv.id),
                  ),
              ],
            ),
          ),
        ),
      );
      if (target != null && await vm.forward(m, target)) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.chatForwardDone)));
      }
    case 'delete':
      final forAll = vm.canDeleteForAll(m);
      final mode = await showDialog<String>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(l10n.chatDeleteTitle),
          content: m.fromMe(vm.role) && !forAll
              ? Text(l10n.chatDeleteTooLate)
              : null,
          actions: [
            if (forAll)
              TextButton(
                onPressed: () => Navigator.pop(dialog, 'all'),
                style: TextButton.styleFrom(foregroundColor: c.pimentStrong),
                child: Text(l10n.chatDeleteForAll),
              ),
            TextButton(
              onPressed: () => Navigator.pop(dialog, 'me'),
              child: Text(l10n.chatDeleteForMe),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(l10n.cancel),
            ),
          ],
        ),
      );
      if (mode != null) await vm.deleteMessage(m, forAll: mode == 'all');
  }
}

class _ActionsSheet extends StatefulWidget {
  const new({
    required this.vm,
    required this.message,
    required this.current,
    required this.onPick,
  });

  final ChatViewModel vm;
  final ChatMessage message;
  final String? current;
  final ValueChanged<String> onPick;

  @override
  State<_ActionsSheet> createState() => _ActionsSheetState();
}

class _ActionsSheetState extends State<_ActionsSheet> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final m = widget.message;
    Widget action(String value, IconData icon, String label, {Color? color}) =>
        ListTile(
          minTileHeight: DymTokenSize.touchMin + 4,
          leading: Icon(icon, color: color ?? c.brandDeep),
          title: Text(label, style: TextStyle(color: color)),
          onTap: () => widget.onPick(value),
        );
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!m.deleted)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: DymTokenSpace.s2),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final e in quickReactions)
                    _ReactionChoice(
                      emoji: e,
                      selected: e == widget.current,
                      onTap: () => widget.onPick('emoji:$e'),
                    ),
                  IconButton(
                    tooltip: l10n.chatMoreReactions,
                    onPressed: () => setState(() => _all = !_all),
                    icon: Icon(
                      _all ? Icons.expand_less_rounded : Icons.add_rounded,
                    ),
                  ),
                ],
              ),
            ),
          if (_all)
            _EmojiGrid(onPick: (e) => widget.onPick('emoji:$e'), height: 200),
          const Divider(),
          if (!m.deleted) action('reply', Icons.reply_rounded, l10n.chatReply),
          if (!m.deleted && (m.body ?? '').isNotEmpty)
            action('copy', Icons.copy_rounded, l10n.chatCopy),
          if (m.forwardable)
            action('forward', Icons.shortcut_rounded, l10n.chatForward),
          action(
            'delete',
            Icons.delete_outline_rounded,
            l10n.chatDeleteForMe.split(' ').first,
            color: c.pimentStrong,
          ),
        ],
      ),
    );
  }
}

class _ReactionChoice extends StatelessWidget {
  const new({required this.emoji, required this.selected, required this.onTap});

  final String emoji;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return Material(
      color: selected ? c.muted : Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: DymTokenSize.touchMin,
          height: DymTokenSize.touchMin,
          child: Center(
            child: Text(emoji, style: const TextStyle(fontSize: 26)),
          ),
        ),
      ),
    );
  }
}
