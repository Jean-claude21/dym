part of 'chat_views.dart';

/// Coins d'une bulle : le coin du côté de l'auteur est pincé en tête de
/// groupe.
BorderRadius _bubbleRadius({required bool mine, required bool continued}) {
  const r = Radius.circular(14);
  const pinched = Radius.circular(6);
  return BorderRadius.only(
    topLeft: !mine && !continued ? pinched : r,
    topRight: mine && !continued ? pinched : r,
    bottomLeft: r,
    bottomRight: r,
  );
}

/// Heure et état (« envoyé », « vu ») sous un message.
class _Meta extends StatelessWidget {
  const new({
    required this.time,
    required this.onBrand,
    this.mine = false,
    this.seen = false,
    this.delivered = false,
    this.pending = false,
  });

  final String time;
  final bool onBrand;
  final bool mine;
  final bool seen;

  /// Reçu par l'app de l'autre personne (✓✓ sans couleur).
  final bool delivered;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final color = onBrand ? c.onBrand : c.textSecondary;
    final status = pending
        ? l10n.chatSending
        : seen
        ? l10n.chatSeen
        : delivered
        ? l10n.chatDelivered
        : l10n.chatSent;
    // Lu : ✓✓ en couleur (plantain sur la bulle verte, indigo ailleurs).
    final tick = seen ? (onBrand ? c.plantain : c.indigo) : color;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          time,
          style: context.dym.text.label.copyWith(fontSize: 12, color: color),
        ),
        if (mine) ...[
          const SizedBox(width: 4),
          Icon(
            pending
                ? Icons.schedule_rounded
                : (seen || delivered
                      ? Icons.done_all_rounded
                      : Icons.done_rounded),
            size: 16,
            color: tick,
            semanticLabel: status,
          ),
        ],
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const new({
    required this.entry,
    required this.vm,
    this.onAddToCart,
    this.onOpenProduct,
  });

  final ChatMessageEntry entry;
  final ChatViewModel vm;
  final Future<void> Function(CatalogItem item)? onAddToCart;
  final ValueChanged<String>? onOpenProduct;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final message = entry.message;
    final conv = vm.thread?.conversation;
    final mine = message.fromMe(vm.role);
    final clock = chatClock(context, message.createdAt);
    Widget meta({bool onBrand = false}) => _Meta(
      time: clock,
      onBrand: onBrand,
      mine: mine,
      seen: entry.seen,
      delivered: entry.delivered,
    );
    // Citation et « Transféré » : dans la bulle de texte, au-dessus sinon.
    final textKind =
        message.kind == MessageKind.text || message.kind == MessageKind.unknown;
    final top = <Widget>[
      if (message.forwarded) _ForwardedLabel(onBrand: mine && textKind),
      if (message.replyTo case final quote?)
        _QuoteBlock(quote: quote, vm: vm, onBrand: mine && textKind),
    ];
    final content = message.deleted
        ? _DeletedBubble(mine: mine, meta: meta())
        : switch (message.kind) {
            MessageKind.image => _Photo(
              url: vm.mediaUrl(message.id),
              vm: vm,
              meta: meta(),
              mine: mine,
            ),
            MessageKind.video => _VideoBubble(
              message: message,
              vm: vm,
              mine: mine,
              meta: meta(),
            ),
            MessageKind.file => _FileBubble(
              name: message.fileName ?? l10n.chatDocument,
              size: message.fileSize,
              mine: mine,
              meta: meta(),
              onOpen:
                  vm.service.opener == null || vm.mediaUrl(message.id) == null
                  ? null
                  : () => unawaited(vm.openDocument(message)),
            ),
            MessageKind.audio => Column(
              crossAxisAlignment: mine
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _AudioBubble(
                  message: message,
                  vm: vm,
                  mine: mine,
                  meta: meta(),
                ),
                TranscriptLine(message: message, vm: vm),
              ],
            ),
            MessageKind.call => _CallBubble(message: message, meta: meta()),
            // Chat de commerce (spec 099).
            MessageKind.location ||
            MessageKind.quote ||
            MessageKind.paymentRequest ||
            MessageKind.coupon => CommerceBubble(
              message: message,
              vm: vm,
              mine: mine,
              meta: meta(),
            ),
            MessageKind.product => _ProductCard(
              message: message,
              vm: vm,
              meta: meta(),
              onAddToCart: mine ? null : onAddToCart,
              onOpenProduct: onOpenProduct,
            ),
            _ => _TextBubble(
              text: message.body ?? l10n.errorGeneric,
              mine: mine,
              continued: entry.continued,
              meta: meta(onBrand: mine),
              top: top,
            ),
          };
    final framed = !message.deleted && !textKind && top.isNotEmpty
        ? Column(
            crossAxisAlignment: mine
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 280),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: top,
                ),
              ),
              content,
            ],
          )
        : content;
    final withReactions = message.reactions.isEmpty
        ? framed
        : Column(
            crossAxisAlignment: mine
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              framed,
              _ReactionsRow(message: message, vm: vm),
            ],
          );
    // Glisser pour répondre, appui long pour réagir et agir (spec 111).
    final interactive = _SwipeToReply(
      enabled: !message.deleted && !(conv?.closed ?? false),
      onReply: () => vm.startReply(message),
      child: GestureDetector(
        onLongPress: conv?.closed ?? false
            ? null
            : () => unawaited(_messageActions(context, vm, message)),
        child: withReactions,
      ),
    );
    // Fil à plusieurs (spec 109) : le nom de l'auteur au-dessus de sa bulle.
    final many = (conv?.isOrderThread ?? false) || (conv?.isGroup ?? false);
    final named = !mine && !entry.continued && many;
    return _Placed(
      mine: mine,
      continued: entry.continued,
      child: named
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.only(
                    left: DymTokenSpace.s1,
                    bottom: 2,
                  ),
                  child: Text(
                    message.authorName ?? conv!.authorName(message.authorRole),
                    style: context.dym.text.label.copyWith(
                      color: context.dym.colors.brandDeep,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                interactive,
              ],
            )
          : interactive,
    );
  }
}

