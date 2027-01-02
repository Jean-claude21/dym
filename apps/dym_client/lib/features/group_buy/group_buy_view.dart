import 'dart:async';

import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/discovery/discovery_service.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_data/dym_data.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:stacked/stacked.dart';

/// Achats groupés de la cliente (spec 051) : remplaçable en test.
abstract interface class GroupBuyService {
  Future<Result<CountryConfig>> countryConfig();

  /// Offres des boutiques qui livrent son quartier, et ses groupes actifs.
  Future<Result<List<GroupOffer>>> near();

  Future<Result<GroupOffer>> join(GroupOffer offer, int quantity);

  /// Photo publique d'un produit.
  ImageProvider photo(String objectKey);
}

class NeonGroupBuyService implements GroupBuyService {
  new({required this._repository, required this._discovery});

  final GroupBuyRepository _repository;
  final DiscoveryService _discovery;

  @override
  Future<Result<CountryConfig>> countryConfig() => _discovery.countryConfig();

  @override
  Future<Result<List<GroupOffer>>> near() => _repository.near(
    zoneId: _discovery.place.value?.zoneId,
    latitude: _discovery.place.value?.latitude,
    longitude: _discovery.place.value?.longitude,
  );

  @override
  Future<Result<GroupOffer>> join(GroupOffer offer, int quantity) =>
      _repository.join(offer.id, quantity);

  @override
  ImageProvider photo(String objectKey) => _discovery.photo(objectKey);
}

String groupBuyProblem(DymLocalizations l10n, String code) => switch (code) {
  'offer_closed' => l10n.groupBuyClosed,
  'group_locked' => l10n.groupBuyLocked,
  'invalid_quantity' => l10n.walletErrorAmount,
  'offline' => l10n.errorOffline,
  _ => l10n.errorGeneric,
};

class GroupBuysViewModel extends BaseViewModel {
  new({required this.service});

  final GroupBuyService service;
  CountryConfig? config;
  List<GroupOffer>? offers;
  Failure? failure;
  String? problem;

  Future<void> load() async {
    failure = null;
    config ??= (await service.countryConfig()).valueOrNull;
    switch (await service.near()) {
      case Ok(:final value):
        offers = value;
      case Err(failure: final f):
        failure = f;
    }
    notifyListeners();
  }

  String money(int minor) => config?.money(minor).format() ?? '';

  Future<bool> join(GroupOffer offer, String text) async {
    problem = null;
    final quantity = int.tryParse(text.trim());
    if (quantity == null || quantity < 0 || quantity > 99) {
      problem = 'invalid_quantity';
      notifyListeners();
      return false;
    }
    final result = await service.join(offer, quantity);
    if (result case Err(failure: final f)) {
      problem = f is NetworkFailure ? 'offline' : f.message;
      notifyListeners();
      return false;
    }
    await load();
    return true;
  }
}

/// « Achats groupés » : prix de groupe et livraison partagée entre voisins.
class GroupBuysView extends StackedView<GroupBuysViewModel> {
  const new({
    required this.service,
    required this.onBack,
    super.key,
    this.onDiscuss,
  });

  final GroupBuyService service;
  final VoidCallback onBack;

  /// Fil du groupe (spec 112) ; nul : pas de discussion.
  final ValueChanged<String>? onDiscuss;

  @override
  GroupBuysViewModel viewModelBuilder(BuildContext context) =>
      GroupBuysViewModel(service: service);

  @override
  void onViewModelReady(GroupBuysViewModel viewModel) =>
      unawaited(viewModel.load());

