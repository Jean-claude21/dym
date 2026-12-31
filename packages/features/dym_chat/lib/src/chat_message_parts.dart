part of 'chat_views.dart';

/// Nom de l'auteur d'un message cité : « Toi » pour moi.
String _authorLabel(DymLocalizations l10n, ChatViewModel vm, String role) {
  if (role == vm.role.code) return l10n.chatYouName;
  return vm.thread?.conversation.authorName(role) ?? '';
}

/// Extrait d'un message cité (texte, sinon sa nature).
String _excerpt(
  DymLocalizations l10n,
  MessageKind kind,
  String? body,
  String? fileName,
) => switch (kind) {
  MessageKind.image => l10n.chatPhoto,
  MessageKind.audio => l10n.chatVoicePreview,
  MessageKind.video => l10n.chatVideo,
  MessageKind.location => l10n.chatLocation,
  MessageKind.file => fileName ?? l10n.chatDocument,
  MessageKind.product => body ?? l10n.chatShareProduct,
  MessageKind.quote => l10n.chatQuote,
  MessageKind.paymentRequest => l10n.chatPaymentRequest,
  MessageKind.coupon => l10n.chatCouponSend,
  MessageKind.call => l10n.chatCallPreview,
  _ => body ?? '',
};

IconData? _kindIcon(MessageKind kind) => switch (kind) {
  MessageKind.image => Icons.photo_camera_rounded,
  MessageKind.audio => Icons.mic_rounded,
  MessageKind.video => Icons.videocam_rounded,
  MessageKind.location => Icons.place_rounded,
  MessageKind.file => Icons.description_rounded,
  MessageKind.product => Icons.sell_rounded,
  _ => null,
};

/// Taille lisible d'un document (« 52 Ko », « 1,4 Mo »).
String _fileSize(BuildContext context, int? bytes) {
  if (bytes == null || bytes <= 0) return '';
  final locale = Localizations.localeOf(context).languageCode;
  final fr = locale == 'fr';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).ceil()} ${fr ? 'Ko' : 'KB'}';
  }
  final mb = (bytes / (1024 * 1024) * 10).round() / 10;
  final text = fr ? '$mb'.replaceAll('.', ',') : '$mb';
  return '$text ${fr ? 'Mo' : 'MB'}';
}

/// Citation dans une bulle : barre de couleur, auteur, extrait. Toucher
/// remonte au message (s'il est chargé).
class _QuoteBlock extends StatelessWidget {
  const new({required this.quote, required this.vm, required this.onBrand});

  final MessageQuote quote;
  final ChatViewModel vm;
  final bool onBrand;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final fg = onBrand ? c.onBrand : c.textPrimary;
    final icon = _kindIcon(quote.kind);
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.fromLTRB(
        DymTokenSpace.s2,
        4,
        DymTokenSpace.s2,
        4,
      ),
      decoration: BoxDecoration(
        color: onBrand
            ? c.onBrand.withValues(alpha: 0.18)
            : c.muted.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(DymTokenRadius.chip),
        border: Border(
          left: BorderSide(color: onBrand ? c.onBrand : c.brand, width: 3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _authorLabel(l10n, vm, quote.authorRole),
            style: t.label.copyWith(
              color: onBrand ? c.onBrand : c.brandDeep,
              fontWeight: FontWeight.w700,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null && !quote.deleted) ...[
                Icon(icon, size: 16, color: fg),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  quote.deleted
                      ? l10n.chatDeletedMessage
                      : _excerpt(l10n, quote.kind, quote.body, null),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.label.copyWith(
                    color: fg,
                    fontStyle: quote.deleted ? FontStyle.italic : null,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// « ↪ Transféré » au-dessus du contenu.
class _ForwardedLabel extends StatelessWidget {
  const new({required this.onBrand});

  final bool onBrand;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final color = onBrand ? c.onBrand : c.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.shortcut_rounded, size: 16, color: color),
          const SizedBox(width: 4),
          Text(
            DymLocalizations.of(context).chatForwarded,
            style: context.dym.text.label.copyWith(
              color: color,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}

/// Message supprimé pour tout le monde.
class _DeletedBubble extends StatelessWidget {
  const new({required this.mine, required this.meta});

  final bool mine;
  final Widget meta;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        DymTokenSpace.s3,
        DymTokenSpace.s2,
        DymTokenSpace.s2,
        6,
      ),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.hairline),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: DymTokenSpace.s2,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.block_rounded, size: 18, color: c.textSecondary),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  DymLocalizations.of(context).chatDeletedMessage,
                  style: context.dym.text.body.copyWith(
                    color: c.textSecondary,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ],
          ),
          meta,
        ],
      ),
    );
  }
}

