part of 'discovery_viewmodels.dart';

// ------------------------------------------------------------------ recherche

/// Onglet des résultats.
enum SearchTab { all, products, stores }

/// Filtres modifiables (écran 30).
class SearchFilters {
  const new({
    this.sort = SearchSort.relevance,
    this.origin,
    this.categoryId,
    this.minPriceMinor,
    this.maxPriceMinor,
    this.availableOnly = false,
  });

  final SearchSort sort;
  final String? origin;
  final String? categoryId;
  final int? minPriceMinor;
  final int? maxPriceMinor;
  final bool availableOnly;

  bool get priceValid =>
      minPriceMinor == null ||
      maxPriceMinor == null ||
      minPriceMinor! <= maxPriceMinor!;
}

/// Recherche (écrans 29 et 30) : texte, filtres, tris, pagination (US2).
class SearchViewModel extends BaseViewModel {
  new({
    required this._service,
    this.debounce = const Duration(milliseconds: 350),
    this.ai,
  });

  final DiscoveryService _service;
  final Duration debounce;

  /// Recherche augmentée (spec 018) ; absente : recherche texte seule.
  final SearchAiService? ai;

  /// Voix et photo proposées (flag `ai_search` du pays).
  bool aiEnabled = false;
  List<SearchHistoryEntry> history = const [];
  List<SearchSuggestion> suggestions = const [];

  /// Produits les plus demandés près d'elle (fil d'accueil), proposés avant
  /// la saisie ; vide si le fil ne répond pas.
  List<String> popular = const [];

  /// Recherche lancée depuis une photo : vignette et texte reconnu (72).
  ({Uint8List bytes, String query})? photo;
  bool analyzingPhoto = false;

  /// Échec de la photo ou rien de reconnu (`Ok(null)`).
  Result<void>? photoOutcome;
  Timer? _suggestTimer;
  int _suggestGeneration = 0;

  static const minLength = 2;
  static const pageSize = 20;

  CountryConfig? _config;
  SearchResults? _results;
  Failure? _failure;
  Timer? _timer;
  bool _loadingMore = false;
  int _generation = 0;

  String text = '';
  SearchTab tab = SearchTab.all;
  SearchFilters filters = const SearchFilters();

  DiscoveryService get service => _service;
  CountryConfig? get config => _config;
  SearchResults? get results => _results;
  Failure? get failure => _failure;
  bool get offline => _failure is NetworkFailure;
  bool get tooShort => text.trim().length < minLength;
  bool get loadingMore => _loadingMore;
  bool get hasMore => (_results?.products.length ?? 0) < (_results?.total ?? 0);

  int get activeFilters => _query(0).activeFilters;

  /// Rayons proposés avant la saisie (design « Épuré »).
  List<Category> get aisles => _config?.topCategories ?? const [];

  bool _listened = false;

  /// Vrai une seule fois : l'écoute demandée à l'ouverture ne se rouvre pas.
  bool takeListening() {
    if (_listened || ai == null) return false;
    return _listened = true;
  }

  Future<void> init({String initialText = '', PhotoSource? photo}) async {
    final config = await _service.countryConfig();
    if (config case Ok(:final value)) _config = value;
    text = initialText;
    final ai = this.ai;
    if (ai != null) {
      aiEnabled = await ai.aiEnabled();
      if (await ai.history() case Ok(:final value)) history = value;
    }
    if (await _service.homeFeed() case Ok(:final value)) {
      popular = {for (final p in value.popular) p.name}.take(8).toList();
    }
    notifyListeners();
    if (photo != null) return await searchPhoto(photo);
    if (!tooShort) await submit();
  }

  /// Recherche validée (touche Rechercher, voix, photo, historique,
  /// suggestion) : retenue dans l'historique.
  Future<void> searchFor(String value, SearchSource source) async {
    text = value.trim();
    suggestions = const [];
    if (source != SearchSource.photo) photo = null;
    photoOutcome = null;
    notifyListeners();
    await submit();
    await _remember(source);
  }

  /// Touche « Rechercher » du clavier.
  Future<void> submitTyped() => searchFor(text, SearchSource.text);

  /// Produit ouvert depuis les résultats : la recherche est retenue.
  Future<void> openedResult() => _remember(SearchSource.text);

