part of 'chat_views.dart';

/// Commande en cours entre la cliente et la boutique, rappelée en tête.
class _OrderBanner extends StatelessWidget {
  const new({required this.order, required this.total, this.onOpen});

  final ChatOrder order;
  final Money? total;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final amount = total;
    return Material(
      color: c.background,
      shape: Border(bottom: BorderSide(color: c.hairline)),
      child: InkWell(
        onTap: onOpen,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: DymTokenSize.touchMin),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: DymTokenSpace.s4,
              vertical: DymTokenSpace.s2,
            ),
            child: Row(
              children: [
                Icon(Icons.receipt_long_outlined, color: c.textPrimary),
                const SizedBox(width: DymTokenSpace.s2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.chatActiveOrder,
                        style: t.label.copyWith(color: c.brandDeep),
                      ),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: _orderStatus(l10n, order.status)),
                            if (amount != null)
                              TextSpan(text: ' · ${amount.format()}'),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.body.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                if (onOpen != null)
                  Semantics(
                    label: l10n.chatSeeOrder,
                    child: Icon(
                      Icons.chevron_right_rounded,
                      color: c.brandDeep,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyThread extends StatelessWidget {
  const new({
    required this.name,
    required this.vendor,
    this.orderThread = false,
    this.group = false,
  });

  final String name;
  final bool vendor;

  /// Groupe (spec 112).
  final bool group;

  /// Fil d'une commande (spec 109).
  final bool orderThread;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(DymTokenSpace.s4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: c.muted,
              child: Icon(
                Icons.chat_bubble_outline_rounded,
                size: 30,
                color: c.brandDeep,
              ),
            ),
            const SizedBox(height: DymTokenSpace.s3),
            Text(
              group
                  ? l10n.chatEmptyGroup
                  : orderThread
                  ? l10n.chatEmptyOrderThread
                  : name.isEmpty
                  ? l10n.chatEmptyThread
                  : (vendor
                        ? l10n.chatEmptyThreadClient(name)
                        : l10n.chatEmptyThreadStore(name)),
              textAlign: TextAlign.center,
              style: t.body.copyWith(color: c.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _DaySeparator extends StatelessWidget {
  const new({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s3),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: DymTokenSpace.s3,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: c.muted,
            borderRadius: BorderRadius.circular(DymTokenRadius.chip),
          ),
          child: Text(
            label,
            style: context.dym.text.label.copyWith(
              color: c.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// Réponses rapides, au-dessus du champ (défilement horizontal).
class _QuickReplies extends StatelessWidget {
  const new({required this.vm});

  final ChatViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return SizedBox(
      height: DymTokenSize.touchMin + DymTokenSpace.s2,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: DymPageMetrics.gutter,
          vertical: 4,
        ),
        children: [
          for (final reply in vm.quickReplies)
            Padding(
              padding: const EdgeInsets.only(right: DymTokenSpace.s1),
              child: OutlinedButton(
                onPressed: () => vm.sendText(quickReplyText(l10n, reply)),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, DymTokenSize.touchMin),
                  padding: const EdgeInsets.symmetric(
                    horizontal: DymTokenSpace.s3,
                  ),
                  foregroundColor: c.textPrimary,
                  backgroundColor: c.card,
                  side: BorderSide(color: c.lineStrong),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(DymTokenRadius.chip),
                  ),
                  textStyle: t.label.copyWith(fontWeight: FontWeight.w600),
                ),
                child: Text(quickReplyText(l10n, reply)),
              ),
            ),
        ],
      ),
    );
  }
}