/// « 3 nouveaux messages ».
class _NewMessagesSeparator extends StatelessWidget {
  const new({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s2),
      child: Row(
        children: [
          Expanded(child: Divider(color: c.brand)),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: DymTokenSpace.s2),
            padding: const EdgeInsets.symmetric(
              horizontal: DymTokenSpace.s3,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: c.muted,
              borderRadius: BorderRadius.circular(DymTokenRadius.chip),
            ),
            child: Text(
              DymLocalizations.of(context).chatNewMessages(count),
              style: context.dym.text.label.copyWith(
                color: c.brandDeep,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(child: Divider(color: c.brand)),
        ],
      ),
    );
  }
}

/// Résultats de la recherche dans la conversation.
class _SearchResults extends StatelessWidget {
  const new({required this.vm});

  final ChatViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final q = vm.searchQuery.trim();
    final results = vm.searchResults;
    if (q.length < 2 || results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(DymTokenSpace.s4),
          child: Text(
            q.length < 2 ? l10n.chatSearchHint : l10n.chatSearchEmpty,
            textAlign: TextAlign.center,
            style: t.body.copyWith(color: c.textSecondary),
          ),
        ),
      );
    }
    return ListView.separated(
      padding: EdgeInsets.symmetric(horizontal: DymLayout.gutter(context)),
      itemCount: results.length,
      separatorBuilder: (_, _) => Divider(height: 1, color: c.hairline),
      itemBuilder: (context, i) {
        final m = results[i];
        final day = MaterialLocalizations.of(context)
            .formatShortMonthDay(m.createdAt.toLocal());
        final text = m.kind == MessageKind.file
            ? (m.fileName ?? '')
            : m.kind == MessageKind.product
            ? (m.product?.name ?? '')
            : (m.body ?? '');
        return DymContentWidth.form(
          child: ListTile(
            minTileHeight: DymTokenSize.touchMin + 8,
            leading: Icon(
              _kindIcon(m.kind) ?? Icons.chat_bubble_outline_rounded,
              color: c.brandDeep,
            ),
            title: _Highlighted(text: text, query: q),
            subtitle: Text(
              '${_authorLabel(l10n, vm, m.authorRole)} · '
              '$day ${chatClock(context, m.createdAt)}',
              style: t.label.copyWith(color: c.textSecondary),
            ),
          ),
        );
      },
    );
  }
}

/// Texte avec la recherche surlignée.
class _Highlighted extends StatelessWidget {
  const new({required this.text, required this.query});

  final String text;
  final String query;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final i = text.toLowerCase().indexOf(query.toLowerCase());
    if (i < 0 || query.isEmpty) {
      return Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: t.body,
      );
    }
    return Text.rich(
      TextSpan(
        style: t.body,
        children: [
          TextSpan(text: text.substring(0, i)),
          TextSpan(
            text: text.substring(i, i + query.length),
            style: TextStyle(
              backgroundColor: c.tintPlantainClair,
              fontWeight: FontWeight.w700,
            ),
          ),
          TextSpan(text: text.substring(i + query.length)),
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}
