part of 'cart_viewmodels.dart';

// ------------------------------------------------------------------ envoyée

/// Commande envoyée (écran 37) : récapitulatif de l'achat.
class OrderSentViewModel extends _CartLoadingViewModel {
  new({
    required CartService service,
    required this._purchase,
    this.refreshEvery = const Duration(seconds: 20),
  }) : super(service);

  /// Relecture en filet ; le temps réel prévient d'abord (spec 068) : la
  /// page suit l'acceptation par les vendeuses au lieu de rester figée.
  final Duration refreshEvery;
  Purchase _purchase;
  Timer? _timer;
  StreamSubscription<LiveSignal>? _live;

  Purchase get purchase => _purchase;

  bool get ready => _config != null && !failed;

  @override
  Future<void> load() async {
    await run(() async => null);
    _timer ??= activeTimer(refreshEvery, () => unawaited(refresh()));
    final ids = {for (final o in _purchase.orders) o.id};
    _live ??= watchLive(
      service.live,
      when: (s) => s.entityId != null && ids.contains(s.entityId),
      reload: () => unawaited(refresh()),
    );
  }

  /// Relecture silencieuse de l'achat (statut de chaque commande).
  Future<void> refresh() async {
    if (await service.purchase(_purchase.id) case Ok(:final value)) {
      _purchase = value;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_live?.cancel());
    super.dispose();
  }
}

// ------------------------------------------------------------------ paiement

/// Paiement en ligne (écrans 39 et 40) : ouvre la page du fournisseur, relit
/// l'état toutes les [pollEvery] pendant [pollFor] au plus, et au retour au
/// premier plan, jusqu'à la réussite (ou le passage au cash), qui mène à
/// l'écran 37. Au-delà de [pollFor] : « Pas encore reçu ? », vérification à
/// la demande (la base peut dormir, le webhook fait foi).
class PaymentViewModel extends _CartLoadingViewModel {
  new({
    required CartService service,
    required this._purchase,
    required this.onSettled,
    this.pollEvery = const Duration(seconds: 3),
    this.pollFor = const Duration(minutes: 3),
    this.openAtStart = true,
  }) : super(service);

  /// Durée de la relecture automatique.
  final Duration pollFor;
  late DateTime _pollUntil;
  bool _stalled = false;

  /// Plus de relecture automatique : la cliente vérifie elle-même (revue O9).
  bool get stalled => _stalled;

  /// Achat payé ou passé au cash.
  final void Function(Purchase purchase) onSettled;
  final Duration pollEvery;

  /// Ouvre la page de paiement dès l'arrivée sur l'écran.
  final bool openAtStart;

  Purchase _purchase;
  Timer? _poll;
  AppLifecycleListener? _lifecycle;
  bool _acting = false;
  bool _openFailed = false;
  bool _checkOffline = false;
  bool _cashRefused = false;
  Failure? _actionFailure;
  bool _settled = false;

  Purchase get purchase => _purchase;
  bool get waiting => _purchase.awaitingPayment;
  bool get failedPayment => _purchase.paymentFailed;
  bool get ready => _config != null && !failed;
  bool get acting => _acting;
  bool get openFailed => _openFailed;
  bool get checkOffline => _checkOffline;
  bool get cashRefused => _cashRefused;
  Failure? get actionFailure => _actionFailure;

  @override
  Future<void> load() => run(() async {
    _lifecycle ??= AppLifecycleListener(onResume: () => unawaited(check()));
    if (_settle()) return null;
    if (waiting) {
      _startPolling();
      if (openAtStart) await openPage();
    }
    return null;
  });

  bool _settle() {
    final settled =
        _purchase.isPaid ||
        _purchase.paymentStatus == PaymentStatus.cashOnDelivery;
    if (settled && !_settled) {
      _settled = true;
      _poll?.cancel();
      onSettled(_purchase);
    }
    return settled;
  }

  void _startPolling() {
    _poll?.cancel();
    _stalled = false;
    _pollUntil = DateTime.now().add(pollFor);
    _poll = Timer.periodic(pollEvery, (_) {
      if (DateTime.now().isAfter(_pollUntil)) {
        _poll?.cancel();
        _stalled = true;
        notifyListeners();
        return;
      }
      unawaited(check());
    });
  }

  /// « Vérifier maintenant » : une relecture, puis une nouvelle période.
  Future<void> checkNow() async {
    await check();
    if (!_settled && waiting) _startPolling();
    notifyListeners();
  }

  /// Relit l'état du paiement.
  Future<void> check() async {
    if (_settled) return;
    final result = await service.purchase(_purchase.id);
    switch (result) {
      case Ok(:final value):
        _checkOffline = false;
        _update(value);
      case Err(:final failure):
        _checkOffline = failure is NetworkFailure;
        notifyListeners();
    }
  }

  void _update(Purchase value) {
    _purchase = value;
    if (_settle()) return;
    if (!waiting) _poll?.cancel();
    notifyListeners();
  }

  Future<void> openPage() async {
    final url = _purchase.payment?.checkoutUrl;
    if (url == null) return;
    final result = await service.openPaymentPage(url);
    _openFailed = result.valueOrNull != true;
    notifyListeners();
  }

  Future<void> retry() => _act(() async {
    final result = await service.retryPayment(_purchase.id);
    switch (result) {
      case Ok(:final value):
        _update(value);
        if (waiting) {
          _startPolling();
          await openPage();
        }
      case Err(:final failure):
        _actionFailure = failure;
        if (failure case ValidationFailure(message: 'already_paid')) {
          await check();
        }
    }
  });

  Future<void> payOnDelivery() => _act(() async {
    final result = await service.payOnDelivery(_purchase.id);
    switch (result) {
      case Ok(:final value):
        _update(value);
      case Err(failure: ValidationFailure(message: 'cash_not_accepted')):
        _cashRefused = true;
      case Err(:final failure):
        _actionFailure = failure;
    }
  });

  Future<void> _act(Future<void> Function() action) async {
    if (_acting) return;
    _acting = true;
    _actionFailure = null;
    _cashRefused = false;
    notifyListeners();
    await action();
    _acting = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _lifecycle?.dispose();
    super.dispose();
  }
}
