import 'package:dym_client/features/cart/cart_service.dart';
import 'package:dym_client/features/cart/cart_viewmodels.dart';
import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// Écran 34 : livraison (adresse, livraison ou retrait par boutique,
/// remplacement). Enregistre `checkout_started` à l'ouverture.
class DeliveryView extends StackedView<DeliveryViewModel> {
  const new({
    required this.service,
    required this.onBack,
    required this.onAddAddress,
    super.key,
  });

  final CartService service;
  final VoidCallback onBack;

  /// Écran 36 ; `true` si une adresse a été enregistrée.
  final Future<bool> Function() onAddAddress;

  @override
  DeliveryViewModel viewModelBuilder(BuildContext context) =>
      DeliveryViewModel(service: service);

  @override
  void onViewModelReady(DeliveryViewModel viewModel) => viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    DeliveryViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final vm = viewModel;
    final cart = vm.cart;
    // Feuille du bas ouverte depuis « Changer » du panier (décision 0025) :
    // le remplacement et les totaux restent dans le panier.
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.deliveryTitle, style: t.title.copyWith(fontSize: 22)),
                Text(
                  l10n.cartSummary(cart.storeCount, cart.itemCount),
                  style: t.label.copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: onBack,
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
    final handle = Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: DymTokenSpace.s2),
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: c.hairline,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
    if (!vm.ready) {
      return Material(
        color: c.card,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              handle,
              header,
              SizedBox(
                height: 240,
                child: DiscoveryState(
                  failure: vm.isBusy ? null : vm.failure,
                  onRetry: vm.load,
                ),
              ),
            ],
          ),
        ),
      );
    }

    Future<void> addAddress() async {
      if (await onAddAddress()) await vm.reloadAddresses();
    }

    Widget section(String label) => Padding(
      padding: const EdgeInsets.only(
        top: DymTokenSpace.s4,
        bottom: DymTokenSpace.s1,
      ),
      child: Text(
        label,
        style: t.body.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
      ),
    );

    final children = <Widget>[
      section(l10n.deliveryWhere),
      if (vm.addresses.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: DymTokenSpace.s2),
          child: Text(
            l10n.deliveryNoAddress,
            style: t.label.copyWith(color: c.textSecondary, fontSize: 15),
          ),
        ),
      for (final (i, a) in vm.addresses.indexed) ...[
        if (i > 0) Divider(height: 1, color: c.hairline),
        _AddressChoice(
          address: a,
          selected: a.id == vm.addressId,
          onTap: () => vm.selectAddress(a.id),
        ),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: addAddress,
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            padding: EdgeInsets.zero,
          ),
          icon: Icon(Icons.add_rounded, color: c.brand),
          label: Text(
            l10n.deliveryAddAddress,
            style: t.body.copyWith(
              color: c.brandDeep,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      section(l10n.deliveryModes),
      for (final (i, store) in cart.stores.indexed) ...[
        if (i > 0) Divider(height: 1, color: c.hairline),
        _StoreMode(
          store: store,
          originText: originLabel(vm.config, store.origin, locale),
          onMode: (mode) => vm.setMode(store.id, mode),
        ),
      ],
      Padding(
        padding: const EdgeInsets.only(top: DymTokenSpace.s2),
        child: Text(
          l10n.cartDeliveryMeta(cart.pickupCount, cart.deliveryMinutes),
          style: t.label.copyWith(color: c.textSecondary),
        ),
      ),
    ];

    return Material(
      color: c.card,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            handle,
            header,
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                children: [
                  for (final w in children) DymContentWidth.form(child: w),
                ],
              ),
            ),
            DymContentWidth.form(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: DymButton(
                  label: l10n.deliveryConfirm,
                  onPressed: onBack,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddressChoice extends StatelessWidget {
  const new({
    required this.address,
    required this.selected,
    required this.onTap,
  });

  final CustomerAddress address;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final title = addressTitle(
      l10n,
      address.kind,
      address.label ?? address.recipientName,
    );
    // Ligne plate à bouton radio (maquette m4 : « Maison · Bè »).
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s3),
          child: Row(
            children: [
              Icon(addressIcon(address.kind), color: c.textSecondary),
              const SizedBox(width: DymTokenSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$title · ${address.zoneName}',
                      style: t.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      address.landmark,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.label.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: DymTokenSpace.s2),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? c.brand : c.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StoreMode extends StatelessWidget {
  const new({
    required this.store,
    required this.originText,
    required this.onMode,
  });

  final CartStoreGroup store;
  final String originText;
  final ValueChanged<Fulfillment> onMode;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    // Rond, nom et origine comme dans le panier ; le mode en dessous.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StoreAvatar(origin: store.origin),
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
                    if (originText.isNotEmpty)
                      Text(
                        originText,
                        style: t.label.copyWith(color: c.textSecondary),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: DymTokenSpace.s2),
          // Sans retrait, pas de faux choix : une phrase (revue O5).
          if (!store.offersPickup)
            Row(
              children: [
                Icon(
                  Icons.two_wheeler_rounded,
                  size: 20,
                  color: c.textSecondary,
                ),
                const SizedBox(width: DymTokenSpace.s2),
                Expanded(
                  child: Text(
                    l10n.deliveryOnlyDelivery,
                    style: t.label.copyWith(color: c.textSecondary),
                  ),
                ),
              ],
            )
          else ...[
            Wrap(
              spacing: DymTokenSpace.s2,
              runSpacing: DymTokenSpace.s2,
              children: [
                DymFilterChip(
                  label: l10n.deliveryModeDelivery,
                  icon: Icons.two_wheeler_rounded,
                  selected: store.fulfillment == Fulfillment.delivery,
                  onTap: () => onMode(Fulfillment.delivery),
                ),
                DymFilterChip(
                  label: l10n.deliveryModePickup,
                  icon: Icons.shopping_bag_outlined,
                  selected: store.fulfillment == Fulfillment.pickup,
                  onTap: () => onMode(Fulfillment.pickup),
                ),
              ],
            ),
            if (store.fulfillment == Fulfillment.pickup &&
                store.zoneName.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: DymTokenSpace.s2),
                child: Text(
                  l10n.deliveryPickupAt(store.zoneName),
                  style: t.label.copyWith(color: c.textSecondary),
                ),
              ),
          ],
          for (final issue in store.issues)
            Padding(
              padding: const EdgeInsets.only(top: DymTokenSpace.s2),
              child: CartIssue(label: storeIssueLabel(l10n, issue)),
            ),
        ],
      ),
    );
  }
}
