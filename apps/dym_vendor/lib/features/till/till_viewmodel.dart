part of 'till_view.dart';

/// Refus affichés à l'écran.
String tillProblem(DymLocalizations l10n, String code) => switch (code) {
  'invalid_amount' => l10n.walletErrorAmount,
  'balance_insufficient' => l10n.tillBalanceInsufficient,
  'feature_disabled' => l10n.tillVoiceDisabled,
  'offline' => l10n.errorOffline,
  'nothing_heard' => l10n.tillNothingHeard,
  _ => l10n.errorGeneric,
};

String tillMethodLabel(DymLocalizations l10n, TillMethod m) => switch (m) {
  TillMethod.cash => l10n.tillMethodCash,
  TillMethod.mobileMoney => l10n.tillMethodMobileMoney,
  TillMethod.other => l10n.tillMethodOther,
  TillMethod.dym => l10n.tillMethodDym,
};

class TillViewModel extends BaseViewModel {
  new({required this.service});

  final TillService service;
  CountryConfig? config;
  Till? till;
  Failure? failure;
  String? problem;
  bool acting = false;

  Future<void> load() async {
    failure = null;
    config ??= (await service.countryConfig()).valueOrNull;
    switch (await service.till()) {
      case Ok(:final value):
        till = value;
      case Err(failure: final f):
        failure = f;
    }
    notifyListeners();
  }

  String money(int minor) => config?.money(minor).format() ?? '';

  /// Montant en unités principales (« 1 500 », « 12,50 ») ; nul : invalide.
  int? parseAmount(String text) {
    final currency = config?.currency;
    if (currency == null) return null;
    final minor = Money.parseMajor(text, currency);
    return minor == null || minor <= 0 ? null : minor;
  }

  /// Montant mineur → texte à éditer, selon les décimales de la devise.
  String amountText(int minor) {
    final units = config?.currency.minorUnits ?? 0;
    if (units == 0) return '$minor';
    final whole = minor ~/ _pow10(units);
    final rest = (minor % _pow10(units)).toString().padLeft(units, '0');
    return '$whole,$rest';
  }

  static int _pow10(int n) => n == 0 ? 1 : 10 * _pow10(n - 1);

  String _code(Failure f) => f is NetworkFailure ? 'offline' : f.message;

  /// Texte tapé ou dicté → vente à confirmer.
  Future<TillDraft?> read(String text) async {
    if (text.trim().isEmpty) return null;
    switch (await service.parse(text)) {
      case Ok(:final value):
        return value;
      case Err(failure: final f):
        problem = _code(f);
        notifyListeners();
        return null;
    }
  }

  /// Dictée : texte transcrit puis lu ; nul : rien compris ou refus.
  Future<TillDraft?> dictate() async {
    problem = null;
    switch (await service.dictate()) {
      case Ok(value: final text?):
        return await read(text);
      case Ok():
        problem = 'nothing_heard';
      case Err(failure: final f):
        problem = _code(f);
    }
    notifyListeners();
    return null;
  }

  Future<bool> record({
    required String label,
    required String amountText,
    required TillMethod method,
    String? variantId,
    int quantity = 1,
  }) async {
    final amount = parseAmount(amountText);
    if (acting || amount == null || label.trim().isEmpty) {
      problem = 'invalid_amount';
      notifyListeners();
      return false;
    }
    acting = true;
    problem = null;
    notifyListeners();
    final result = await service.record(
      label: label.trim(),
      amountMinor: amount,
      method: method,
      variantId: variantId,
      quantity: quantity,
    );
    acting = false;
    switch (result) {
      case Ok(:final value):
        till = value;
      case Err(failure: final f):
        problem = _code(f);
    }
    notifyListeners();
    return result.isOk;
  }

  Future<void> voidSale(TillSale sale) async {
    switch (await service.voidSale(sale)) {
      case Ok(:final value):
        till = value;
      case Err(failure: final f):
        problem = _code(f);
    }
    notifyListeners();
  }

  Future<bool> payout(String amountText) async {
    final amount = parseAmount(amountText);
    if (acting || amount == null) {
      problem = 'invalid_amount';
      notifyListeners();
      return false;
    }
    acting = true;
    problem = null;
    notifyListeners();
    final result = await service.payout(amount);
    acting = false;
    switch (result) {
      case Ok(:final value):
        till = value;
      case Err(failure: final f):
        problem = _code(f);
    }
    notifyListeners();
    return result.isOk;
  }
}
