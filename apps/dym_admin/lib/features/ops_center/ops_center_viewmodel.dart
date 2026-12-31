part of 'ops_center_view.dart';

/// Centre d'opérations (spec 053) : remplaçable en test.
abstract interface class OpsCenterService {
  Future<Result<Map<String, Currency>>> currencies();

  Future<Result<List<String>>> countries();

  Future<Result<OpsLive>> live(String country);

  Future<Result<OpsSettings>> settings(String country);

  Future<Result<OpsSettings>> setThresholds(
    String country,
    Map<String, int> values,
  );

  Future<Result<OpsSettings>> setFeedWeights(
    String country,
    Map<String, int> weights,
  );

  Future<Result<OpsSettings>> savePlan(Map<String, Object?> plan);

  Future<Result<OpsSettings>> setScope(
    String email,
    String country, {
    required bool on,
  });

  Future<Result<int>> confirmCourierCash(CourierCashDue due, String key);

  /// Signaux de fraude ouverts (spec 054).
  Future<Result<List<FraudSignal>>> fraudSignals(String country);

  Future<Result<List<FraudSignal>>> decideFraud(
    FraudSignal signal, {
    required bool confirm,
  });
}

class NeonOpsCenterService implements OpsCenterService {
  new({required this._repository, required this._currencies});

  final OpsRepository _repository;
  final Future<Result<Map<String, Currency>>> Function() _currencies;

  @override
  Future<Result<Map<String, Currency>>> currencies() => _currencies();

  @override
  Future<Result<List<String>>> countries() => _repository.countries();

  @override
  Future<Result<OpsLive>> live(String country) => _repository.live(country);

  @override
  Future<Result<OpsSettings>> settings(String country) =>
      _repository.settings(country);

  @override
  Future<Result<OpsSettings>> setThresholds(
    String country,
    Map<String, int> values,
  ) => _repository.setThresholds(country, values);

  @override
  Future<Result<OpsSettings>> setFeedWeights(
    String country,
    Map<String, int> weights,
  ) => _repository.setFeedWeights(country, weights);

  @override
  Future<Result<OpsSettings>> savePlan(Map<String, Object?> plan) =>
      _repository.savePlan(plan);

  @override
  Future<Result<OpsSettings>> setScope(
    String email,
    String country, {
    required bool on,
  }) => _repository.setScope(email, country, on: on);

  @override
  Future<Result<int>> confirmCourierCash(CourierCashDue due, String key) =>
      _repository.confirmCourierCash(due.courierId, key);

  @override
  Future<Result<List<FraudSignal>>> fraudSignals(String country) =>
      _repository.fraudSignals(country);

  @override
  Future<Result<List<FraudSignal>>> decideFraud(
    FraudSignal signal, {
    required bool confirm,
  }) => _repository.decideFraud(signal.id, confirm: confirm);
}

/// Poids du fil réglables (0044).
const opsFeedWeightKeys = [
  'weight_recency',
  'weight_engagement',
  'weight_followed',
  'weight_local',
  'weight_affinity',
  'weight_shoppable',
];

class OpsCenterViewModel extends AdminViewModel {
  new({required this.service, Duration? refresh})
    : _refresh = refresh ?? const Duration(seconds: 30);

  final OpsCenterService service;
  final Duration _refresh;
  Timer? _timer;
  List<String> countries = const [];
  String? country;
  OpsLive? live;
  OpsSettings? settings;
  List<FraudSignal> signals = const [];
  String? problem;
  final _cashKeys = <String, String>{};

  Future<void> load() => run(service.currencies, () async {
    if (country == null) {
      switch (await service.countries()) {
        case Ok(:final value):
          countries = value;
          country = value.firstOrNull;
        case Err(:final failure):
          return failure;
      }
    }
    final c = country;
    if (c == null) return null;
    final (l, s, f) = await (
      service.live(c),
      service.settings(c),
      service.fraudSignals(c),
    ).wait;
    if (l case Err(:final failure)) return failure;
    live = l.valueOrNull;
    settings = s.valueOrNull;
    signals = f.valueOrNull ?? const [];
    _timer ??= activeTimer(_refresh, () => unawaited(refreshLive()));
    return null;
  });