/// Place une bulle à gauche ou à droite, plus serrée dans un groupe.
class _Placed extends StatelessWidget {
  const new({required this.mine, required this.continued, required this.child});

  final bool mine;
  final bool continued;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: continued ? 2 : DymTokenSpace.s2),
    child: Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.8,
        ),
        child: child,
      ),
    ),
  );
}

class _TextBubble extends StatelessWidget {
  const new({
    required this.text,
    required this.mine,
    required this.continued,
    required this.meta,
    this.faded = false,
    this.top = const [],
  });

  final String text;
  final bool mine;
  final bool continued;
  final Widget meta;
  final bool faded;

  /// « Transféré » et citation, dans la bulle.
  final List<Widget> top;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Opacity(
      opacity: faded ? 0.75 : 1,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          DymTokenSpace.s3,
          DymTokenSpace.s2,
          DymTokenSpace.s2,
          6,
        ),
        // Design « Raffiné » : la bulle reçue sur gris doux, sans contour.
        decoration: BoxDecoration(
          color: mine ? c.brand : c.muted,
          borderRadius: _bubbleRadius(mine: mine, continued: continued),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (top.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: top,
              ),
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Text(
                text,
                style: t.body.copyWith(color: mine ? c.onBrand : c.textPrimary),
              ),
            ),
            meta,
          ],
        ),
      ),
    );
  }
}

/// Message parti de cet appareil : en cours d'envoi, ou en échec avec
/// « Réessayer » et « Supprimer ».
class _OutgoingBubble extends StatelessWidget {
  const new({required this.entry, required this.vm});

  final ChatOutgoingEntry entry;
  final ChatViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final o = entry.message;
    final failed = o.state == OutgoingState.failed;
    final meta = _Meta(
      time: chatClock(context, o.createdAt),
      onBrand: o.kind == MessageKind.text,
      mine: true,
      pending: !failed,
    );
    final Widget content = switch (o.kind) {
      MessageKind.text => _TextBubble(
        text: o.body ?? '',
        mine: true,
        continued: entry.continued,
        meta: meta,
        faded: !failed,
        top: [
          if (o.replyTo case final r?)
            _QuoteBlock(
              quote: MessageQuote(
                id: r.id,
                authorRole: r.authorRole,
                kind: r.kind,
                body: r.body,
              ),
              vm: vm,
              onBrand: true,
            ),
        ],
      ),
      MessageKind.file when o.document != null => _FileBubble(
        name: o.document!.name,
        size: o.document!.size,
        mine: true,
        meta: meta,
        faded: !failed,
      ),
      MessageKind.image when o.photo != null => _Photo(
        bytes: o.photo!.bytes,
        vm: vm,
        meta: meta,
      ),
      _ => Container(
        padding: const EdgeInsets.all(DymTokenSpace.s2),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(DymTokenRadius.tile),
          border: Border.all(color: c.hairline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              o.kind == MessageKind.audio
                  ? Icons.mic_rounded
                  : Icons.sell_rounded,
              color: c.brandDeep,
            ),
            const SizedBox(width: DymTokenSpace.s2),
            Flexible(
              child: Text(
                o.kind == MessageKind.audio
                    ? l10n.chatVoicePreview
                    : l10n.chatShareProduct,
                style: t.body,
              ),
            ),
            const SizedBox(width: DymTokenSpace.s2),
            meta,
          ],
        ),
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _Placed(mine: true, continued: entry.continued, child: content),
        if (failed)
          Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 18,
                color: c.pimentStrong,
              ),
              const SizedBox(width: 4),
              Text(
                o.failure is NetworkFailure
                    ? '${l10n.chatNotSent} · ${l10n.errorOffline}'
                    : l10n.chatNotSent,
                style: t.label.copyWith(
                  color: c.pimentStrong,
                  fontWeight: FontWeight.w700,
                ),
              ),
              TextButton(
                onPressed: () => vm.retry(o),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, DymTokenSize.touchMin),
                  foregroundColor: c.brandDeep,
                ),
                child: Text(l10n.retry),
              ),
              TextButton(
                onPressed: () => vm.discard(o),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, DymTokenSize.touchMin),
                  foregroundColor: c.textSecondary,
                ),
                child: Text(l10n.chatDiscard),
              ),
            ],
          ),
      ],
    );
  }
}