  @override
  Widget builder(BuildContext context, GroupBuysViewModel vm, Widget? child) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final offers = vm.offers;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            DymPageHeader(
              title: l10n.groupBuyTitle,
              onBack: onBack,
              backLabel: l10n.authBack,
            ),
            Expanded(
              child: offers == null
                  ? Center(
                      child: switch (vm.failure) {
                        null => const CircularProgressIndicator(),
                        final f => DymStateView(
                          kind: f is NetworkFailure
                              ? DymStateKind.offline
                              : DymStateKind.error,
                          title: f is NetworkFailure
                              ? l10n.errorOffline
                              : l10n.errorGeneric,
                          message: '',
                          actionLabel: l10n.retry,
                          onAction: vm.load,
                        ),
                      },
                    )
                  : RefreshIndicator(
                      onRefresh: vm.load,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                        children: [
                          for (final block in [
                            if (vm.problem case final p?)
                              Text(
                                groupBuyProblem(l10n, p),
                                style: t.body.copyWith(color: c.pimentStrong),
                              ),
                            if (offers.isEmpty)
                              Text(
                                l10n.groupBuyEmpty,
                                style: t.body.copyWith(color: c.textSecondary),
                              ),
                            for (final (i, o) in offers.indexed) ...[
                              if (i > 0) Divider(height: 1, color: c.hairline),
                              GroupOfferRow(
                                vm: vm,
                                offer: o,
                                onDiscuss: onDiscuss,
                                primary: i == 0,
                              ),
                            ],
                            // La peur de payer pour un groupe qui ne se fait
                            // pas : dite une fois pour toute la page.
                            if (offers.any((o) => o.open && !o.reached))
                              Text(
                                l10n.groupBuyNothingNow,
                                style: t.label.copyWith(color: c.textSecondary),
                              ),
                          ])
                            DymContentWidth.form(child: block),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Un achat groupé : le produit, ce qu'on gagne, ce qu'il manque.
class GroupOfferRow extends StatelessWidget {
  const new({
    required this.vm,
    required this.offer,
    required this.primary,
    super.key,
    this.onDiscuss,
  });

  final GroupBuysViewModel vm;
  final GroupOffer offer;
  final ValueChanged<String>? onDiscuss;

  /// Une seule action forte par page : celle de la première offre.
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final closes = offer.closesAt.toLocal();
    // Sans l'année : l'offre ferme dans les jours qui viennent.
    final date = DateFormat.MMMMEEEEd(locale).format(closes);
    final time = DateFormat.Hm(locale).format(closes);
    final small = t.label.copyWith(color: c.textSecondary);
    final strong = primary
        ? DymButtonVariant.primary
        : DymButtonVariant.secondary;
    final canCart = offer.canOrder && CartScope.maybeOf(context) != null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProductThumb(
                image: switch (offer.photoKey) {
                  final key? => vm.service.photo(key),
                  null => null,
                },
                size: 88,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(offer.productName, style: t.title),
                    Text(switch (offer.storeZoneName) {
                      final zone? => '${offer.storeName} · $zone',
                      null => offer.storeName,
                    }, style: small),
                    const SizedBox(height: 6),
                    Text(
                      l10n.groupBuyPrice(
                        vm.money(offer.groupPriceMinor),
                        vm.money(offer.priceMinor),
                      ),
                      style: t.body.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (offer.memberDeliveryFeeMinor case final fee?)
                      Text(
                        l10n.groupBuySharedDelivery(vm.money(fee)),
                        style: small,
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Jauge déjà dite en texte.
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: offer.progress,
                minHeight: 4,
                color: c.brand,
                backgroundColor: c.hairline,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            [
              l10n.groupBuyProgress(
                offer.committed,
                offer.minQuantity,
                offer.members,
              ),
              if (offer.myQuantity case final q?) l10n.groupBuyMine(q),
            ].join(' · '),
            style: t.label,
          ),
          Text(
            offer.reached
                ? l10n.groupBuyUnlocked
                : l10n.groupBuyUntilAt(date, time),
            style: offer.reached
                ? small.copyWith(color: c.brand, fontWeight: FontWeight.w600)
                : small,
          ),
          if (canCart) ...[
            const SizedBox(height: 14),
            DymButton(
              label: l10n.groupBuyAddToCart,
              variant: strong,
              onPressed: () => addToCart(
                context,
                offer.variantId,
                quantity: offer.myQuantity!,
                confirm: true,
                exact: true,
              ),
            ),
          ],
          if (offer.open && !offer.ordered) ...[
            SizedBox(height: canCart ? 8 : 14),
            DymButton(
              label: offer.joined ? l10n.groupBuyChange : l10n.groupBuyJoin,
              variant: offer.joined ? DymButtonVariant.secondary : strong,
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => _JoinSheet(vm: vm, offer: offer),
              ),
            ),
          ],
          if (onDiscuss case final discuss? when offer.joined)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => discuss(offer.id),
                icon: const Icon(Icons.forum_outlined),
                label: Text(l10n.chatGroupDiscuss),
              ),
            ),
        ],
      ),
    );
  }
}

class _JoinSheet extends StatefulWidget {
  const new({required this.vm, required this.offer});

  final GroupBuysViewModel vm;
  final GroupOffer offer;

  @override
  State<_JoinSheet> createState() => _JoinSheetState();
}

class _JoinSheetState extends State<_JoinSheet> {
  late final _quantity = TextEditingController(
    text: '${widget.offer.myQuantity ?? 1}',
  );
  bool _busy = false;

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.offer.productName, style: context.dym.text.title),
            const SizedBox(height: DymTokenSpace.s2),
            Text(
              widget.offer.reached
                  ? l10n.groupBuyLockedHint
                  : l10n.groupBuyQuantityHint,
            ),
            const SizedBox(height: DymTokenSpace.s3),
            DymTextField(
              label: l10n.groupBuyQuantity,
              controller: _quantity,
              keyboardType: TextInputType.number,
              autofocus: true,
            ),
            const SizedBox(height: DymTokenSpace.s4),
            DymButton(
              label: l10n.groupBuyJoin,
              loading: _busy,
              onPressed: _busy
                  ? null
                  : () async {
                      setState(() => _busy = true);
                      final ok = await widget.vm.join(
                        widget.offer,
                        _quantity.text,
                      );
                      if (!context.mounted) return;
                      setState(() => _busy = false);
                      if (ok) Navigator.pop(context);
                    },
            ),
          ],
        ),
      ),
    );
  }
}