  /// Rafraîchit la vue en direct sans bloquer l'écran.
  Future<void> refreshLive() async {
    final c = country;
    if (c == null) return;
    if (await service.live(c) case Ok(:final value)) {
      live = value;
      notifyListeners();
    }
  }

  /// Les réglages s'ouvrent à la place du direct, sur demande.
  bool showSettings = false;

  void toggleSettings() {
    showSettings = !showSettings;
    problem = null;
    notifyListeners();
  }

  Future<void> selectCountry(String code) async {
    country = code;
    live = null;
    settings = null;
    await load();
  }

  Future<bool> _apply(Future<Result<OpsSettings>> work) async {
    problem = null;
    switch (await work) {
      case Ok(:final value):
        settings = value;
        notifyListeners();
        await refreshLive();
        return true;
      case Err(:final failure):
        problem = failure is NetworkFailure ? 'offline' : failure.message;
        notifyListeners();
        return false;
    }
  }

  Map<String, int>? _ints(Map<String, String> texts) {
    final out = <String, int>{};
    for (final e in texts.entries) {
      final v = int.tryParse(e.value.trim());
      if (v == null || v < 0) return null;
      out[e.key] = v;
    }
    return out;
  }

  Future<bool> setThresholds(Map<String, String> texts) {
    final values = _ints(texts);
    if (values == null || country == null) {
      problem = 'invalid';
      notifyListeners();
      return Future.value(false);
    }
    return _apply(service.setThresholds(country!, values));
  }

  Future<bool> setFeedWeights(Map<String, String> texts) {
    final values = _ints(texts);
    if (values == null || country == null) {
      problem = 'invalid';
      notifyListeners();
      return Future.value(false);
    }
    return _apply(service.setFeedWeights(country!, values));
  }

  Future<bool> savePlan(OpsPlan plan, {String? priceText, bool? active}) {
    final currency = currencies[settings?.currencyCode];
    final price = priceText == null || currency == null
        ? null
        : Money.parseMajor(priceText, currency);
    if (priceText != null && (price == null || price <= 0)) {
      problem = 'invalid';
      notifyListeners();
      return Future.value(false);
    }
    return _apply(
      service.savePlan({
        'id': plan.id,
        'country_code': country,
        'price_minor': ?price,
        'is_active': ?active,
      }),
    );
  }

  Future<bool> setScope(String email, String code, {required bool on}) {
    if (!email.contains('@')) {
      problem = 'invalid';
      notifyListeners();
      return Future.value(false);
    }
    return _apply(service.setScope(email.trim(), code, on: on));
  }

  /// Décision humaine sur un signal (écarté ou confirmé).
  Future<bool> decideFraud(FraudSignal signal, {required bool confirm}) async {
    problem = null;
    switch (await service.decideFraud(signal, confirm: confirm)) {
      case Ok(:final value):
        signals = value;
        notifyListeners();
        await refreshLive();
        return true;
      case Err(:final failure):
        problem = failure is NetworkFailure ? 'offline' : failure.message;
        notifyListeners();
        return false;
    }
  }

  /// Une clé par remise : rejouée telle quelle après une coupure.
  Future<bool> confirmCash(CourierCashDue due) async {
    problem = null;
    final key = _cashKeys[due.courierId] ??= Uuid.v4();
    switch (await service.confirmCourierCash(due, key)) {
      case Ok():
        _cashKeys.remove(due.courierId);
        await refreshLive();
        return true;
      case Err(:final failure):
        if (failure is! NetworkFailure) _cashKeys.remove(due.courierId);
        problem = failure is NetworkFailure ? 'offline' : failure.message;
        notifyListeners();
        return false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// Libellé d'une règle de fraude.
String fraudKindLabel(DymLocalizations l10n, String kind) => switch (kind) {
  'client_cancel_burst' => l10n.fraudClientCancelBurst,
  'store_refusal_burst' => l10n.fraudStoreRefusalBurst,
  'shared_device' => l10n.fraudSharedDevice,
  'handover_code_failures' => l10n.fraudHandoverFailures,
  'haggle_burst' => l10n.fraudHaggleBurst,
  _ => kind,
};
