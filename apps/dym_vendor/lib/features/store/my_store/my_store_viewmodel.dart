import 'package:dym_core/dym_core.dart';
import 'package:dym_map/dym_map.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_vendor/features/store/onboarding/store_onboarding_viewmodel.dart';
import 'package:dym_vendor/features/store/store_service.dart';
import 'package:stacked/stacked.dart';

/// « Ma boutique » : ouverture en un geste (US4) et accès aux réglages.
class MyStoreViewModel extends BaseViewModel {
  new({required this._service, required this._onEdit, this.uploadPortrait});

  /// Prend ou choisit une photo puis l'envoie ; renvoie sa clé (nulle si
  /// annulé). Nul : pas de portrait proposé.
  final Future<Result<String?>> Function(PhotoSource source)? uploadPortrait;

  bool get savingPortrait => _savingPortrait;
  bool _savingPortrait = false;

  /// Échec du dernier envoi de portrait.
  Failure? get portraitFailure => _portraitFailure;
  Failure? _portraitFailure;

  /// Nouveau portrait (spec 113) : envoi de la photo, puis enregistrement.
  Future<void> changePortrait(PhotoSource source) async {
    final upload = uploadPortrait;
    if (upload == null) return;
    _portraitFailure = null;
    _savingPortrait = true;
    notifyListeners();
    final key = await upload(source);
    switch (key) {
      case Ok(value: final k?):
        switch (await _service.setPortrait(k)) {
          case Ok(value: final s?):
            _store = s;
          case Ok():
            break;
          case Err(:final failure):
            _portraitFailure = failure;
        }
      case Ok():
        break;
      case Err(:final failure):
        _portraitFailure = failure;
    }
    _savingPortrait = false;
    notifyListeners();
  }

  final StoreService _service;

  /// Ouvre le réglage d'une étape ; se termine au retour.
  final Future<void> Function(StoreStep step) _onEdit;

  MyStore? _store;
  CountryConfig? _config;
  List<StoreAccess> _stores = const [];

  /// Boutiques où je travaille (succursales, spec 087).
  List<StoreAccess> get stores => _stores;
  Failure? _loadFailure;
  Failure? _toggleFailure;
  bool _toggling = false;

  MyStore? get store => _store;
  CountryConfig? get config => _config;
  Failure? get loadFailure => _loadFailure;
  Failure? get toggleFailure => _toggleFailure;
  bool get toggling => _toggling;
  bool get offline => _loadFailure is NetworkFailure;
  bool get ready => _store != null && _config != null;
  bool get suspended => _store?.status == StoreStatus.suspended;

  /// Boutique en validation par l'équipe, ou refusée (spec 096).
  bool get inReview => _store?.status == StoreStatus.review;
  bool get rejected => _store?.status == StoreStatus.rejected;

  /// Point de la boutique sur la carte (spec 095) : adresse de retrait
  /// située, sinon centre du quartier ; comme `app.store_point` en base.
  DymLatLng? get storePoint {
    final s = _store;
    if (s == null) return null;
    final pickup = s.pickupAddress;
    if ((pickup?.latitude, pickup?.longitude) case (final lat?, final lng?)) {
      return DymLatLng(lat, lng);
    }
    final zone = _config?.zones.where((z) => z.id == s.zoneId).firstOrNull;
    if (zone case Zone(:final latitude?, :final longitude?)) {
      return DymLatLng(latitude, longitude);
    }
    return null;
  }

  /// Interrupteur sur « ouverte », mais hors des horaires.
  bool get closedByHours => (_store?.isOpen ?? false) && !_openNow;

  bool _openNow = true;

  Future<void> _refreshOpenNow() async {
    final result = await _service.openNow();
    if (result case Ok(:final value)) _openNow = value;
  }

  Future<void> load() async {
    _loadFailure = null;
    setBusy(true);
    final config = await _service.countryConfig();
    final store = await _service.myStore();
    switch ((config, store)) {
      case (Ok(value: final cfg), Ok(value: final current?)):
        _config = cfg;
        _store = current;
        await _refreshOpenNow();
        if (await _service.myStores() case Ok(:final value)) _stores = value;
      case (Ok(), Ok()):
        _loadFailure = const NotFoundFailure('aucune boutique');
      case (Err(:final failure), _) || (_, Err(:final failure)):
        _loadFailure = failure;
    }
    setBusy(false);
  }

  /// Rayon de livraison (spec 094) ; vrai si la base l'a enregistré.
  Future<bool> setDeliveryRadius(int meters) async {
    final result = await _service.update({'delivery_radius_m': meters});
    if (result case Ok(value: final current?)) {
      _store = current;
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Ouvre ou ferme la boutique ; l'interrupteur suit l'état renvoyé par la
  /// base.
  Future<void> setOpen({required bool open}) async {
    if (_toggling || suspended) return;
    _toggling = true;
    _toggleFailure = null;
    notifyListeners();
    final result = await _service.setOpen(open: open);
    switch (result) {
      case Ok(value: final current?):
        _store = current;
        await _refreshOpenNow();
      case Ok():
        _toggleFailure = const NotFoundFailure('aucune boutique');
      case Err(:final failure):
        _toggleFailure = failure;
    }
    _toggling = false;
    notifyListeners();
  }

  /// Réglage d'une étape puis relecture de la boutique.
  Future<void> edit(StoreStep step) async {
    await _onEdit(step);
    final result = await _service.myStore();
    if (result case Ok(value: final current?)) {
      _store = current;
      notifyListeners();
    }
  }

  /// Change de boutique active ; vrai si la base l'a acceptée.
  Future<bool> switchStore(String storeId) async {
    final result = await _service.setActiveStore(storeId);
    if (result case Ok(:final value)) _stores = value;
    return result is Ok;
  }
}
