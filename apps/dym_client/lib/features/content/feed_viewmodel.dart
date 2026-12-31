part of 'feed_view.dart';

/// Lecteur d'un média vidéo ; remplaçable (tests, galerie).
typedef VideoBuilder = Widget Function(
  BuildContext context,
  Uri url, {
  required bool active,
});

/// Fil de vidéos shoppables (écran 74) : « Pour toi » (quartier) ou
/// « Boutiques suivies » ; produits tagués ajoutés au panier en un tap.
class FeedViewModel extends BaseViewModel {
  new({required this.service, this.productId});

  final ContentService service;

  /// Vidéos d'un produit (depuis sa fiche, C-CAT-12).
  final String? productId;

  bool following = false;

  /// « Près de moi » : boutiques qui livrent ici (spec 101).
  bool near = false;

  /// Catégorie filtrée (spec 037) ; nulle : toutes.
  String? category;
  List<ContentCategory> categories = const [];

  /// Vue en grille (spec 037) ; sinon plein écran.
  bool grid = false;

  /// Change à chaque retour au plein écran (page initiale).
  int pageEpoch = 0;
  List<ContentItem>? items;
  Failure? failure;
  CountryConfig? config;
  int index = 0;

  /// Produit tout juste ajouté, ou nombre d'articles de la recette
  /// (message « ajouté au panier · Voir », effacé après quelques secondes).
  String? added;
  int addedCount = 0;
  Timer? _addedTimer;
  bool _loadingMore = false;
  bool _ended = false;

  Future<void> load() async {
    failure = null;
    items = null;
    _ended = false;
    notifyListeners();
    config ??= (await service.countryConfig()).valueOrNull;
    if (categories.isEmpty && productId == null) {
      categories = (await service.categories()).valueOrNull ?? const [];
    }
    switch (await service.feed(
      following: following,
      near: near,
      productId: productId,
      category: category,
    )) {
      case Ok(:final value):
        items = value;
        index = 0;
        if (value.isNotEmpty) service.viewed(value.first);
      case Err(failure: final f):
        failure = f;
    }
    notifyListeners();
  }

  Future<void> selectTab({required bool following, bool near = false}) async {
    if (this.following == following && this.near == near) return;
    this.following = following;
    this.near = near;
    await load();
  }

  /// « Mes recettes » (spec 101) : ajout ou retrait, compte relu en base.
  Future<void> toggleSave(ContentItem content) async {
    final on = !content.saved;
    _replace(content.copyWith(saved: on));
    if (await service.toggleSave(content, on: on) case Ok(:final value)) {
      // Seuls les champs du geste : le reste (commentaires…) vient du fil.
      _replace(
        content.copyWith(saved: value.saved, saveCount: value.saveCount),
      );
    }
  }

  /// « J'ai fait la recette » (spec 101).
  Future<void> markCooked(ContentItem content, {String? note}) async {
    if (await service.cooked(content, note: note) case Ok(:final value)) {
      _replace(
        content.copyWith(cooked: value.cooked, cookCount: value.cookCount),
      );
    }
  }

  Future<void> selectCategory(String? slug) async {
    if (category == slug) return;
    category = slug;
    await load();
  }

  void toggleGrid() {
    grid = !grid;
    if (!grid) pageEpoch++;
    notifyListeners();
  }

  /// Vignette touchée : retour au plein écran sur ce contenu.
  void openFromGrid(int i) {
    index = i;
    grid = false;
    pageEpoch++;
    notifyListeners();
  }

  /// S'abonner à l'autrice ou à la boutique ; tous ses contenus suivent.
  /// Lien de partage ; null : partage impossible (l'écran le dit).
  Future<Uri?> share(ContentItem content) async =>
      (await service.shareLink(content)).valueOrNull;

  Future<void> toggleFollow(ContentItem content) async {
    final on = !content.followed;
    final owner = content.author?.id ?? content.store?.id;
    if (await service.follow(content, on: on) case Ok(:final value)) {
      items = [
        for (final c in items ?? const <ContentItem>[])
          if ((c.author?.id ?? c.store?.id) == owner)
            c.copyWith(followed: value)
          else
            c,
      ];
      notifyListeners();
    }
  }

  void commentsChanged(ContentItem content, int count) =>
      _replace(content.copyWith(commentCount: count));

  Future<void> onPage(int i) async {
    final list = items;
    if (list == null || i >= list.length) return;
    index = i;
    service.viewed(list[i]);
    notifyListeners();
    if (i >= list.length - 2 && !_loadingMore && !_ended) {
      _loadingMore = true;
      final more = await service.feed(
        following: following,
        near: near,
        before: productId == null ? null : list.last.createdAt,
        productId: productId,
        category: category,
        offset: list.length,
      );
      if (more case Ok(:final value)) {
        if (value.isEmpty) _ended = true;
        items = [...list, ...value];
      }
      _loadingMore = false;
      notifyListeners();
    }
  }

  Future<void> toggleLike(ContentItem content) async {
    final liked = !content.liked;
    _replace(
      content.copyWith(
        liked: liked,
        likeCount: content.likeCount + (liked ? 1 : -1),
      ),
    );
    if (await service.like(content, like: liked) case Ok(:final value)) {
      _replace(content.copyWith(liked: liked, likeCount: value));
    }
  }

  Future<bool> add(ContentItem content, CatalogItem product) async {
    final result = await service.addToCart(content, product);
    if (result.isOk) _showAdded(name: product.name);
    return result.isOk;
  }

  /// Articles de la recette ajoutés (feuille « pour N »).
  void recipeAdded(int count) {
    if (count > 0) _showAdded(count: count);
  }

  void _showAdded({String? name, int count = 0}) {
    added = name;
    addedCount = count;
    _addedTimer?.cancel();
    _addedTimer = Timer(const Duration(seconds: 4), () {
      added = null;
      addedCount = 0;
      notifyListeners();
    });
    notifyListeners();
  }

  @override
  void dispose() {
    _addedTimer?.cancel();
    super.dispose();
  }

  Future<void> report(ContentItem content, ReportReason reason) =>
      service.report(ReportTarget.content, content.id, reason);

  void _replace(ContentItem content) {
    items = [
      for (final c in items ?? const <ContentItem>[])
        if (c.id == content.id) content else c,
    ];
    notifyListeners();
  }
}
