part of 'cart_viewmodels.dart';

// ------------------------------------------------------------------ livraison

/// Livraison (écran 34) : adresse, mode par boutique, remplacement.
class DeliveryViewModel extends _CartLoadingViewModel {
  new({required CartService service}) : super(service) {
    service.cart.addListener(notifyListeners);
  }

  List<CustomerAddress> _addresses = const [];

  CartView get cart => service.cart.value;
  List<CustomerAddress> get addresses => _addresses;
  bool get ready => _config != null && !failed;
  String? get addressId => cart.addressId;
  bool get substitutionAllowed => service.selection.substitutionAllowed;

  @override
  Future<void> load() => run(() async {
    service.checkoutStarted();
    return await _reload();
  });

  Future<Failure?> _reload() async {
    final list = await service.addresses();
    if (list case Err(:final failure)) return failure;
    _addresses = list.valueOrNull!;
    return (await service.refresh()).failureOrNull;
  }

  /// Après l'écran « nouvelle adresse ».
  Future<void> reloadAddresses() => run(_reload);

  Future<void> selectAddress(String id) async {
    await service.select(addressId: id);
    notifyListeners();
  }

  Future<void> setMode(String storeId, Fulfillment mode) async {
    await service.select(modes: {...cart.modes, storeId: mode});
    notifyListeners();
  }

  Future<void> setSubstitution({required bool allowed}) async {
    await service.select(substitutionAllowed: allowed);
    notifyListeners();
  }

  @override
  void dispose() {
    service.cart.removeListener(notifyListeners);
    super.dispose();
  }
}

// ------------------------------------------------------------------ adresses

/// Mes adresses (écran 35).
class AddressesViewModel extends _CartLoadingViewModel {
  new({required CartService service}) : super(service);

  List<CustomerAddress> _addresses = const [];
  Failure? _actionFailure;

  List<CustomerAddress> get addresses => _addresses;
  bool get ready => _config != null && !failed;
  Failure? get actionFailure => _actionFailure;

  @override
  Future<void> load() => run(() async {
    final result = await service.addresses();
    _addresses = result.valueOrNull ?? const [];
    return result.failureOrNull;
  });

  Future<void> setDefault(String id) =>
      _act(() => service.setDefaultAddress(id));

  Future<void> delete(String id) => _act(() => service.deleteAddress(id));

  Future<void> _act(
    Future<Result<List<CustomerAddress>>> Function() action,
  ) async {
    _actionFailure = null;
    final result = await runBusyFuture(action());
    switch (result) {
      case Ok(:final value):
        _addresses = value;
      case Err(:final failure):
        _actionFailure = failure;
    }
    notifyListeners();
  }
}

/// Nouvelle adresse ou modification (écran 36). La position de l'appareil,
/// si elle est donnée, est conservée avec l'adresse.
class AddressFormViewModel extends _CartLoadingViewModel {
  new({required CartService service, this.initial}) : super(service) {
    final a = initial;
    if (a != null) {
      _kind = a.kind;
      label = a.label ?? '';
      _forSomeone = a.recipientName != null;
      recipient = a.recipientName ?? '';
      _place = DeliveryPlace(
        zoneId: a.zoneId,
        countryCode: a.countryCode ?? '',
        latitude: a.latitude,
        longitude: a.longitude,
        name: a.zoneName,
        city: a.cityName,
      );
      landmark = a.landmark;
      phone = a.phone;
      _isDefault = a.isDefault;
    }
  }

  /// Adresse modifiée (nulle : nouvelle).
  final CustomerAddress? initial;

  static final _phonePattern = RegExp(r'^\+?[0-9 ]{8,20}$');

  AddressKind _kind = AddressKind.home;
  String label = '';

  /// « Pour un proche » : son nom et son téléphone (spec 117).
  bool get forSomeone => _forSomeone;
  bool _forSomeone = false;
  String recipient = '';

  /// Lieu de l'adresse ; nul tant qu'il n'est pas choisi.
  DeliveryPlace? get place => _place;
  DeliveryPlace? _place;
  String landmark = '';
  String phone = '';
  bool _isDefault = false;
  bool _submitted = false;
  Failure? _saveFailure;

  AddressKind get kind => _kind;
  bool get isDefault => _isDefault;
  bool get ready => _config != null && !failed;
  Failure? get saveFailure => _saveFailure;
  bool get editing => initial != null;

  bool get recipientValid {
    final n = recipient.trim().length;
    return !_forSomeone || (n >= 2 && n <= 60);
  }

  /// Hors des villes servies, une adresse ne peut pas être livrée.
  bool get placeValid => _place?.covered ?? false;

  bool get landmarkValid {
    final n = landmark.trim().length;
    return n >= 3 && n <= 200;
  }

  bool get phoneValid => _phonePattern.hasMatch(phone.trim());

  /// Erreurs affichées seulement après une tentative d'enregistrement.
  bool get showErrors => _submitted;

  bool get canSave => !isBusy;

  @override
  Future<void> load() async {
    await run(() async => null);
  }

  void setForSomeone({required bool value}) {
    if (_forSomeone == value) return;
    _forSomeone = value;
    // Ni mon numéro ni « Maison » pour l'adresse d'un proche.
    if (value) _isDefault = false;
    notifyListeners();
  }

  void setRecipient(String value) {
    recipient = value;
    notifyListeners();
  }

  void choosePlace(DeliveryPlace value) {
    _place = value;
    notifyListeners();
  }

  void setKind(AddressKind value) {
    _kind = value;
    notifyListeners();
  }

  void setLandmark(String value) {
    landmark = value;
    notifyListeners();
  }

  void setPhone(String value) {
    phone = value;
    notifyListeners();
  }

  void setDefault({required bool value}) {
    _isDefault = value;
    notifyListeners();
  }

  /// Enregistre ; `true` si l'adresse est enregistrée.
  Future<bool> save() async {
    _submitted = true;
    _saveFailure = null;
    notifyListeners();
    final place = _place;
    if (place == null ||
        !placeValid ||
        !recipientValid ||
        !landmarkValid ||
        !phoneValid) {
      return false;
    }
    final result = await runBusyFuture(
      service.saveAddress(
        AddressInput(
          id: initial?.id ?? service.newId(),
          kind: _forSomeone ? AddressKind.other : _kind,
          recipientName: _forSomeone ? recipient.trim() : null,
          label: label.trim().isEmpty ? null : label.trim(),
          zoneId: place.zoneId,
          landmark: landmark.trim(),
          phone: phone.trim(),
          latitude: place.latitude,
          longitude: place.longitude,
          isDefault: _isDefault,
        ),
      ),
    );
    if (result case Err(:final failure)) {
      _saveFailure = failure;
      notifyListeners();
      return false;
    }
    return true;
  }
}
