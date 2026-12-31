import 'dart:async';

import 'package:dym_client/features/cart/cart_service.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:stacked/stacked.dart';

part 'delivery_viewmodels.dart';
part 'payment_viewmodels.dart';

/// Base : chargement, échec, hors ligne ; référentiel du pays.
abstract class _CartLoadingViewModel extends BaseViewModel {
  new(this.service);

  final CartService service;
  Failure? _failure;
  CountryConfig? _config;

  Failure? get failure => _failure;
  bool get offline => _failure is NetworkFailure;
  bool get failed => _failure != null;
  CountryConfig? get config => _config;

  /// Montant dans la devise du pays (`null` avant le chargement).
  Money? money(int? minor) =>
      minor == null || _config == null ? null : _config!.money(minor);

  Future<void> load();

  /// Exécute [work] ; tout échec est conservé pour l'écran de reprise.
  Future<void> run(Future<Failure?> Function() work) async {
    _failure = null;
    setBusy(true);
    final config = await service.countryConfig();
    switch (config) {
      case Err(:final failure):
        _failure = failure;
      case Ok(:final value):
        _config = value;
        _failure = await work();
    }
    setBusy(false);
  }
}

/// Refus d'une commande, traduit par la vue.
enum OrderError {
  empty,
  blocked,
  addressRequired,
  totalChanged,
  paymentUnavailable,
  ownStore,
  walletInsufficient,
  childLimit,
  childCategory,
  slotRequired,
  slotInvalid,
  slotClosed,
  offline,
  generic,
}

OrderError orderErrorOf(Failure failure) => switch (failure) {
  NetworkFailure() => OrderError.offline,
  ValidationFailure(message: 'cart_empty') => OrderError.empty,
  ValidationFailure(message: 'cart_blocked') => OrderError.blocked,
  ValidationFailure(message: 'address_required') => OrderError.addressRequired,
  ValidationFailure(message: 'total_changed') => OrderError.totalChanged,
  ValidationFailure(message: 'payment_not_accepted' || 'payment_unavailable') =>
    OrderError.paymentUnavailable,
  ValidationFailure(message: 'own_store_purchase') => OrderError.ownStore,
  ValidationFailure(message: 'wallet_insufficient') =>
    OrderError.walletInsufficient,
  // Règles du parent (specs 100 et 104).
  ValidationFailure(message: 'child_daily_limit') => OrderError.childLimit,
  ValidationFailure(message: 'child_category_blocked') =>
    OrderError.childCategory,
  ValidationFailure(message: 'slot_required') => OrderError.slotRequired,
  ValidationFailure(message: 'invalid_slot' || 'slot_too_early') =>
    OrderError.slotInvalid,
  ValidationFailure(message: 'store_closed_at_slot') => OrderError.slotClosed,
  _ => OrderError.generic,
};

// ------------------------------------------------------------------ panier

/// Panier (écran 05) : sous-paniers, quantités, paiement, total, commande.
class CartViewModel extends _CartLoadingViewModel {
  new({
    required CartService service,
    required this.onOrdered,
    this.onSuccess,
    this.walletLoader,
  }) : super(service) {
    service.cart.addListener(notifyListeners);
  }

  /// Wallet de la cliente (spec 025) : solde montré au choix « Wallet ».
  final Future<Result<Wallet>> Function()? walletLoader;

  /// Solde du wallet dans la devise du panier ; nul : inconnu.
  int? get walletBalanceMinor => _walletBalanceMinor;
  int? _walletBalanceMinor;

  /// Lit le solde une fois ; un échec laisse le choix sans solde.
  Future<void> loadWallet() async {
    final loader = walletLoader;
    if (loader == null) return;
    if (await loader() case Ok(:final value)) {
      final currency = cart.currency?.code;
      if (currency == null || value.currencyCode == currency) {
        _walletBalanceMinor = value.balanceMinor;
        notifyListeners();
      }
    }
  }

  /// Le solde ne couvre pas le total : le wallet n'est pas proposé.
  bool get walletShort =>
      _walletBalanceMinor != null && _walletBalanceMinor! < cart.totalMinor;

  /// Commande créée : écran 37.
  final void Function(Purchase purchase) onOrdered;