  Future<void> _remember(SearchSource source) async {
    final ai = this.ai;
    if (ai == null || tooShort) return;
    await ai.remember(text.trim(), source);
    if (await ai.history() case Ok(:final value)) history = value;
    notifyListeners();
  }

  Future<void> forgetHistory() async {
    if (await ai?.forget() case Ok()) history = const [];
    notifyListeners();
  }

  /// Photo prise ou choisie, décrite par l'IA, puis cherchée.
  Future<void> searchPhoto(PhotoSource source) async {
    final ai = this.ai;
    if (ai == null) return;
    final picked = await ai.pickPhoto(source);
    switch (picked) {
      case Err(:final failure):
        photoOutcome = Err(failure);
        notifyListeners();
        return;
      case Ok(value: null):
        return;
      case Ok(value: final p?):
        analyzingPhoto = true;
        photoOutcome = null;
        notifyListeners();
        final described = await ai.describePhoto(p);
        analyzingPhoto = false;
        switch (described) {
          case Err(:final failure):
            photoOutcome = Err(failure);
            notifyListeners();
          case Ok(value: null):
            photoOutcome = const Ok(null);
            notifyListeners();
          case Ok(value: final query?):
            photo = (bytes: p.bytes, query: query);
            await searchFor(query, SearchSource.photo);
        }
    }
  }

  /// « Modifier » : le texte reconnu redevient une recherche ordinaire.
  void editPhotoQuery() {
    photo = null;
    notifyListeners();
  }

  void _suggest() {
    _suggestTimer?.cancel();
    final ai = this.ai;
    final prefix = text.trim();
    if (ai == null || prefix.isEmpty) {
      suggestions = const [];
      return;
    }
    _suggestTimer = Timer(debounce ~/ 2, () async {
      final generation = ++_suggestGeneration;
      final result = await ai.suggestions(prefix);
      if (generation != _suggestGeneration || text.trim() != prefix) return;
      suggestions = [
        for (final s in result.valueOrNull ?? const <SearchSuggestion>[])
          if (s.label.resolve('fr').toLowerCase() != prefix.toLowerCase()) s,
      ];
      notifyListeners();
    });
  }

  SearchQuery _query(int offset) => SearchQuery(
    text: text.trim(),
    categoryId: filters.categoryId,
    origin: filters.origin,
    minPriceMinor: filters.minPriceMinor,
    maxPriceMinor: filters.maxPriceMinor,
    availableOnly: filters.availableOnly,
    sort: filters.sort,
    offset: offset,
  );

  /// Saisie : recherche après une courte pause (pas de requête par lettre).
  void setText(String value) {
    text = value;
    photo = null;
    _suggest();
    _timer?.cancel();
    if (tooShort) {
      _results = null;
      _failure = null;
      notifyListeners();
      return;
    }
    _timer = Timer(debounce, submit);
    notifyListeners();
  }

  /// Lance la recherche maintenant.
  Future<void> submit() async {
    _timer?.cancel();
    if (tooShort) return;
    final generation = ++_generation;
    _failure = null;
    setBusy(true);
    final query = _query(0);
    final result = await _service.search(query);
    // Une recherche plus récente a été lancée : ce résultat est périmé.
    if (generation != _generation) return;
    switch (result) {
      case Ok(:final value):
        _results = value;
        _service.searchPerformed(query, value.total);
      case Err(:final failure):
        _failure = failure;
    }
    setBusy(false);
  }

  Future<void> loadMore() async {
    final current = _results;
    if (current == null || !hasMore || _loadingMore) return;
    _loadingMore = true;
    notifyListeners();
    final result = await _service.search(_query(current.products.length));
    if (result case Ok(:final value)) {
      _results = SearchResults(
        total: value.total,
        products: [...current.products, ...value.products],
        stores: current.stores,
        fuzzy: current.fuzzy,
      );
    }
    _loadingMore = false;
    notifyListeners();
  }

  void selectTab(SearchTab value) {
    tab = value;
    notifyListeners();
  }

  Future<void> applyFilters(SearchFilters value) async {
    if (!value.priceValid) return;
    filters = value;
    notifyListeners();
    await submit();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _suggestTimer?.cancel();
    super.dispose();
  }
}
