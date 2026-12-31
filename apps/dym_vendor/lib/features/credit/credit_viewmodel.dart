part of 'credit_views.dart';

String creditProblem(DymLocalizations l10n, String code) => switch (code) {
  'credit_limit' => l10n.creditLimitReached,
  'payment_too_high' => l10n.creditPaymentTooHigh,
  'invalid_phone' => l10n.courierInvalidPhone,
  'invalid_amount' || 'invalid_name' => l10n.walletErrorAmount,
  'already_reminded' => l10n.creditAlreadyReminded,
  'offline' => l10n.errorOffline,
  _ => l10n.errorGeneric,
};

/// Ardoise et une cliente (spec 047).
class CreditViewModel extends BaseViewModel {
  new({required this.service});

  final CreditService service;
  CountryConfig? config;
  StoreCredits? credits;
  StoreCredit? open;
  Failure? failure;
  String? problem;

  Future<void> load() async {
    failure = null;
    config ??= (await service.countryConfig()).valueOrNull;
    switch (await service.credits()) {
      case Ok(:final value):
        credits = value;
      case Err(failure: final f):
        failure = f;
    }
    notifyListeners();
  }

  String money(int minor) => config?.money(minor).format() ?? '';

  int? parse(String text) {
    final currency = config?.currency;
    if (currency == null || text.trim().isEmpty) return null;
    final minor = Money.parseMajor(text, currency);
    return minor == null || minor <= 0 ? null : minor;
  }

  String _code(Failure f) => f is NetworkFailure ? 'offline' : f.message;

  Future<void> select(StoreCredit credit) async {
    problem = null;
    switch (await service.detail(credit.id)) {
      case Ok(:final value):
        open = value;
      case Err(failure: final f):
        problem = _code(f);
    }
    notifyListeners();
  }

  void close() {
    open = null;
    notifyListeners();
    unawaited(load());
  }

  Future<bool> create(String name, String phone, String limitText) async {
    problem = null;
    final limit = limitText.trim().isEmpty ? null : parse(limitText);
    if (limitText.trim().isNotEmpty && limit == null) {
      problem = 'invalid_amount';
      notifyListeners();
      return false;
    }
    final result = await service.save(
      name: name.trim(),
      phone: phone.trim().isEmpty ? null : phone.trim(),
      limitMinor: limit,
    );
    switch (result) {
      case Ok(:final value):
        open = value;
      case Err(failure: final f):
        problem = _code(f);
    }
    notifyListeners();
    return result.isOk;
  }

  Future<bool> add({
    required bool debt,
    required String amountText,
    String? note,
  }) async {
    final credit = open;
    final amount = parse(amountText);
    if (credit == null || amount == null) {
      problem = 'invalid_amount';
      notifyListeners();
      return false;
    }
    problem = null;
    final result = await service.addEntry(
      credit,
      debt: debt,
      amountMinor: amount,
      note: note,
    );
    switch (result) {
      case Ok(:final value):
        open = value;
      case Err(failure: final f):
        problem = _code(f);
    }
    notifyListeners();
    return result.isOk;
  }

  Future<void> remind(String Function(StoreCredit reminded) message) async {
    final credit = open;
    if (credit == null) return;
    switch (await service.remind(credit, message)) {
      case Ok(:final value):
        open = value;
      case Err(failure: final f):
        problem = _code(f);
    }
    notifyListeners();
  }

  Future<void> archive() async {
    final credit = open;
    if (credit == null) return;
    switch (await service.archive(credit)) {
      case Ok(:final value):
        credits = value;
        open = null;
      case Err(failure: final f):
        problem = _code(f);
    }
    notifyListeners();
  }
}
