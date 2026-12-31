part of 'content_repository.dart';

/// Fils de vidéos et stories des boutiques qui livrent le point donné, sinon
/// le quartier (spec 120).
extension ContentFeeds on ContentRepository {
  Future<Result<List<ContentItem>>> feed({
    String? zoneId,
    double? latitude,
    double? longitude,
    bool following = false,
    DateTime? before,
    String? productId,
  }) async => (await _data.rpc<Object?>(
    'content_feed',
    params: {
      'p_zone': zoneId,
      'p_latitude': latitude,
      'p_longitude': longitude,
      'p_tab': following ? 'following' : 'for_you',
      'p_before': before?.toUtc().toIso8601String(),
      'p_product': productId,
    },
  )).map(ContentRepository._items);

  Future<Result<List<StoryGroup>>> stories({
    String? zoneId,
    double? latitude,
    double? longitude,
  }) async =>
      (await _data.rpc<Object?>(
        'content_stories',
        params: {
          'p_zone': zoneId,
          'p_latitude': latitude,
          'p_longitude': longitude,
        },
      )).map(
        (json) => [
          for (final g in json! as List)
            StoryGroup.fromJson(g as Map<String, dynamic>),
        ],
      );

  /// Fil classé par la base (spec 037) : onglet, catégorie, décalage ;
  /// [near] : boutiques qui livrent ici, par date (spec 101).
  Future<Result<List<ContentItem>>> rankedFeed({
    String? zoneId,
    double? latitude,
    double? longitude,
    bool following = false,
    bool near = false,
    String? category,
    int offset = 0,
  }) async => (await _data.rpc<Object?>(
    'content_feed_ranked',
    params: {
      'p_zone': zoneId,
      'p_latitude': latitude,
      'p_longitude': longitude,
      'p_tab': near ? 'near' : (following ? 'following' : 'for_you'),
      'p_category': category,
      'p_offset': offset,
    },
  )).map(ContentRepository._items);
}
