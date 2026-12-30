import 'package:dym_client/features/creator/creator_service.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:stacked/stacked.dart';

/// Erreurs du studio.
enum CreatorError { name, media, offline, generic }

CreatorError creatorErrorOf(Failure f) => switch (f) {
  NetworkFailure() => CreatorError.offline,
  ValidationFailure(message: 'invalid_name') => CreatorError.name,
  ValidationFailure(message: 'invalid_media') => CreatorError.media,
  _ => CreatorError.generic,
};

String creatorErrorLabel(DymLocalizations l10n, CreatorError e) => switch (e) {
  CreatorError.name => l10n.creatorErrorName,
  CreatorError.media => l10n.creatorErrorMedia,
  CreatorError.offline => l10n.errorOffline,
  CreatorError.generic => l10n.errorGeneric,
};

class CreatorStudioViewModel extends BaseViewModel {
  new({required this.service});

  final CreatorService service;
  CreatorProfile? profile;
  List<ContentItem> posts = const [];

  /// Gains d'affiliation ; null : non chargés (section masquée).
  CreatorCommissions? commissions;
  CountryConfig? _config;
  bool ready = false;
  Failure? failure;
  CreatorError? problem;
  bool acting = false;

  Future<void> load() async {
    failure = null;
    setBusy(true);
    switch (await service.profile()) {
      case Ok(:final value):
        profile = value;
        if (value != null) {
          posts = (await service.mine()).valueOrNull ?? const [];
          _config ??= (await service.countryConfig()).valueOrNull;
          commissions = (await service.commissions()).valueOrNull;
        }
        ready = true;
      case Err(failure: final f):
        failure = f;
    }
    setBusy(false);
  }

  Future<bool> become(String name, String bio) async {
    if (acting) return false;
    acting = true;
    problem = null;
    notifyListeners();
    final result = await service.become(
      name,
      bio: bio.trim().isEmpty ? null : bio,
    );
    acting = false;
    switch (result) {
      case Ok(:final value):
        profile = value;
      case Err(failure: final f):
        problem = creatorErrorOf(f);
    }
    notifyListeners();
    return result.isOk;
  }

  String money(int minor) => _config?.money(minor).format() ?? '';

  /// Miniature choisie (spec 103) : 0 = image par défaut.
  Future<void> chooseCover(ContentItem content, int frame) async {
    final result = await service.setCover(
      content.id,
      frame == 0 ? null : frame,
    );
    if (result case Ok(:final value)) {
      ContentItem merge(ContentItem c) => c.id != value.id
          ? c
          : c.copyWith(
              coverFrame: value.coverFrame,
              clearCover: value.coverFrame == null,
            );
      posts = posts.map(merge).toList();
      notifyListeners();
    }
  }

  bool savingHandle = false;

  /// Compte TikTok déclaré ; vide : retiré.
  Future<void> saveHandle(String handle) async {
    if (savingHandle) return;
    savingHandle = true;
    problem = null;
    notifyListeners();
    switch (await service.setTikTokHandle(handle)) {
      case Ok(:final value):
        profile = value;
      case Err(failure: final f):
        problem = creatorErrorOf(f);
    }
    savingHandle = false;
    notifyListeners();
  }

  Future<Uri?> share(ContentItem post) async =>
      (await service.shareLink(post)).valueOrNull;

  Future<void> archive(ContentItem post) async {
    if (await service.archive(post.id) case Ok()) {
      posts = [
        for (final p in posts)
          if (p.id != post.id) p,
      ];
      notifyListeners();
    }
  }
}
