part of 'chat_views.dart';

/// Heure courte (aujourd'hui), « hier », sinon la date.
String chatTime(BuildContext context, DateTime at, DateTime now) {
  final local = at.toLocal();
  final today = DateUtils.dateOnly(now.toLocal());
  final day = DateUtils.dateOnly(local);
  if (day == today) return TimeOfDay.fromDateTime(local).format(context);
  if (today.difference(day).inDays == 1) {
    return DymLocalizations.of(context).timeYesterday;
  }
  return MaterialLocalizations.of(context).formatShortMonthDay(local);
}

/// Heure d'un message dans le fil (le jour est dans le séparateur).
String chatClock(BuildContext context, DateTime at) =>
    TimeOfDay.fromDateTime(at.toLocal()).format(context);

String _capitalized(String s) =>
    s.isEmpty ? s : s.characters.first.toUpperCase() + s.substring(1);

/// Séparateur de jour : « Aujourd'hui », « Hier », sinon la date.
String chatDayLabel(BuildContext context, DateTime day, DateTime now) {
  final l10n = DymLocalizations.of(context);
  final today = DateUtils.dateOnly(now.toLocal());
  final days = today.difference(day).inDays;
  if (days == 0) return _capitalized(l10n.chatToday);
  if (days == 1) return _capitalized(l10n.timeYesterday);
  return MaterialLocalizations.of(context).formatMediumDate(day);
}

/// Aperçu d'un dernier message (« Toi : » quand il vient de moi).
String chatPreview(DymLocalizations l10n, ChatMessage? m, [ChatRole? me]) {
  final text = switch (m) {
    null => '',
    ChatMessage(deleted: true) => l10n.chatDeletedMessage,
    ChatMessage(kind: MessageKind.file, :final fileName) =>
      fileName ?? l10n.chatDocument,
    ChatMessage(kind: MessageKind.image) => l10n.chatPhoto,
    ChatMessage(kind: MessageKind.audio) => l10n.chatVoicePreview,
    ChatMessage(kind: MessageKind.call) => l10n.chatCallPreview,
    ChatMessage(kind: MessageKind.video) => l10n.chatVideo,
    ChatMessage(kind: MessageKind.location) => l10n.chatLocation,
    ChatMessage(kind: MessageKind.quote) => l10n.chatQuote,
    ChatMessage(kind: MessageKind.paymentRequest) => l10n.chatPaymentRequest,
    ChatMessage(kind: MessageKind.coupon) => l10n.chatCouponSend,
    ChatMessage(kind: MessageKind.product, :final product) =>
      l10n.chatProductPreview(product?.name ?? ''),
    ChatMessage(:final body) => body ?? '',
  };
  if (m == null || me == null || !m.fromMe(me) || text.isEmpty) return text;
  return l10n.chatYou(text);
}

/// Texte d'une réponse rapide.
String quickReplyText(DymLocalizations l10n, QuickReply reply) =>
    switch (reply) {
      QuickReply.isAvailable => l10n.chatQuickIsAvailable,
      QuickReply.price => l10n.chatQuickPrice,
      QuickReply.deliveryToday => l10n.chatQuickDeliveryToday,
      QuickReply.thanks => l10n.chatQuickThanks,
      QuickReply.yesAvailable => l10n.chatQuickYesAvailable,
      QuickReply.soldOut => l10n.chatQuickSoldOut,
      QuickReply.preparing => l10n.chatQuickPreparing,
      QuickReply.thanksOrder => l10n.chatQuickThanksOrder,
      QuickReply.onMyWay => l10n.chatQuickOnMyWay,
      QuickReply.atTheDoor => l10n.chatQuickAtTheDoor,
      QuickReply.cantFind => l10n.chatQuickCantFind,
    };

String _orderStatus(DymLocalizations l10n, OrderStatus status) =>
    switch (status) {
      OrderStatus.pending => l10n.orderStatusPending,
      OrderStatus.accepted => l10n.orderStatusAccepted,
      OrderStatus.preparing => l10n.orderStatusPreparing,
      OrderStatus.ready => l10n.orderStatusReady,
      OrderStatus.outForDelivery => l10n.orderStatusOutForDelivery,
      OrderStatus.delivered => l10n.orderStatusDelivered,
      OrderStatus.refused => l10n.orderStatusRefused,
      OrderStatus.cancelled => l10n.orderStatusCancelled,
      OrderStatus.unknown => l10n.chatActiveOrder,
    };

IconData? _previewIcon(MessageKind? kind) => switch (kind) {
  MessageKind.image => Icons.photo_camera_rounded,
  MessageKind.audio => Icons.mic_rounded,
  MessageKind.call => Icons.call_rounded,
  MessageKind.product => Icons.sell_rounded,
  MessageKind.video => Icons.videocam_rounded,
  MessageKind.location => Icons.place_rounded,
  MessageKind.quote => Icons.request_quote_outlined,
  MessageKind.paymentRequest => Icons.payments_outlined,
  MessageKind.coupon => Icons.local_offer_outlined,
  MessageKind.file => Icons.description_rounded,
  _ => null,
};

class _State extends StatelessWidget {
  const new({required this.failure, required this.onRetry});

  final Failure? failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final current = failure;
    if (current == null) {
      return Center(
        child: CircularProgressIndicator(color: context.dym.colors.brand),
      );
    }
    final offline = current is NetworkFailure;
    return DymStateView(
      kind: offline ? DymStateKind.offline : DymStateKind.error,
      title: offline ? l10n.errorOffline : l10n.errorGeneric,
      message: '',
      actionLabel: l10n.retry,
      onAction: onRetry,
    );
  }
}

/// Bandeau discret « hors ligne ».
class _OfflineNote extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s1),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.cloud_off_rounded, size: 18, color: c.textSecondary),
          const SizedBox(width: DymTokenSpace.s1),
          Flexible(
            child: Text(
              DymLocalizations.of(context).chatOffline,
              style: t.label.copyWith(color: c.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const new({required this.name, required this.radius, this.icon});

  final String name;
  final double radius;

  /// Groupe (spec 112) : une icône au lieu de l'initiale.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final glyph = icon;
    return CircleAvatar(
      radius: radius,
      backgroundColor: c.muted,
      child: glyph != null
          ? Icon(glyph, color: c.textPrimary, size: radius)
          : Text(
              name.isEmpty ? '?' : name.characters.first.toUpperCase(),
              style: context.dym.text.title.copyWith(
                fontSize: radius * 0.8,
                color: c.brandDeep,
              ),
            ),
    );
  }
}
