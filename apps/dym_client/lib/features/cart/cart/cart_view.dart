import 'dart:async';

import 'package:dym_client/features/cart/cart_service.dart';
import 'package:dym_client/features/cart/cart_viewmodels.dart';
import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_client/features/orders/order_texts.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stacked/stacked.dart';

/// Écran 05 : panier multi-boutiques (sous-paniers, livraison, paiement,
/// total, commande en un tap). Montants calculés par la base.
class CartPageView extends StackedView<CartViewModel> {
  const new({
    required this.service,
    required this.onDelivery,
    required this.onOrdered,
    required this.onBrowse,
    super.key,
    this.onBack,
    this.onSave,
    this.onSendToSpace,
    this.wallet,
  });

  /// Wallet (spec 025) : solde affiché au choix de paiement ; nul : rien.
  final Future<Result<Wallet>> Function()? wallet;

  final CartService service;

  /// Retour ; nul dans l'onglet « Panier ».
  final VoidCallback? onBack;

  /// Écran 34 (adresse, mode par boutique).
  final VoidCallback onDelivery;
  final void Function(Purchase purchase) onOrdered;

  /// Panier vide : retour aux boutiques.
  final VoidCallback onBrowse;

  /// « Enregistrer ce panier » (spec 030) ; absent : masqué.
  final Future<void> Function(BuildContext context)? onSave;

  /// « Envoyer à un espace » (spec 031) ; absent : masqué.
  final Future<void> Function(BuildContext context)? onSendToSpace;

  @override
  CartViewModel viewModelBuilder(BuildContext context) => CartViewModel(
    service: service,
    onOrdered: onOrdered,
    onSuccess: () => unawaited(HapticFeedback.mediumImpact()),
    walletLoader: wallet,
  );

  @override
  void onViewModelReady(CartViewModel viewModel) =>
      viewModel.load().then((_) async {
        await viewModel.loadSlots();
        await viewModel.loadWallet();
      });

  @override
  Widget builder(BuildContext context, CartViewModel viewModel, Widget? child) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final cart = vm.cart;
    final header = CartHeader(
      title: l10n.cartTitle,
      subtitle: cart.isEmpty
          ? null
          : l10n.cartSummary(cart.storeCount, cart.itemCount),
      onBack: onBack,
      trailing: cart.isEmpty || (onSave == null && onSendToSpace == null)
          ? null
          : PopupMenuButton<Future<void> Function(BuildContext)>(
              tooltip: l10n.cartMoreActions,
              icon: Icon(Icons.more_horiz_rounded, color: c.textPrimary),
              onSelected: (action) => unawaited(action(context)),
              itemBuilder: (_) => [
                if (onSave case final save?)
                  PopupMenuItem(
                    value: save,
                    child: ListTile(
                      leading: const Icon(Icons.bookmark_add_rounded),
                      title: Text(l10n.basketSave),
                    ),
                  ),
                if (onSendToSpace case final send?)
                  PopupMenuItem(
                    value: send,
                    child: ListTile(
                      leading: const Icon(Icons.groups_rounded),
                      title: Text(l10n.spaceSendToSpace),
                    ),
                  ),
              ],
            ),
    );

