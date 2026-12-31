import 'dart:async';

import 'package:dym_auth/dym_auth.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_data/dym_data.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Accès de l'app cliente à la découverte. Le lieu de livraison est partagé
/// par les écrans (accueil, rayon, recherche, fiche) : son point décide des
/// boutiques, son quartier le nomme (spec 117). Remplaçable en test.
abstract interface class DiscoveryService {
  /// Lieu de livraison : celui choisi sur ce téléphone, sinon le profil.
  ValueListenable<DeliveryPlace?> get place;

  /// Quartier du lieu (contenus et services encore rattachés au quartier).
  ValueListenable<String?> get zone;

  /// Choix d'un lieu : position, carte, recherche.
  PlaceFinder get places;

  /// Change de lieu : pays, devise, boutiques et référentiel suivent.
  Future<Result<PlaceChange>> choosePlace(DeliveryPlace place);

  /// Boutiques du panier qui ne livrent pas [place].
  Future<Result<List<UnservedStore>>> unservedAt(DeliveryPlace place);

  /// Retire du panier les produits de ces boutiques, à la demande.
  Future<Result<void>> removeStores(List<String> storeIds);

  /// Référentiel du pays (quartiers, rayons, origines, unités, devise).
  Future<Result<CountryConfig>> countryConfig();

  /// Boutiques qui livrent le quartier choisi, et estimation.
  Future<Result<DiscoverResult>> discover();

  /// Fil personnel de l'accueil (spec 027) pour le quartier choisi.
  Future<Result<HomeFeed>> homeFeed();

  /// Recherche ou rayon, dans le quartier choisi.
  Future<Result<SearchResults>> search(SearchQuery query);

  /// Carte (spec 095) : boutiques dans un cadre, ouvertes d'abord.
  Future<Result<List<PublicStore>>> mapStores({
    required double south,
    required double west,
    required double north,
    required double east,
    String? categoryId,
    bool openOnly = false,
  });

  /// Dernière position trouvée, sinon le lieu choisi.
  GeoPoint? get lastPosition;

  /// Position de l'appareil, sur demande (`null` : refusée ou indisponible).
  Future<Result<GeoPoint?>> myPosition();

  /// Pays ouverts (explorateur de la carte).
  Future<Result<List<Country>>> countries();

  /// Référentiel d'un autre pays (villes et quartiers de la carte).
  Future<Result<CountryConfig>> configOf(String countryCode);

  /// `store_map_viewed` : nombres et filtres seulement, jamais la position.
  void storeMapViewed({
    required int stores,
    required bool openOnly,
    required bool category,
  });

  Future<Result<StorePageData>> storePage(String storeId);

  /// Avis publics d'une boutique (écran 64).
  Future<Result<StoreReviews>> storeReviews(String storeId);

  Future<Result<ProductPageData>> productPage(String productId);

  /// Image d'une photo du catalogue.
  ImageProvider photo(String objectKey);

  /// `search_performed` : nombres seulement, jamais le texte saisi.
  void searchPerformed(SearchQuery query, int total);

  /// `product_viewed`.
  void productViewed(String productId);
}

/// Implémentation Neon.
class NeonDiscoveryService implements DiscoveryService {
  new({
    required this._discovery,
    required this._reference,
    required this._events,
    required this._auth,
    required this._environment,
    required this._reviews,
    this._visitor,
  }) {
    _sync();
    _visitor?.addListener(_sync);
  }

  /// Lieu choisi sur ce téléphone, avec ou sans compte (spec 117).
  final DeliveryPlaceStore? _visitor;

  final ReviewRepository _reviews;

  @override
  Future<Result<StoreReviews>> storeReviews(String storeId) =>
      _reviews.storeReviews(storeId);

  final DiscoveryRepository _discovery;
  final ReferenceRepository _reference;
  final EventsRepository _events;
  final AuthService _auth;
  final DymEnvironment _environment;
  final _place = ValueNotifier<DeliveryPlace?>(null);
  final _zone = ValueNotifier<String?>(null);
  CountryConfig? _config;

  /// Dernière position donnée par l'appareil (jamais gardée hors session).
  GeoPoint? _position;

  String? get _countryCode => _place.value?.countryCode;

  @override
  ValueListenable<DeliveryPlace?> get place => _place;

  @override
  ValueListenable<String?> get zone => _zone;

  @override
  PlaceFinder get places => _auth.places;

  /// Lieu en vigueur. Celui du téléphone passe avant le profil s'il vient de
  /// la visite, ou de ce compte tant que le profil n'a pas changé ailleurs.
  void _sync() {
    final me = _auth.me;
    final device = _visitor?.value;
    final profile = me?.profile;
    final mine =
        device != null &&
        (device.owner == null ||
            (me != null &&
                device.owner == me.userId &&
                (profile == null || device.zoneId == profile.zoneId)));
    _place.value = mine
        ? device
        : switch (profile?.zoneId) {
            final zoneId? => DeliveryPlace(
              zoneId: zoneId,
              countryCode: profile!.countryCode,
            ),
            null => null,
          };
    _zone.value = _place.value?.zoneId;
  }

