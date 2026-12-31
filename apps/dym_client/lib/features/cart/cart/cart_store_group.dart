part of 'cart_view.dart';

/// « Quand ? » (spec 033) : dès que possible, ou un jour et un créneau.
class _SlotCard extends StatelessWidget {
  const new({required this.vm, required this.slots});

  final CartViewModel vm;
  final DeliverySlots slots;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final material = MaterialLocalizations.of(context);
    final today = DateTime.now();
    String dayLabel(DateTime d) {
      final diff = DateTime(
        d.year,
        d.month,
        d.day,
      ).difference(DateTime(today.year, today.month, today.day)).inDays;
      return switch (diff) {
        0 => l10n.slotToday,
        1 => l10n.slotTomorrow,
        _ => material.formatShortDate(d),
      };
    }

    final chosen = vm.slot;
    final shown = chosen?.date ?? vm.slotDay;
    final day =
        slots.days.where((d) => d.date == shown).firstOrNull ??
        slots.days.first;
    return DymFormSection(
      title: l10n.slotTitle,
      note: slots.required && slots.minDate != null
          ? l10n.slotRequiredFrom(material.formatMediumDate(slots.minDate!))
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: DymTokenSpace.s2,
            runSpacing: DymTokenSpace.s2,
            children: [
              if (!slots.required)
                ChoiceChip(
                  label: Text(l10n.slotAsap),
                  selected: chosen == null,
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: (_) => vm.selectSlot(null),
                ),
              for (final d in slots.days)
                ChoiceChip(
                  label: Text(dayLabel(d.date)),
                  selected: chosen?.date == d.date,
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: (_) => vm.showDay(d.date),
                ),
            ],
          ),
          // Créneaux du jour choisi ; masqués sur « dès que possible ».
          if (chosen != null || slots.required) ...[
            const SizedBox(height: DymTokenSpace.s2),
            Wrap(
              spacing: DymTokenSpace.s2,
              runSpacing: DymTokenSpace.s2,
              children: [
                for (final w in day.windows)
                  ChoiceChip(
                    label: Text(l10n.slotWindow(w.startsAt, w.endsAt)),
                    selected:
                        chosen?.windowId == w.id && chosen?.date == day.date,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => vm.selectSlot(
                      SlotChoice(date: day.date, windowId: w.id),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const new({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return DymContentWidth.form(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
        child: CartCard(
          color: c.tintPeche,
          child: Row(
            children: [
              Icon(Icons.wifi_off_rounded, color: c.textPrimary),
              const SizedBox(width: DymTokenSpace.s2),
              Expanded(child: Text(label, style: context.dym.text.label)),
            ],
          ),
        ),
      ),
    );
  }
}

class _StoreGroup extends StatelessWidget {
  const new({required this.vm, required this.store, required this.locale});

  final CartViewModel vm;
  final CartStoreGroup store;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final origin = originOf(store.origin);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: c.hairline),
        borderRadius: BorderRadius.circular(DymTokenRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Maquette « Raffiné » : photo ronde, nom, origine et quartier.
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Row(
              children: [
                ClipOval(
                  child: ColoredBox(
                    color: c.muted,
                    child: Image(
                      image: DymSizedImage.sized(
                        context,
                        storeFallback(store.origin),
                        36,
                      ),
                      width: 36,
                      height: 36,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        store.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.body.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        [
                          if (origin != null)
                            originLabel(vm.config, store.origin, locale),
                          store.zoneName,
                        ].where((s) => s.isNotEmpty).join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.label.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          for (final issue in store.issues)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: CartIssue(label: storeIssueLabel(l10n, issue)),
            ),
          if (store.longDistance)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: CartIssue(label: l10n.cartLongDistance, blocking: false),
            ),
          Divider(height: 1, color: c.hairline),
          for (final line in store.lines)
            _Line(vm: vm, line: line, locale: locale),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const new({required this.vm, required this.line, required this.locale});

  final CartViewModel vm;
  final CartLine line;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final unit = [
      ?line.variantLabel,
      ?line.unitLabel?.resolve(locale),
    ].join(' · ');
    final amount = vm.money(line.amountMinor);
    final unitPrice = vm.money(line.unitPriceMinor);
    final meta = [
      if (unit.isNotEmpty) unit,
      if (amount != null) amount.format(),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ProductThumb(
                size: 52,
                image: switch (line.photoKey) {
                  final key? => vm.service.photo(key),
                  null => null,
                },
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                    if (meta.isNotEmpty)
                      Text(
                        meta,
                        style: t.label.copyWith(color: c.textSecondary),
                      ),
                    // Plus d'une unité : le calcul, pour vérifier d'un coup
                    // d'œil.
                    if (line.quantity > 1 && unitPrice != null)
                      Text(
                        l10n.cartLineTimes(line.quantity, unitPrice.format()),
                        style: t.label.copyWith(color: c.textSecondary),
                      ),
                    if (line.haggled || line.groupPriced)
                      Row(
                        children: [
                          Icon(
                            line.groupPriced
                                ? Icons.groups_outlined
                                : Icons.handshake_outlined,
                            size: 16,
                            color: c.brand,
                          ),
                          const SizedBox(width: DymTokenSpace.s1),
                          Flexible(
                            child: Text(
                              line.groupPriced
                                  ? l10n.groupBuyCartBadge
                                  : l10n.haggleCartBadge,
                              style: t.label.copyWith(color: c.brand),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              DymQuantityStepper(
                quantity: line.quantity,
                dense: true,
                max: line.stockQuantity ?? 99,
                decreaseLabel: l10n.productStockDecrease,
                increaseLabel: l10n.productStockIncrease,
                onChanged: (q) => vm.setQuantity(line.variantId, q),
              ),
            ],
          ),
          for (final issue in line.issues)
            CartIssue(
              label: lineIssueLabel(l10n, line, issue),
              blocking: issue != CartLineIssue.priceChanged,
            ),
        ],
      ),
    );
  }
}
