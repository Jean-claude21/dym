import 'package:dym_core/dym_core.dart';
import 'package:dym_models/src/discovery/discovery_models.dart';
import 'package:dym_models/src/json.dart';
import 'package:dym_models/src/search/shopping_models.dart';
import 'package:meta/meta.dart';

part 'content_moderation.dart';
part 'content_people.dart';

/// Story 24 h, vidéo shoppable (spec 020) ou post de créatrice (spec 036).
enum ContentKind {
  story,
  video,
  post;

  static ContentKind fromCode(String? code) => switch (code) {
    'story' => story,
    'post' => post,
    _ => video,
  };
}

/// Catégorie d'un contenu (référentiel).
@immutable
class ContentCategory {
  const new({required this.id, required this.slug, required this.label});

  factory fromJson(Map<String, dynamic> json) => ContentCategory(
    id: json['id'] as String,
    slug: json['slug'] as String,
    label: LocalizedText.fromJson(json['label']),
  );

  final String id;
  final String slug;
  final LocalizedText label;
}

/// Boutique d'un contenu.
@immutable
class ContentStore {
  const new({
    required this.id,
    required this.name,
    this.origin,
    this.coverKey,
    this.portraitKey,
  });

  factory fromJson(Map<String, dynamic> json) => ContentStore(
    id: json['id'] as String,
    name: json['name'] as String,
    origin: json['origin'] as String?,
    coverKey: json['cover_key'] as String?,
    portraitKey: json['portrait_key'] as String?,
  );

  final String id;
  final String name;
  final String? origin;
  final String? coverKey;

  /// Portrait de la vendeuse (spec 113).
  final String? portraitKey;
}

/// Contenu publié, avec ses produits tagués et ses statistiques (vendeuse).
@immutable
class ContentItem {
  const new({
    required this.id,
    required this.kind,
    required this.mediaKey,
    required this.isVideo,
    required this.createdAt,
    this.store,
    this.author,
    this.category,
    this.isText = false,
    this.background,
    this.caption,
    this.status = 'published',
    this.expiresAt,
    this.likeCount = 0,
    this.liked = false,
    this.products = const [],
    this.viewCount = 0,
    this.clickCount = 0,
    this.reportCount = 0,
    this.commentCount = 0,
    this.followed = false,
    this.ingredients = const [],
    this.sourceUrl,
    this.saved = false,
    this.saveCount = 0,
    this.cooked = false,
    this.cookCount = 0,
    this.streamUrl,
    this.coverFrame,
    this.streamThumbCount = 0,
    this.stats,
  });

  factory fromJson(Map<String, dynamic> json) => ContentItem(
    id: json['id'] as String,
    kind: ContentKind.fromCode(json['kind'] as String?),
    mediaKey: json['media_key'] as String?,
    isVideo: json['media_type'] == 'video',
    isText: json['media_type'] == 'text',
    background: json['background'] as String?,
    caption: json['caption'] as String?,
    status: json['status'] as String? ?? 'published',
    createdAt: DateTime.parse(json['created_at'] as String),
    expiresAt: json['expires_at'] == null
        ? null
        : DateTime.parse(json['expires_at'] as String),
    store: switch (json['store']) {
      final Map<String, dynamic> s => ContentStore.fromJson(s),
      _ => null,
    },
    author: switch (json['author']) {
      final Map<String, dynamic> a => ContentAuthor.fromJson(a),
      _ => null,
    },
    category: switch (json['category']) {
      final Map<String, dynamic> c => ContentCategory.fromJson(c),
      _ => null,
    },
    likeCount: (json['like_count'] as num?)?.toInt() ?? 0,
    liked: json['liked'] as bool? ?? false,
    products: [
      for (final p in json['products'] as List? ?? const [])
        if (p != null) CatalogItem.fromJson(p as Map<String, dynamic>),
    ],
    viewCount: (json['view_count'] as num?)?.toInt() ?? 0,
    clickCount: (json['click_count'] as num?)?.toInt() ?? 0,
    reportCount: (json['report_count'] as num?)?.toInt() ?? 0,
    commentCount: (json['comment_count'] as num?)?.toInt() ?? 0,
    followed: json['followed'] as bool? ?? false,
    ingredients: [
      for (final i in json['ingredients'] as List? ?? const [])
        ShoppingItem.fromJson((i as Map).cast<String, dynamic>()),
    ],
    sourceUrl: json['source_url'] as String?,
    saved: json['saved'] as bool? ?? false,
    saveCount: (json['save_count'] as num?)?.toInt() ?? 0,
    cooked: json['cooked'] as bool? ?? false,
    cookCount: (json['cook_count'] as num?)?.toInt() ?? 0,
    streamUrl: json['stream_url'] as String?,
    coverFrame: (json['cover_frame'] as num?)?.toInt(),
    streamThumbCount: (json['stream_thumb_count'] as num?)?.toInt() ?? 0,
    stats: switch (json['stats']) {
      final Map<String, dynamic> m => ContentStats.fromJson(m),
      _ => null,
    },
  );

  /// Image de la vidéo choisie comme miniature (spec 103) ; null : par défaut.
  final int? coverFrame;

  /// Images de la vidéo proposées pour la miniature (spec 103).
  final int streamThumbCount;