  /// Lieu choisi en visite, puis connexion : il devient celui du compte.
  Future<void> _adopt() async {
    final device = _visitor?.value;
    if (device == null || device.owner != null || _auth.me?.profile == null) {
      return;
    }
    await choosePlace(device);
  }

  @override
  Future<Result<PlaceChange>> choosePlace(DeliveryPlace place) async {
    final me = _auth.me;
    var change = PlaceChange(countryCode: place.countryCode);
    if (me?.profile case final profile? when profile.zoneId != place.zoneId) {
      switch (await _discovery.setMyPlace(place.zoneId)) {
        case Ok(:final value):
          change = value;
        case Err(:final failure):
          return Err(failure);
      }
      // Profil relu : pays, devise et rayons suivent partout.
      await _auth.bootstrap();
    }
    await _visitor?.save(place.ownedBy(me?.userId));
    _sync();
    return Ok(change);
  }

  @override
  Future<Result<List<UnservedStore>>> unservedAt(DeliveryPlace place) async =>
      _auth.me == null
      ? const Ok([])
      : await _discovery.cartUnserved(
          place.zoneId,
          latitude: place.latitude,
          longitude: place.longitude,
        );

  @override
  Future<Result<void>> removeStores(List<String> storeIds) =>
      _discovery.removeStoresFromCart(storeIds);

  @override
  Future<Result<CountryConfig>> countryConfig() async {
    _sync();
    await _adopt();
    final code = _countryCode;
    final cached = _config;
    // Référentiel gardé tant que le pays ne change pas (spec 110).
    if (cached != null && cached.country.code == code) return Ok(cached);
    if (code == null) return const Err(UnauthenticatedFailure('profil'));
    final result = await _reference.countryConfig(code);
    if (result case Ok(:final value)) _config = value;
    return result;
  }

  @override
  Future<Result<HomeFeed>> homeFeed() async {
    final place = _place.value;
    if (place == null) return const Ok(HomeFeed());
    return await _discovery.homeFeed(
      place.zoneId,
      latitude: place.latitude,
      longitude: place.longitude,
    );
  }

  @override
  Future<Result<DiscoverResult>> discover() async {
    final place = _place.value;
    if (place == null) return const Ok(DiscoverResult());
    return await _discovery.discover(
      place.zoneId,
      latitude: place.latitude,
      longitude: place.longitude,
    );
  }

  @override
  Future<Result<SearchResults>> search(SearchQuery query) {
    final place = _place.value;
    return _discovery.search(
      query.zoneId != null
          ? query
          : query.copyWith(
              zoneId: place?.zoneId,
              latitude: place?.latitude,
              longitude: place?.longitude,
            ),
    );
  }

  @override
  Future<Result<List<PublicStore>>> mapStores({
    required double south,
    required double west,
    required double north,
    required double east,
    String? categoryId,
    bool openOnly = false,
  }) => _discovery.mapStores(
    south: south,
    west: west,
    north: north,
    east: east,
    categoryId: categoryId,
    openOnly: openOnly,
  );

  @override
  GeoPoint? get lastPosition => _position ?? _place.value?.point;

  @override
  Future<Result<GeoPoint?>> myPosition() async {
    final result = await places.locate();
    if (result case Ok(value: final point?)) _position = point;
    return result;
  }

  @override
  Future<Result<List<Country>>> countries() => _reference.countries();

  @override
  Future<Result<CountryConfig>> configOf(String countryCode) async {
    if (_config case final c? when c.country.code == countryCode) {
      return Ok(c);
    }
    return await _reference.countryConfig(countryCode);
  }

  @override
  void storeMapViewed({
    required int stores,
    required bool openOnly,
    required bool category,
  }) => unawaited(
    _events.track(
      'store_map_viewed',
      countryCode: _countryCode,
      props: {'stores': stores, 'open_only': openOnly, 'category': category},
    ),
  );

  @override
  Future<Result<StorePageData>> storePage(String storeId) =>
      _discovery.storePage(storeId);

  @override
  Future<Result<ProductPageData>> productPage(String productId) =>
      _discovery.productPage(
        productId,
        zoneId: _zone.value,
        latitude: _place.value?.latitude,
        longitude: _place.value?.longitude,
      );

  @override
  ImageProvider photo(String objectKey) =>
      dymNetworkImage(_environment.media(objectKey).toString());

  @override
  void searchPerformed(SearchQuery query, int total) => unawaited(
    _events.track(
      'search_performed',
      countryCode: _countryCode,
      props: {
        'results': total,
        'filters': query.activeFilters,
        'has_text': (query.text ?? '').trim().isNotEmpty,
      },
    ),
  );

  @override
  void productViewed(String productId) => unawaited(
    _events.track(
      'product_viewed',
      countryCode: _countryCode,
      entityType: 'product',
      entityId: productId,
    ),
  );
}
