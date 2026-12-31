part of 'wholesale_view.dart';

/// Achat de gros (spec 049) : remplaçable en test.
abstract interface class WholesaleService {
  Future<Result<CountryConfig>> countryConfig();

  Future<Result<WholesaleBoard>> board();

  Future<Result<WholesaleBoard>> setWholesaler({required bool on});

  /// Produits publiés de la boutique (offre de la grossiste).
  Future<Result<List<Product>>> products();

  Future<Result<WholesaleOffer>> create({
    required String productId,
    required int unitPriceMinor,
    required int minQuantity,
    int days,
    String? note,
  });

  Future<Result<WholesaleOffer>> commit(WholesaleOffer offer, int quantity);

  Future<Result<WholesaleOffer>> decide(
    WholesaleOffer offer, {
    required bool confirm,
  });
}

class NeonWholesaleService implements WholesaleService {
  new({
    required this._repository,
    required this._config,
    required this._products,
  });

  final WholesaleRepository _repository;
  final Future<Result<CountryConfig>> Function() _config;
  final Future<Result<List<Product>>> Function() _products;

  @override
  Future<Result<CountryConfig>> countryConfig() => _config();

  @override
  Future<Result<WholesaleBoard>> board() => _repository.board();

  @override
  Future<Result<WholesaleBoard>> setWholesaler({required bool on}) =>
      _repository.setWholesaler(on: on);

  @override
  Future<Result<List<Product>>> products() => _products();

  @override
  Future<Result<WholesaleOffer>> create({
    required String productId,
    required int unitPriceMinor,
    required int minQuantity,
    int days = 7,
    String? note,
  }) => _repository.create(
    productId: productId,
    unitPriceMinor: unitPriceMinor,
    minQuantity: minQuantity,
    days: days,
    note: note,
  );

  @override
  Future<Result<WholesaleOffer>> commit(WholesaleOffer offer, int quantity) =>
      _repository.commit(offer.id, quantity);

  @override
  Future<Result<WholesaleOffer>> decide(
    WholesaleOffer offer, {
    required bool confirm,
  }) => _repository.decide(offer.id, confirm: confirm);
}

String wholesaleProblem(DymLocalizations l10n, String code) => switch (code) {
  'minimum_not_reached' => l10n.wholesaleMinimumNotReached,
  'offer_closed' => l10n.wholesaleClosed,
  'invalid_amount' || 'invalid_quantity' => l10n.walletErrorAmount,
  'offline' => l10n.errorOffline,
  _ => l10n.errorGeneric,
};

class WholesaleViewModel extends BaseViewModel {
  new({required this.service});

  final WholesaleService service;
  CountryConfig? config;
  WholesaleBoard? board;
  Failure? failure;
  String? problem;

  Future<void> load() async {
    failure = null;
    config ??= (await service.countryConfig()).valueOrNull;
    switch (await service.board()) {
      case Ok(:final value):
        board = value;
      case Err(failure: final f):
        failure = f;
    }
    notifyListeners();
  }

  String money(int minor) => config?.money(minor).format() ?? '';

  String _code(Failure f) => f is NetworkFailure ? 'offline' : f.message;

  Future<bool> _run<T>(Future<Result<T>> work) async {
    problem = null;
    final result = await work;
    if (result case Err(failure: final f)) {
      problem = _code(f);
      notifyListeners();
      return false;
    }
    await load();
    return true;
  }

  Future<bool> becomeWholesaler() => _run(service.setWholesaler(on: true));

  Future<bool> commit(WholesaleOffer offer, String quantityText) {
    final quantity = int.tryParse(quantityText.trim());
    if (quantity == null || quantity < 0) {
      problem = 'invalid_quantity';
      notifyListeners();
      return Future.value(false);
    }
    return _run(service.commit(offer, quantity));
  }

  Future<bool> decide(WholesaleOffer offer, {required bool confirm}) =>
      _run(service.decide(offer, confirm: confirm));

  Future<bool> create({
    required Product product,
    required String priceText,
    required String minText,
    required int days,
    String? note,
  }) {
    final currency = config?.currency;
    final price = currency == null
        ? null
        : Money.parseMajor(priceText, currency);
    final min = int.tryParse(minText.trim());
    if (price == null || price <= 0 || min == null || min <= 0) {
      problem = 'invalid_amount';
      notifyListeners();
      return Future.value(false);
    }
    return _run(
      service.create(
        productId: product.id,
        unitPriceMinor: price,
        minQuantity: min,
        days: days,
        note: note,
      ),
    );
  }
}