  /// Statistiques pour la propriétaire (« Mes vidéos », spec 103).
  final ContentStats? stats;

  /// Dossier de la vidéo adaptative (`…/<id>/`), une fois convertie.
  String? get _streamBase {
    final url = streamUrl;
    if (url == null || !url.endsWith('/playlist.m3u8')) return null;
    return url.substring(0, url.length - 'playlist.m3u8'.length);
  }

  /// Miniature de la vidéo convertie : image choisie, sinon par défaut.
  String? get posterUrl => switch (_streamBase) {
    final base? =>
      coverFrame == null
          ? '${base}thumbnail.jpg'
          : '${base}thumbnail_$coverFrame.jpg',
    null => null,
  };

  /// Images proposées pour la miniature (1..n).
  List<String> get frameUrls => switch (_streamBase) {
    final base? => [
      for (var i = 1; i <= streamThumbCount; i++) '${base}thumbnail_$i.jpg',
    ],
    null => const [],
  };

  /// Aperçu animé de quelques secondes.
  String? get previewUrl => switch (_streamBase) {
    final base? => '${base}preview.webp',
    null => null,
  };

  /// Version légère (MP4 240p) pour l'économie de données.
  String? get lightVideoUrl => switch (_streamBase) {
    final base? => '${base}play_240p.mp4',
    null => null,
  };

  /// « Mes recettes » (spec 101).
  final bool saved;
  final int saveCount;

  /// « J'ai fait la recette » (spec 101).
  final bool cooked;
  final int cookCount;

  /// Lecture adaptative HLS, une fois la vidéo convertie (spec 101).
  final String? streamUrl;

  final String id;
  final ContentKind kind;

  /// Nul pour un statut texte.
  final String? mediaKey;
  final bool isVideo;

  /// Statut texte : [caption] sur un fond [background] (#rrggbb).
  final bool isText;
  final String? background;
  final String? caption;
  final String status;
  final DateTime createdAt;
  final DateTime? expiresAt;

  /// Boutique (contenus de vendeuse) ; nulle pour un post de créatrice.
  final ContentStore? store;

  /// Autrice (post de créatrice, spec 036).
  final ContentAuthor? author;
  final ContentCategory? category;
  final int likeCount;
  final bool liked;
  final List<CatalogItem> products;
  final int viewCount;
  final int clickCount;
  final int reportCount;

  /// Commentaires publiés (spec 037).
  final int commentCount;

  /// La personne suit l'autrice ou la boutique (spec 037).
  final bool followed;

  /// Ingrédients génériques d'une recette (spec 038).
  final List<ShoppingItem> ingredients;

  /// Vidéo d'origine sur TikTok (spec 040) ; null : créée sur DYM.
  final String? sourceUrl;

  /// « Tout pour la faire » possible.
  bool get hasRecipe => ingredients.isNotEmpty || products.isNotEmpty;

  ContentItem copyWith({
    int? likeCount,
    bool? liked,
    String? status,
    int? commentCount,
    bool? followed,
    bool? saved,
    int? saveCount,
    bool? cooked,
    int? cookCount,
    int? coverFrame,
    bool clearCover = false,
  }) => ContentItem(
    id: id,
    kind: kind,
    mediaKey: mediaKey,
    isVideo: isVideo,
    isText: isText,
    background: background,
    caption: caption,
    status: status ?? this.status,
    createdAt: createdAt,
    expiresAt: expiresAt,
    store: store,
    author: author,
    category: category,
    likeCount: likeCount ?? this.likeCount,
    liked: liked ?? this.liked,
    products: products,
    viewCount: viewCount,
    clickCount: clickCount,
    reportCount: reportCount,
    commentCount: commentCount ?? this.commentCount,
    followed: followed ?? this.followed,
    ingredients: ingredients,
    sourceUrl: sourceUrl,
    saved: saved ?? this.saved,
    saveCount: saveCount ?? this.saveCount,
    cooked: cooked ?? this.cooked,
    cookCount: cookCount ?? this.cookCount,
    streamUrl: streamUrl,
    coverFrame: clearCover ? null : coverFrame ?? this.coverFrame,
    streamThumbCount: streamThumbCount,
    stats: stats,
  );
}

/// Commentaire d'un contenu (spec 037).
@immutable
class ContentComment {
  const new({
    required this.id,
    required this.body,
    required this.authorName,
    required this.createdAt,
    this.mine = false,
  });

  factory fromJson(Map<String, dynamic> json) => ContentComment(
    id: json['id'] as String,
    body: json['body'] as String,
    authorName: json['author_name'] as String? ?? '?',
    createdAt: DateTime.parse(json['created_at'] as String),
    mine: json['mine'] as bool? ?? false,
  );

  final String id;
  final String body;
  final String authorName;
  final DateTime createdAt;
  final bool mine;
}

/// Stories d'une boutique (rangée de l'accueil, C-HOME-07).
@immutable
class StoryGroup {
  const new({required this.store, this.stories = const []});

  factory fromJson(Map<String, dynamic> json) => StoryGroup(
    store: ContentStore.fromJson(json['store'] as Map<String, dynamic>),
    stories: [
      for (final s in json['stories'] as List? ?? const [])
        ContentItem.fromJson(s as Map<String, dynamic>),
    ],
  );

  final ContentStore store;
  final List<ContentItem> stories;
}