    Widget body;
    if (!vm.ready && cart.isEmpty) {
      body = DiscoveryState(
        failure: vm.isBusy ? null : vm.failure,
        onRetry: vm.load,
      );
    } else if (cart.isEmpty) {
      body = DymStateView(
        kind: DymStateKind.empty,
        title: l10n.cartEmptyTitle,
        message: l10n.cartEmptyMessage,
        actionLabel: l10n.cartBrowse,
        onAction: onBrowse,
      );
    } else {
      body = _CartContent(vm: vm, onDelivery: onDelivery);
    }
    return Scaffold(
      backgroundColor: c.card,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            header,
            if (vm.offline && !cart.isEmpty)
              _OfflineBanner(label: l10n.errorOffline),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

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
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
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

class _CartContent extends StatelessWidget {
  const new({required this.vm, required this.onDelivery});

  final CartViewModel vm;
  final VoidCallback onDelivery;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final cart = vm.cart;
    final progress = vm.freeDeliveryProgress;
    final remaining = vm.money(cart.remainingForFreeMinor);

    final items = <Widget>[
      if (progress != null && remaining != null) ...[
        if (cart.remainingForFreeMinor == 0)
          Row(
            children: [
              Icon(Icons.redeem_rounded, color: c.brand),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.cartFreeReached,
                  style: t.body.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          )
        else
          DymFreeDeliveryGauge(
            lead: l10n.cartFreeLead,
            amount: remaining.format(),
            trail: l10n.cartFreeTrail,
            progress: progress,
          ),
        const SizedBox(height: 20),
      ],
      for (final store in cart.stores) ...[
        _StoreGroup(vm: vm, store: store, locale: locale),
        const SizedBox(height: 12),
      ],
      DymSwitchTile(
        title: l10n.cartSubstitutionTitle,
        subtitle: l10n.cartSubstitutionSubtitle,
        value: vm.substitutionAllowed,
        onChanged: (v) => vm.setSubstitution(allowed: v),
      ),
      const SizedBox(height: 28),
    ];

    final address = vm.deliveryAddress;
    final feeDetail =
        cart.stores.where((s) => s.deliveryFeeMinor > 0).length > 1 &&
        cart.stores.fold(0, (sum, s) => sum + s.deliveryFeeMinor) ==
            cart.deliveryFeeMinor;
    final summary = <Widget>[
      DymFormSection(
        title: l10n.cartDelivery,
        child: _Choice(
          icon: cart.hasDelivery
              ? Icons.place_outlined
              : Icons.storefront_outlined,
          title: !cart.hasDelivery
              ? l10n.cartDeliveryMeta(cart.pickupCount, cart.deliveryMinutes)
              : address == null
              ? l10n.cartAddAddress
              : l10n.cartDeliveryTo(address.zoneName, address.landmark),
          // Dès que possible : l'heure d'arrivée estimée plutôt qu'un délai.
          detail: !cart.hasDelivery
              ? null
              : vm.slot == null
              ? l10n.cartDeliveryEta(
                  cart.pickupCount,
                  shortTime(
                    context,
                    DateTime.now().add(Duration(minutes: cart.deliveryMinutes)),
                  ),
                )
              : l10n.cartDeliveryMeta(cart.pickupCount, cart.deliveryMinutes),
          warn: cart.hasDelivery && address == null,
          action: l10n.cartChange,
          onTap: onDelivery,
        ),
      ),
      if (vm.slots case final slots? when slots.days.isNotEmpty)
        _SlotCard(vm: vm, slots: slots),
      if (cart.paymentMethods.isNotEmpty)
        DymFormSection(
          title: l10n.cartPayment,
          child: LayoutBuilder(
            builder: (context, box) {
              const gap = DymTokenSpace.s2;
              final columns = box.maxWidth >= 320 ? 2 : 1;
              final width = (box.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final m in cart.paymentMethods)
                    SizedBox(
                      width: width,
                      child: _paymentOptionFor(context, vm, m, locale),
                    ),
                ],
              );
            },
          ),
        ),
      SumRow(label: l10n.cartSubtotal, amount: vm.money(cart.subtotalMinor)),
      SumRow(label: l10n.cartDelivery, amount: vm.money(cart.deliveryFeeMinor)),
      // Plusieurs boutiques : les frais de chacune, quand la base les détaille
      // exactement.
      if (feeDetail)
        for (final store in cart.stores.where((s) => s.deliveryFeeMinor > 0))
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: SumRow(
              label: store.name,
              amount: vm.money(store.deliveryFeeMinor),
            ),
          ),
      const SizedBox(height: 8),
      Divider(height: 1, color: c.hairline),
      const SizedBox(height: 8),
      SumRow(
        label: l10n.cartTotal,
        amount: vm.money(cart.totalMinor),
        strong: true,
      ),
    ];

