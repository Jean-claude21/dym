import 'dart:async';
import 'dart:typed_data';

import 'package:dym_core/dym_core.dart';
import 'package:dym_data/dym_data.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:flutter/material.dart';

/// Média choisi avant publication.
typedef ContentMedia = ({Uint8List bytes, String contentType, bool isVideo});

/// Contenus de la vendeuse (spec 020) : publier une story 24 h ou une vidéo
/// avec produits tagués (75), suivre ses statistiques, archiver, supprimer.
abstract interface class VendorContentService {
  /// Flag `shoppable_content` du pays de la boutique.
  Future<bool> enabled();

  Future<Result<ContentMedia?>> pick({
    required bool video,
    required PhotoSource source,
  });

  /// Produits publiés, à taguer.
  Future<Result<List<Product>>> products();

  Future<Result<ContentItem>> publish({
    required ContentKind kind,
    required ContentMedia media,
    String? caption,
    List<String> productIds = const [],
  });

  /// Statut texte (story écrite, sans média).
  Future<Result<ContentItem>> publishText({
    required String text,
    required String background,
    List<String> productIds = const [],
  });

  Future<Result<List<ContentItem>>> mine();

  Future<Result<void>> archive(String contentId);

  Future<Result<void>> delete(String contentId);

  /// Miniature (spec 103) : image [frame] de la vidéo ; null : par défaut.
  Future<Result<ContentItem>> setCover(String contentId, int? frame);

  /// Pays de la boutique (devise des statistiques).
  Future<Result<CountryConfig>> countryConfig();

  /// Taux versé aux créatrices qui font vendre (spec 039), de la boutique ou
  /// d'un de ses produits.
  Future<Result<AffiliateRate>> affiliateRate({String? productId});

  /// Nouveau taux en points de base ; null : niveau au-dessus (pays pour la
  /// boutique, boutique pour un produit).
  Future<Result<AffiliateRate>> setAffiliateRate(
    int? rateBps, {
    String? productId,
  });

  ImageProvider photo(String objectKey);

  /// Aperçu d'une photo choisie, avant envoi.
  ImageProvider mediaPreview(ContentMedia media);
}

/// Implémentation Neon.
class NeonVendorContentService implements VendorContentService {
  new({
    required this._repository,
    required this._photos,
    required this._videos,
    required this._products,
    required this._config,
    required this._photo,
  });

  final ContentRepository _repository;
  final PhotoPicker _photos;
  final VideoPicker _videos;
  final Future<Result<List<Product>>> Function() _products;
  final Future<Result<CountryConfig>> Function() _config;
  final ImageProvider Function(String key) _photo;

  @override
  Future<bool> enabled() async =>
      (await _config()).valueOrNull?.isEnabled('shoppable_content') ?? false;

  @override
  Future<Result<ContentMedia?>> pick({
    required bool video,
    required PhotoSource source,
  }) async {
    if (video) {
      return (await _videos.pick(source)).map(
        (v) => v == null
            ? null
            : (bytes: v.bytes, contentType: v.contentType, isVideo: true),
      );
    }
    return (await _photos.pick(source)).map(
      (p) => p == null
          ? null
          : (bytes: p.bytes, contentType: p.contentType, isVideo: false),
    );
  }

  @override
  Future<Result<List<Product>>> products() async => (await _products()).map(
    (all) => [
      for (final p in all)
        if (p.status == ProductStatus.published) p,
    ],
  );

  @override
  Future<Result<ContentItem>> publish({
    required ContentKind kind,
    required ContentMedia media,
    String? caption,
    List<String> productIds = const [],
  }) async {
    final upload = await _repository.upload(
      media.bytes,
      contentType: media.contentType,
    );
    switch (upload) {
      case Err(:final failure):
        return Err(failure);
      case Ok(value: final u):
        return await _repository.publish(
          upload: u,
          kind: kind,
          caption: caption,
          productIds: productIds,
        );
    }
  }

  @override
  Future<Result<ContentItem>> publishText({
    required String text,
    required String background,
    List<String> productIds = const [],
  }) => _repository.publishText(
    id: Uuid.v4(),
    text: text,
    background: background,
    productIds: productIds,
  );

  @override
  Future<Result<List<ContentItem>>> mine() => _repository.mine();

  @override
  Future<Result<void>> archive(String contentId) =>
      _repository.archive(contentId);

  @override
  Future<Result<void>> delete(String contentId) =>
      _repository.delete(contentId);

  @override
  Future<Result<ContentItem>> setCover(String contentId, int? frame) =>
      _repository.setCover(contentId, frame);

  @override
  Future<Result<CountryConfig>> countryConfig() => _config();

  @override
  Future<Result<AffiliateRate>> affiliateRate({String? productId}) =>
      _repository.affiliateRate(productId: productId);

  @override
  Future<Result<AffiliateRate>> setAffiliateRate(
    int? rateBps, {
    String? productId,
  }) => _repository.setAffiliateRate(rateBps, productId: productId);

  @override
  ImageProvider photo(String objectKey) => _photo(objectKey);

  @override
  ImageProvider mediaPreview(ContentMedia media) => MemoryImage(media.bytes);
}
