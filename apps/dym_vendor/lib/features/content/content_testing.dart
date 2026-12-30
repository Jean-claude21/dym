import 'dart:async';
import 'dart:typed_data';

import 'package:dym_core/dym_core.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_vendor/features/content/content_service.dart';
import 'package:flutter/material.dart';

/// Contenus en mémoire (tests, galerie).
class MemoryVendorContentService implements VendorContentService {
  new({
    this.isEnabled = true,
    this.catalog = const [],
    List<ContentItem>? contents,
    this.media,
    this.photoResolver,
  }) : _contents = contents ?? [];

  final bool isEnabled;
  final List<Product> catalog;
  final List<ContentItem> _contents;
  final ContentMedia? media;
  final ImageProvider Function(String key)? photoResolver;
  final gestures = <String>[];

  @override
  Future<bool> enabled() async => isEnabled;

  @override
  Future<Result<ContentMedia?>> pick({
    required bool video,
    required PhotoSource source,
  }) async => Ok(
    media ??
        (
          bytes: Uint8List(0),
          contentType: video ? 'video/mp4' : 'image/jpeg',
          isVideo: video,
        ),
  );

  @override
  Future<Result<List<Product>>> products() async => Ok(catalog);

  @override
  Future<Result<ContentItem>> publish({
    required ContentKind kind,
    required ContentMedia media,
    String? caption,
    List<String> productIds = const [],
  }) async {
    gestures.add('publish:${kind.name}:${productIds.join(',')}');
    final item = ContentItem(
      id: 'c${_contents.length + 1}',
      kind: kind,
      mediaKey: 'stores/s/contents/c.jpg',
      isVideo: media.isVideo,
      caption: caption,
      createdAt: DateTime.utc(2026, 10, 5, 9),
      store: const ContentStore(id: 's', name: "Étal d'Akossiwa"),
    );
    _contents.insert(0, item);
    return Ok(item);
  }

  @override
  Future<Result<ContentItem>> publishText({
    required String text,
    required String background,
    List<String> productIds = const [],
  }) async {
    gestures.add('publish:text:$background:${productIds.join(',')}');
    final item = ContentItem(
      id: 'c${_contents.length + 1}',
      kind: ContentKind.story,
      mediaKey: null,
      isVideo: false,
      isText: true,
      background: background,
      caption: text,
      createdAt: DateTime.utc(2026, 10, 5, 9),
      store: const ContentStore(id: 's', name: "Étal d'Akossiwa"),
    );
    _contents.insert(0, item);
    return Ok(item);
  }

  @override
  Future<Result<List<ContentItem>>> mine() async => Ok(List.of(_contents));

  @override
  Future<Result<void>> archive(String contentId) async {
    gestures.add('archive:$contentId');
    final i = _contents.indexWhere((c) => c.id == contentId);
    if (i >= 0) _contents[i] = _contents[i].copyWith(status: 'archived');
    return const Ok(null);
  }

  @override
  Future<Result<void>> delete(String contentId) async {
    gestures.add('delete:$contentId');
    _contents.removeWhere((c) => c.id == contentId);
    return const Ok(null);
  }

  @override
  Future<Result<ContentItem>> setCover(String contentId, int? frame) async {
    gestures.add('cover:$contentId:$frame');
    final i = _contents.indexWhere((c) => c.id == contentId);
    if (i < 0) return const Err(NotFoundFailure('contenu'));
    _contents[i] = _contents[i].copyWith(
      coverFrame: frame,
      clearCover: frame == null,
    );
    return Ok(_contents[i]);
  }

  /// Pays des statistiques ; null : montants non formatés.
  CountryConfig? config;

  @override
  Future<Result<CountryConfig>> countryConfig() async => switch (config) {
    final c? => Ok(c),
    null => const Err(NotFoundFailure('pays')),
  };

  AffiliateRate rate = const AffiliateRate(minRateBps: 300);
  final productRates = <String, int?>{};

  @override
  Future<Result<AffiliateRate>> affiliateRate({String? productId}) async =>
      Ok(_rateOf(productId));

  @override
  Future<Result<AffiliateRate>> setAffiliateRate(
    int? rateBps, {
    String? productId,
  }) async {
    gestures.add('rate:${productId ?? 'store'}:$rateBps');
    if (productId == null) {
      rate = AffiliateRate(minRateBps: rate.minRateBps, rateBps: rateBps);
    } else {
      productRates[productId] = rateBps;
    }
    return Ok(_rateOf(productId));
  }

  AffiliateRate _rateOf(String? productId) => productId == null
      ? rate
      : AffiliateRate(
          minRateBps: rate.minRateBps,
          storeRateBps: rate.rateBps,
          rateBps: productRates[productId],
        );

  @override
  ImageProvider photo(String objectKey) =>
      photoResolver?.call(objectKey) ?? MemoryImage(_pixel);

  @override
  ImageProvider mediaPreview(ContentMedia media) =>
      photoResolver?.call('preview') ??
      MemoryImage(media.bytes.isEmpty ? _pixel : media.bytes);
}

final _pixel = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0, 0xF0,
  0x1F, 0x00, 0x05, 0x00, 0x01, 0xFF, 0x89, 0x99, 0x3D, 0x1D, 0x00, 0x00,
  0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);
