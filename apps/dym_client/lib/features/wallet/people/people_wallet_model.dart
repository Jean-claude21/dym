import 'package:dym_chat/dym_chat.dart' show minorFromText;
import 'package:dym_core/dym_core.dart';
import 'package:dym_data/dym_data.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:stacked/stacked.dart';

/// Avoir entre personnes (spec 100), simulé : jamais de retrait.
abstract interface class PeopleWalletService {
  Future<Result<CountryConfig>> countryConfig();
  Future<Result<PeopleWallet>> overview();
  Future<Result<String?>> recipient(String handle);
  Future<Result<void>> send(String handle, int amountMinor, {String? note});
  Future<Result<void>> request(String handle, int amountMinor, {String? note});
  Future<Result<void>> answer(String requestId, {required bool pay});
  Future<Result<void>> topupFor(String handle, int amountMinor);
  Future<Result<Family>> family();
  Future<Result<Family>> invite(String handle);
  Future<Result<Family>> accept(String parentId);
  Future<Result<Family>> setRules(
    String childId, {
    int? allowanceMinor,
    int everyDays = 7,
    int? dailyLimitMinor,
  });

  /// Rayons autorisés pour un enfant (spec 104) ; vide : tous.
  Future<Result<Family>> setCategories(String childId, List<String> ids);
}

class NeonPeopleWalletService implements PeopleWalletService {
  new(this._repository, {required this._config});

  final PeopleWalletRepository _repository;
  final Future<Result<CountryConfig>> Function() _config;

  @override
  Future<Result<CountryConfig>> countryConfig() => _config();

  @override
  Future<Result<PeopleWallet>> overview() => _repository.overview();

  @override
  Future<Result<String?>> recipient(String handle) =>
      _repository.recipient(handle);

  @override
  Future<Result<void>> send(String handle, int amountMinor, {String? note}) =>
      _repository.send(
        handle,
        amountMinor,
        note: note,
        idempotencyKey: Uuid.v4(),
      );

  @override
  Future<Result<void>> request(
    String handle,
    int amountMinor, {
    String? note,
  }) => _repository.request(handle, amountMinor, note: note);

  @override
  Future<Result<void>> answer(String requestId, {required bool pay}) =>
      _repository.answer(requestId, pay: pay, idempotencyKey: Uuid.v4());

  @override
  Future<Result<void>> topupFor(String handle, int amountMinor) =>
      _repository.topupFor(handle, amountMinor, idempotencyKey: Uuid.v4());

  @override
  Future<Result<Family>> family() => _repository.family();

  @override
  Future<Result<Family>> invite(String handle) => _repository.invite(handle);

  @override
  Future<Result<Family>> accept(String parentId) =>
      _repository.accept(parentId);

  @override
  Future<Result<Family>> setRules(
    String childId, {
    int? allowanceMinor,
    int everyDays = 7,
    int? dailyLimitMinor,
  }) => _repository.setRules(
    childId,
    allowanceMinor: allowanceMinor,
    everyDays: everyDays,
    dailyLimitMinor: dailyLimitMinor,
  );

  @override
  Future<Result<Family>> setCategories(String childId, List<String> ids) =>
      _repository.setCategories(childId, ids);
}

/// Gestes possibles depuis l'écran « Entre proches ».
enum PeopleAction { send, request, topupFor }

class PeopleWalletViewModel extends BaseViewModel {
  new({required this.service});

  final PeopleWalletService service;
  PeopleWallet? wallet;
  Family? family;
  CountryConfig? config;
  Failure? failure;
  Failure? actionFailure;

  Future<void> load() async {
    failure = null;
    config ??= (await service.countryConfig()).valueOrNull;
    final (w, f) = await (service.overview(), service.family()).wait;
    switch (w) {
      case Ok(:final value):
        wallet = value;
      case Err(failure: final e):
        failure = e;
    }
    family = f.valueOrNull ?? family;
    notifyListeners();
  }

  String money(int minor) => config?.money(minor).format() ?? '$minor';

  int? minor(String text) =>
      minorFromText(text, config?.currency.minorUnits ?? 0);

  Future<bool> _act(Future<Result<Object?>> Function() work) async {
    actionFailure = null;
    final result = await runBusyFuture(work());
    if (result case Err(:final failure)) actionFailure = failure;
    await load();
    return result.isOk;
  }

  Future<bool> run(
    PeopleAction action,
    String handle,
    int amountMinor, {
    String? note,
  }) => _act(
    () => switch (action) {
      PeopleAction.send => service.send(handle, amountMinor, note: note),
      PeopleAction.request => service.request(handle, amountMinor, note: note),
      PeopleAction.topupFor => service.topupFor(handle, amountMinor),
    },
  );

  Future<bool> answer(PeopleRequest r, {required bool pay}) =>
      _act(() => service.answer(r.id, pay: pay));

  Future<bool> invite(String handle) => _act(() => service.invite(handle));

  Future<bool> accept(FamilyMember parent) =>
      _act(() => service.accept(parent.userId));

  Future<bool> setRules(
    FamilyMember child, {
    int? allowanceMinor,
    int everyDays = 7,
    int? dailyLimitMinor,
  }) => _act(
    () => service.setRules(
      child.userId,
      allowanceMinor: allowanceMinor,
      everyDays: everyDays,
      dailyLimitMinor: dailyLimitMinor,
    ),
  );

  Future<bool> setCategories(FamilyMember child, List<String> ids) =>
      _act(() => service.setCategories(child.userId, ids));
}

/// Message d'un refus de la base.
String peopleErrorText(DymLocalizations l10n, Failure? f) =>
    switch (f?.message) {
      'wallet_insufficient' => l10n.walletErrorInsufficient,
      'recipient_unknown' => l10n.peopleUnknownCode,
      'child_daily_limit' => l10n.peopleChildLimit,
      'child_category_blocked' => l10n.peopleChildCategory,
      'currency_mismatch' => l10n.peopleCurrencyMismatch,
      _ => f is NetworkFailure ? l10n.errorOffline : l10n.errorGeneric,
    };