  /// Retour sensible d'une commande réussie (vibration), fourni par la vue.
  final void Function()? onSuccess;

  bool _ordering = false;
  OrderError? _orderError;

  CartView get cart => service.cart.value;
  bool get ready => _config != null && !failed;
  bool get ordering => _ordering;
  OrderError? get orderError => _orderError;
  bool get substitutionAllowed => service.selection.substitutionAllowed;

  /// Créneaux du panier (spec 033) ; nuls avant chargement.
  DeliverySlots? slots;

  /// Jour affiché dans le choix du créneau.
  DateTime? slotDay;

  SlotChoice? get slot => service.selection.slot;

  Future<void> loadSlots() async {
    if (cart.isEmpty) return;
    if (await service.slots() case Ok(:final value)) {
      slots = value;
      final current = slot;
      if (current != null &&
          !value.days.any(
            (d) =>
                d.date == current.date &&
                d.windows.any((w) => w.id == current.windowId),
          )) {
        service.selectSlot(null);
      }
      slotDay ??= value.days.firstOrNull?.date;
      notifyListeners();
    }
  }

  /// Choix d'un jour : son premier créneau est retenu (la cliente peut
  /// ensuite en prendre un autre) ; « dès que possible » n'est plus coché.
  void showDay(DateTime day) {
    slotDay = day;
    final windows =
        slots?.days.where((d) => d.date == day).firstOrNull?.windows ??
        const <DeliveryWindow>[];
    if (slot?.date == day || windows.isEmpty) {
      notifyListeners();
      return;
    }
    selectSlot(SlotChoice(date: day, windowId: windows.first.id));
  }

  void selectSlot(SlotChoice? value) {
    service.selectSlot(value);
    if (_orderError case OrderError.slotRequired || OrderError.slotInvalid) {
      _orderError = null;
    }
    notifyListeners();
    // Le devis dépend du créneau : une boutique fermée maintenant peut être
    // ouverte au début du créneau (spec 033).
    unawaited(service.refresh().then((_) => notifyListeners()));
  }

  bool get canOrder => !cart.isEmpty && !cart.blocking && !_ordering && !isBusy;

  List<CustomerAddress> _addresses = const [];

  /// Adresse de livraison choisie, affichée dans le panier (spec 026).
  CustomerAddress? get deliveryAddress =>
      _addresses.where((a) => a.id == cart.addressId).firstOrNull;

  /// Une livraison est prévue, mais aucune adresse n'est choisie.
  bool get missingAddress =>
      !cart.isEmpty && cart.hasDelivery && cart.addressId == null;

  /// Progression vers la livraison offerte (nulle sans seuil).
  double? get freeDeliveryProgress {
    final threshold = cart.freeThresholdMinor;
    final remaining = cart.remainingForFreeMinor;
    if (threshold == null || remaining == null || threshold == 0) return null;
    return ((threshold - remaining) / threshold).clamp(0, 1);
  }

  @override
  Future<void> load() => run(() async {
    final result = await service.refresh();
    // Adresses : seulement pour l'affichage ; un échec n'empêche pas de
    // commander.
    if (await service.addresses() case Ok(:final value)) _addresses = value;
    return result.failureOrNull;
  });

  Future<void> setQuantity(String variantId, int quantity) async {
    _orderError = null;
    final result = await service.setQuantity(variantId, quantity);
    if (result case Err(:final failure)) _orderError = orderErrorOf(failure);
    notifyListeners();
  }

  Future<void> selectPayment(String id) async {
    await service.select(paymentMethodId: id);
    notifyListeners();
  }

  Future<void> setSubstitution({required bool allowed}) async {
    await service.select(substitutionAllowed: allowed);
    notifyListeners();
  }

  Future<void> order() async {
    if (_ordering) return;
    _ordering = true;
    _orderError = null;
    notifyListeners();
    final result = await service.placeOrder();
    _ordering = false;
    switch (result) {
      case Ok(:final value):
        onSuccess?.call();
        onOrdered(value);
      case Err(:final failure):
        _orderError = orderErrorOf(failure);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    service.cart.removeListener(notifyListeners);
    super.dispose();
  }
}
