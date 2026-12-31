part of 'chat_views.dart';

class _Photo extends StatelessWidget {
  const new({
    required this.vm,
    required this.meta,
    this.url,
    this.bytes,
    this.mine = true,
  });

  final bool mine;
  final String? url;
  final Uint8List? bytes;
  final ChatViewModel vm;
  final Widget meta;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    Widget frame(Widget icon) => ColoredBox(
      color: c.muted,
      child: Center(child: icon),
    );
    final placeholder = frame(
      Icon(
        Icons.photo_rounded,
        size: 32,
        color: c.brandDeep,
        semanticLabel: l10n.chatPhoto,
      ),
    );
    final local = bytes;
    final remote = url;
    final image = local != null
        ? Image.memory(local, fit: BoxFit.cover, semanticLabel: l10n.chatPhoto)
        : remote == null
        ? placeholder
        : Image(
            image: vm.service.mediaImage(remote),
            fit: BoxFit.cover,
            semanticLabel: l10n.chatPhoto,
            // Photo illisible : un cadre menthe, jamais une icône flottante.
            errorBuilder: (_, _, _) => placeholder,
          );
    final full = local != null
        ? MemoryImage(local)
        : remote == null
        ? null
        : vm.service.mediaImage(remote);
    return Column(
      crossAxisAlignment: mine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(DymTokenRadius.tile),
          child: SizedBox(
            width: 220,
            height: 165,
            child: full == null
                ? image
                : Semantics(
                    button: true,
                    label: l10n.chatFullScreen,
                    child: InkWell(
                      onTap: () => unawaited(_openPhoto(context, full)),
                      child: image,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 2),
        meta,
      ],
    );
  }
}

/// Vignette produit sans photo : la feuille sur menthe, comme partout.
Widget _leaf(DymColors c) => ColoredBox(
  color: c.muted,
  child: Icon(Icons.eco_outlined, color: c.brandDeep, size: 40),
);

class _ProductCard extends StatelessWidget {
  const new({
    required this.message,
    required this.vm,
    required this.meta,
    this.onAddToCart,
    this.onOpenProduct,
  });

  final ChatMessage message;
  final ChatViewModel vm;
  final Widget meta;
  final Future<void> Function(CatalogItem item)? onAddToCart;
  final ValueChanged<String>? onOpenProduct;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final item = message.product;
    if (item == null) {
      return Container(
        padding: const EdgeInsets.all(DymTokenSpace.s3),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(DymTokenRadius.tile),
          border: Border.all(color: c.hairline),
        ),
        child: Text(
          l10n.chatProductUnavailable,
          style: t.body.copyWith(color: c.textSecondary),
        ),
      );
    }
    final price = vm.price(item);
    final add = onAddToCart;
    final open = onOpenProduct;
    return Material(
      color: c.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DymTokenRadius.tile),
        side: BorderSide(color: c.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: open == null ? null : () => open(item.id),
        child: Padding(
          padding: const EdgeInsets.all(DymTokenSpace.s2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(DymTokenRadius.chip),
                child: SizedBox(
                  width: 80,
                  height: 80,
                  child: item.photoKey == null
                      ? _leaf(c)
                      : Image(
                          image: vm.service.productPhoto(item.photoKey!),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _leaf(c),
                        ),
                ),
              ),
              const SizedBox(width: DymTokenSpace.s2),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(item.name, style: t.title.copyWith(fontSize: 17)),
                    Wrap(
                      spacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (item.unitLabel case final unit?)
                          Text(unit.resolve(locale), style: t.body),
                        if (price != null)
                          MoneyText(price, size: 17, color: c.brandDeep),
                      ],
                    ),
                    if (add != null && item.available) ...[
                      const SizedBox(height: DymTokenSpace.s1),
                      DymButton(
                        label: l10n.chatAddToCart,
                        icon: Icons.add_shopping_cart_rounded,
                        variant: DymButtonVariant.secondary,
                        compact: true,
                        expanded: false,
                        onPressed: () => add(item),
                      ),
                    ],
                    const SizedBox(height: 2),
                    meta,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Vocal : lecture et pause, onde qui avance, temps écoulé, vitesse.
class _AudioBubble extends StatelessWidget {
  const new({
    required this.message,
    required this.vm,
    required this.mine,
    required this.meta,
  });

  final ChatMessage message;
  final ChatViewModel vm;
  final bool mine;
  final Widget meta;

  /// Onde stable propre à chaque vocal (dérivée de son identifiant).
  static List<double> _shape(String id) {
    var seed = id.hashCode;
    return [
      for (var i = 0; i < 32; i++)
        () {
          seed = (seed * 1103515245 + 12345) & 0x7fffffff;
          return 0.2 + (seed % 80) / 100;
        }(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final current = vm.playingId == message.id;
    final playing = current && !vm.playPaused;
    final total = Duration(milliseconds: message.durationMs ?? 0);
    final shown = current ? vm.playPosition : total;
    return Container(
      width: 270,
      padding: const EdgeInsets.fromLTRB(4, 4, DymTokenSpace.s2, 6),
      decoration: BoxDecoration(
        color: mine ? c.muted : c.card,
        borderRadius: BorderRadius.circular(DymTokenRadius.card),
        border: mine ? null : Border.all(color: c.hairline),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: playing ? l10n.chatVoicePause : l10n.chatVoicePlay,
            onPressed: vm.mediaUrl(message.id) == null
                ? null
                : () => vm.togglePlay(message),
            icon: Icon(
              playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: c.brandDeep,
              size: 32,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _Wave(
                  levels: _shape(message.id),
                  color: c.brandDeep,
                  progress: vm.progressOf(message),
                ),
                Row(
                  children: [
                    Text(
                      _clockOf(shown),
                      style: t.label.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const Spacer(),
                    meta,
                  ],
                ),
              ],
            ),
          ),
          if (current)
            TextButton(
              onPressed: vm.cycleSpeed,
              style: TextButton.styleFrom(
                minimumSize: const Size(48, DymTokenSize.touchMin),
                foregroundColor: c.brandDeep,
              ),
              child: Semantics(
                label: l10n.chatVoiceSpeed,
                child: Text(
                  '${vm.playSpeed == 1.5 ? '1,5' : vm.playSpeed.toInt()}×',
                  style: t.label.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Résumé d'un appel dans le fil.
class _CallBubble extends StatelessWidget {
  const new({required this.message, required this.meta});

  final ChatMessage message;
  final Widget meta;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final call = message.call;
    final video = call?.kind == CallKind.video;
    final label = switch (call?.status) {
      // Jamais « 0 min » : un appel coupé aussitôt dit seulement sa fin.
      CallStatus.ended when (call?.durationS ?? 0) == 0 => l10n.callEnded,
      CallStatus.ended => l10n.callSummaryEnded((call!.durationS! / 60).ceil()),
      CallStatus.declined => l10n.callDeclined,
      _ => l10n.callMissed,
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DymTokenSpace.s3,
        vertical: DymTokenSpace.s2,
      ),
      decoration: BoxDecoration(
        color: c.muted,
        borderRadius: BorderRadius.circular(DymTokenRadius.card),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            video ? Icons.videocam_rounded : Icons.call_rounded,
            color: c.brandDeep,
          ),
          const SizedBox(width: DymTokenSpace.s2),
          Flexible(child: Text(label, style: t.label)),
          const SizedBox(width: DymTokenSpace.s2),
          meta,
        ],
      ),
    );
  }
}
