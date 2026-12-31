import 'dart:async';

import 'package:dym_auth/src/place/place_finder.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:stacked/stacked.dart';

/// Pourquoi la position n'a pas servi : trois causes, trois messages.
enum PlaceIssue { refused, off, failed }

/// « Utiliser ma position » : demandée seulement au toucher.
class PlaceChoiceViewModel extends BaseViewModel {
  new({required this.finder});

  final PlaceFinder finder;

  PlaceIssue? get issue => _issue;
  PlaceIssue? _issue;

  Future<DeliveryPlace?> useMyPosition() async {
    if (isBusy) return null;
    _issue = null;
    return await runBusyFuture(_find());
  }

  Future<DeliveryPlace?> _find() async {
    switch (await finder.locate()) {
      case Err(failure: ForbiddenFailure()):
        _issue = PlaceIssue.refused;
      case Err():
        _issue = PlaceIssue.failed;
      case Ok(value: null):
        _issue = PlaceIssue.off;
      case Ok(value: final point?):
        final place = (await finder.describe(point)).valueOrNull;
        if (place == null) {
          _issue = PlaceIssue.failed;
        } else {
          finder.chosen(place, PlaceWay.position);
        }
        return place;
    }
    return null;
  }
}

/// Carte du lieu : épingle fixe, nom du point, recherche par nom.
class PlaceMapViewModel extends BaseViewModel {
  new({
    required this.finder,
    this._initial,
    this.searchDelay = const Duration(milliseconds: 350),
  });

  final PlaceFinder finder;
  final GeoPoint? _initial;

  /// Attente après la dernière lettre avant de chercher.
  final Duration searchDelay;

  GeoPoint? get start => _start;
  GeoPoint? _start;

  /// Vrai : la carte s'ouvre sur un repère choisi, donc de près.
  bool get close => _initial != null;

  DeliveryPlace? get place => _place;
  DeliveryPlace? _place;

  bool get naming => _naming;
  bool _naming = false;

  /// Le nom du point n'a pas pu être chargé.
  bool get unnamed => _unnamed;
  bool _unnamed = false;

  GeoPoint? _point;
  int _asked = 0;

  List<KnownPlace> get results => _results;
  List<KnownPlace> _results = const [];

  /// La dernière recherche n'a rien trouvé.
  bool get noResult => _noResult;
  bool _noResult = false;
  Timer? _timer;
  int _searches = 0;

  Future<void> load() async {
    _start = _initial ?? await runBusyFuture(finder.start());
    notifyListeners();
    if (_start case final point?) await moved(point);
  }

  /// La carte s'arrête sur [point] : seule la dernière réponse compte.
  Future<void> moved(GeoPoint point) async {
    if (_point == point && _place != null) return;
    _point = point;
    final ask = ++_asked;
    _naming = true;
    _unnamed = false;
    notifyListeners();
    final result = await finder.describe(point);
    if (ask != _asked || disposed) return;
    _place = result.valueOrNull;
    _naming = false;
    _unnamed = _place == null;
    notifyListeners();
  }

  Future<void> retry() async {
    if (_point case final point?) await moved(point);
  }

  void searchChanged(String text) {
    _timer?.cancel();
    final query = text.trim();
    final search = ++_searches;
    if (query.length < 2) {
      _results = const [];
      _noResult = false;
      notifyListeners();
      return;
    }
    _timer = Timer(searchDelay, () async {
      final found = await finder.search(query);
      if (search != _searches || disposed) return;
      _results = found.valueOrNull ?? const [];
      _noResult = found.isOk && _results.isEmpty;
      notifyListeners();
    });
  }

  void closeSearch() {
    _timer?.cancel();
    _searches++;
    _results = const [];
    _noResult = false;
    notifyListeners();
  }

  /// Lieu retenu ; nul tant que le point n'a pas de nom.
  DeliveryPlace? confirm() {
    final place = _naming ? null : _place;
    if (place != null) finder.chosen(place, PlaceWay.map);
    return place;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