    final error = vm.orderError;
    final issue = error != null || cart.blocking || vm.missingAddress
        ? CartIssue(
            label: error != null
                ? orderErrorLabel(l10n, error)
                : cart.blocking
                ? l10n.cartBlocked
                : l10n.orderErrorAddressRequired,
          )
        : null;
    final order = DymBottomAction(
      label: l10n.cartOrder(vm.money(cart.totalMinor)?.format() ?? ''),
      icon: Icons.shopping_bag_outlined,
      loading: vm.ordering,
      onPressed: vm.canOrder ? vm.order : null,
      leading: issue,
    );

    // Étendue et au-delà : articles à gauche, récapitulatif à droite.
    if (DymWindowClass.of(context) >= DymWindowClass.expanded) {
      return LayoutBuilder(
        builder: (context, box) {
          final inset = DymLayout.sideInset(
            box.maxWidth,
            gutter: DymLayout.gutter(context),
          );
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: inset),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(top: 8, bottom: 16),
                    children: items,
                  ),
                ),
                const SizedBox(width: DymTokenSpace.s5),
                SizedBox(
                  width: 400,
                  child: ListView(
                    padding: const EdgeInsets.only(top: 8, bottom: 16),
                    children: [...summary, const SizedBox(height: 12), order],
                  ),
                ),
              ],
            ),
          );
        },
      );
    }
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              DymPageMetrics.gutter,
              12,
              DymPageMetrics.gutter,
              24,
            ),
            children: [
              for (final w in [...items, ...summary])
                DymContentWidth.form(child: w),
            ],
          ),
        ),
        order,
      ],
    );
  }
}

/// Moyen de paiement ; le wallet montre son solde et se grise s'il ne
/// couvre pas le total.
Widget _paymentOptionFor(
  BuildContext context,
  CartViewModel vm,
  PaymentMethod m,
  String locale,
) {
  final l10n = DymLocalizations.of(context);
  final cart = vm.cart;
  final wallet = m.providerCode == 'wallet';
  final balance = wallet ? vm.money(vm.walletBalanceMinor) : null;
  final short = wallet && vm.walletShort;
  return Opacity(
    opacity: short ? 0.55 : 1,
    child: DymPaymentOption(
      title: m.label.resolve(locale),
      subtitle: balance == null
          ? null
          : short
          ? l10n.cartWalletShort(balance.format())
          : l10n.cartWalletBalance(balance.format()),
      icon: m.isCash
          ? Icons.payments_outlined
          : wallet
          ? Icons.account_balance_wallet_outlined
          : Icons.phone_android_outlined,
      selected: m.id == cart.paymentMethodId,
      onTap: short ? () {} : () => vm.selectPayment(m.id),
    ),
  );
}

/// Choix d'une section (livraison) : icône, titre, précision, « Changer ».
class _Choice extends StatelessWidget {
  const new({
    required this.icon,
    required this.title,
    required this.action,
    required this.onTap,
    this.detail,
    this.warn = false,
  });

  final IconData icon;
  final String title;
  final String? detail;
  final String action;
  final VoidCallback onTap;

  /// Il manque quelque chose (adresse) : titre en rouge.
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Material(
      color: c.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DymTokenRadius.card),
        side: BorderSide(color: c.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            children: [
              Icon(icon, color: c.textPrimary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.body.copyWith(
                        fontWeight: FontWeight.w600,
                        color: warn ? c.pimentStrong : c.textPrimary,
                      ),
                    ),
                    if (detail case final text?)
                      Text(
                        text,
                        style: t.label.copyWith(color: c.textSecondary),
                      ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onTap,
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: c.brand,
                ),
                child: Text(
                  action,
                  style: t.label.copyWith(
                    color: c.brand,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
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
