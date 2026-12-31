part of 'discovery_models.dart';

/// Résultats d'une recherche ou d'un rayon.
@immutable
@JsonSerializable()
class SearchResults {
  const new({
    this.total = 0,
    this.products = const [],
    this.stores = const [],
    this.fuzzy = false,
  });

  factory fromJson(Map<String, dynamic> json) => _$SearchResultsFromJson(json);

  final int total;
  final List<CatalogItem> products;
  final List<PublicStore> stores;

  /// Résultats approchés : la recherche exacte n'a rien trouvé (spec 079).
  final bool fuzzy;

  bool get isEmpty => products.isEmpty && stores.isEmpty;
}

/// Tri des résultats.
enum SearchSort {
  relevance('relevance'),
  priceAsc('price_asc'),
  priceDesc('price_desc');

  new(this.code);

  final String code;
}

/// Critères d'une recherche (montants en unités mineures).
@immutable
class SearchQuery {
  const new({
    this.text,
    this.zoneId,
    this.categoryId,
    this.origin,
    this.minPriceMinor,
    this.maxPriceMinor,
    this.availableOnly = false,
    this.sort = SearchSort.relevance,
    this.limit = 20,
    this.offset = 0,
    this.latitude,
    this.longitude,
  });

  final String? text;
  final String? zoneId;

  /// Point où l'on livre (spec 117) ; il passe avant le quartier.
  final double? latitude;
  final double? longitude;
  final String? categoryId;
  final String? origin;
  final int? minPriceMinor;
  final int? maxPriceMinor;
  final bool availableOnly;
  final SearchSort sort;
  final int limit;
  final int offset;

  /// Filtres actifs (hors texte et quartier), pour l'événement et le badge.
  int get activeFilters => [
    categoryId,
    origin,
    minPriceMinor,
    maxPriceMinor,
    if (availableOnly) true,
    if (sort != SearchSort.relevance) true,
  ].nonNulls.length;

  Map<String, Object?> toParams() => {
    'p_query': text,
    'p_zone': zoneId,
    'p_category': categoryId,
    'p_origin': origin,
    'p_min_price': minPriceMinor,
    'p_max_price': maxPriceMinor,
    'p_available_only': availableOnly,
    'p_sort': sort.code,
    'p_limit': limit,
    'p_offset': offset,
    'p_latitude': ?latitude,
    'p_longitude': ?longitude,
  };

  SearchQuery copyWith({
    String? text,
    String? zoneId,
    int? offset,
    double? latitude,
    double? longitude,
  }) => SearchQuery(
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    text: text ?? this.text,
    zoneId: zoneId ?? this.zoneId,
    categoryId: categoryId,
    origin: origin,
    minPriceMinor: minPriceMinor,
    maxPriceMinor: maxPriceMinor,
    availableOnly: availableOnly,
    sort: sort,
    limit: limit,
    offset: offset ?? this.offset,
  );
}
