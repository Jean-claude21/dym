part of 'content_service.dart';

/// Contenus en mémoire (tests, galerie).
class MemoryContentService implements ContentService {
  new({
    required this.discovery,
    this.contents = const [],
    this.groups = const [],
    this.isEnabled = true,
    this.failure,
    this.recipe,
  });

  final DiscoveryService discovery;
  final List<ContentItem> contents;
  final List<StoryGroup> groups;
  final bool isEnabled;
  final Failure? failure;

  /// Panier de recette selon les portions (tests, galerie).
  final CopilotProposal Function(int? servings)? recipe;
  final gestures = <String>[];

  @override
  Future<bool> enabled() async => isEnabled;

  @override
  Future<Result<List<ContentItem>>> feed({
    bool following = false,
    bool near = false,
    DateTime? before,
    String? productId,
    String? category,
    int offset = 0,
  }) async {
    if (failure case final f?) return Err(f);
    return Ok(
      [
        for (final c in contents)
          if ((!following || c.followed) &&
              (category == null || c.category?.slug == category) &&
              (productId == null || c.products.any((p) => p.id == productId)))
            c,
      ].skip(before == null ? offset : contents.length).toList(),
    );
  }

  /// Catégories de démonstration.
  List<ContentCategory> contentCategories = const [];
  final followed = <String>[];
  final commentsById = <String, List<ContentComment>>{};

  @override
  Future<Result<List<ContentCategory>>> categories() async =>
      Ok(contentCategories);

  @override
  Future<Result<bool>> follow(ContentItem content, {required bool on}) async {
    final id = content.author?.id ?? content.store?.id ?? '';
    on ? followed.add(id) : followed.remove(id);
    return Ok(on);
  }

  @override
  Future<Result<List<ContentComment>>> comments(ContentItem content) async =>
      Ok(commentsById[content.id] ?? const []);

  @override
  Future<Result<List<ContentComment>>> addComment(
    ContentItem content,
    String body, {
    required String idempotencyKey,
  }) async {
    final list = commentsById.putIfAbsent(content.id, () => []);
    if (!list.any((c) => c.id == idempotencyKey)) {
      list.insert(
        0,
        ContentComment(
          id: idempotencyKey,
          body: body.trim(),
          authorName: 'Awa',
          createdAt: DateTime.utc(2026, 11, 10),
          mine: true,
        ),
      );
    }
    return Ok(List.of(list));
  }

  @override
  Future<Result<CopilotProposal>> recipeBasket(
    ContentItem content, {
    int? servings,
  }) async {
    gestures.add('${content.id}:basket:${servings ?? '-'}');
    return Ok(recipe?.call(servings) ?? const CopilotProposal());
  }

  @override
  Future<Result<void>> deleteComment(String commentId) async {
    for (final list in commentsById.values) {
      list.removeWhere((c) => c.id == commentId);
    }
    return const Ok(null);
  }

  @override
  Future<Result<List<StoryGroup>>> stories() async => Ok(groups);

  @override
  Future<Result<int>> productVideoCount(String productId) async => Ok(
    contents.where((c) => c.products.any((p) => p.id == productId)).length,
  );

  @override
  void viewed(ContentItem content) => gestures.add('${content.id}:view');

  @override
  void watched(
    ContentItem content, {
    required int ms,
    required bool completed,
  }) => gestures.add('${content.id}:watch:$ms:$completed');

  @override
  Future<Result<void>> addToCart(
    ContentItem content,
    CatalogItem product,
  ) async {
    gestures.add('${content.id}:add:${product.id}');
    return const Ok(null);
  }

  @override
  void recipeAdded(ContentItem content, String variantId) =>
      gestures.add('${content.id}:recipe:$variantId');

  @override
  Future<Result<Uri>> shareLink(ContentItem content) async {
    gestures.add('${content.id}:share');
    return Ok(Uri.parse('https://dym.test/s/${content.id}'));
  }

  @override
  Future<Result<ContentItem>> openShare(String code) async {
    final found = contents.where((c) => c.id == code).firstOrNull;
    return found == null ? const Err(NotFoundFailure('lien')) : Ok(found);
  }

  @override
  Future<void> openSource(ContentItem content) async =>
      gestures.add('${content.id}:source');

  @override
  Future<Result<int>> like(ContentItem content, {required bool like}) async {
    gestures.add('${content.id}:${like ? 'like' : 'unlike'}');
    return Ok(content.likeCount + (like ? 1 : -1));
  }

  @override
  Future<Result<void>> report(
    ReportTarget target,
    String targetId,
    ReportReason reason,
  ) async {
    gestures.add('$targetId:report:${reason.name}');
    return const Ok(null);
  }

  @override
  Future<Result<CountryConfig>> countryConfig() => discovery.countryConfig();

  @override
  Uri mediaUrl(String objectKey) => Uri.parse('https://media.test/$objectKey');

  @override
  ImageProvider photo(String objectKey) => discovery.photo(objectKey);

  /// Recettes enregistrées et faites (spec 101).
  final savedIds = <String>{};
  final cookedIds = <String>{};

  @override
  Future<Result<ContentProfile?>> profile(String kind, String id) async => Ok(
    ContentProfile(
      kind: kind,
      id: id,
      name: kind == 'creator' ? 'Awa cuisine' : 'Étal',
      followers: 3,
      contents: [
        for (final c in contents)
          if (c.author?.id == id || c.store?.id == id) c,
      ],
    ),
  );

  @override
  Future<Result<ContentItem>> toggleSave(
    ContentItem content, {
    required bool on,
  }) async {
    on ? savedIds.add(content.id) : savedIds.remove(content.id);
    return Ok(
      content.copyWith(saved: on, saveCount: content.saveCount + (on ? 1 : -1)),
    );
  }

  @override
  Future<Result<List<ContentItem>>> saved() async => Ok([
    for (final c in contents)
      if (savedIds.contains(c.id)) c.copyWith(saved: true),
  ]);

  @override
  Future<Result<ContentItem>> cooked(
    ContentItem content, {
    String? note,
  }) async {
    cookedIds.add(content.id);
    return Ok(content.copyWith(cooked: true, cookCount: content.cookCount + 1));
  }
}
