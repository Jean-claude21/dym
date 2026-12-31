part of 'orders_viewmodels.dart';

/// Signaler un problème (écran 49).
class ReportProblemViewModel extends BaseViewModel {
  new({required this.service, required this.orderId, required this.onSent});

  final OrdersService service;
  final String orderId;
  final void Function(Dispute dispute) onSent;

  DisputeReason _reason = DisputeReason.missingItem;
  String description = '';
  bool _submitted = false;
  Failure? _failure;

  /// Photos jointes (3 au plus), déjà envoyées dans le dossier de la commande.
  List<AttachedPhoto> photos = const [];
  bool attaching = false;
  Failure? photoFailure;

  bool get canAttach =>
      service.canAttachPhotos && photos.length < 3 && !attaching;

  Future<void> attach(PhotoSource source) async {
    if (!canAttach) return;
    attaching = true;
    photoFailure = null;
    notifyListeners();
    switch (await service.attachPhoto(orderId, source)) {
      case Ok(value: final photo?):
        photos = [...photos, photo];
      case Ok(value: null):
        break;
      case Err(:final failure):
        photoFailure = failure;
    }
    attaching = false;
    notifyListeners();
  }

  void removePhoto(AttachedPhoto photo) {
    photos = [
      for (final p in photos)
        if (p.key != photo.key) p,
    ];
    notifyListeners();
  }

  DisputeReason get reason => _reason;
  bool get descriptionValid {
    final n = description.trim().length;
    return n >= 3 && n <= 500;
  }

  bool get showErrors => _submitted;
  Failure? get failure => _failure;

  void selectReason(DisputeReason value) {
    _reason = value;
    notifyListeners();
  }

  void setDescription(String value) {
    description = value;
    notifyListeners();
  }

  Future<void> send() async {
    _submitted = true;
    _failure = null;
    notifyListeners();
    if (!descriptionValid) return;
    final result = await runBusyFuture(
      service.openDispute(
        orderId,
        reason: _reason,
        description: description.trim(),
        photoKeys: [for (final p in photos) p.key],
      ),
    );
    switch (result) {
      case Ok(:final value):
        onSent(value);
      case Err(:final failure):
        _failure = failure;
        notifyListeners();
    }
  }
}

/// Mon signalement (écran 50) : fil et réponse ; relu toutes les 20 s.
class DisputeViewModel extends _OrdersLoadingViewModel {
  new({
    required OrdersService service,
    required this.orderId,
    // Pas d'événement en direct pour le fil du litige : relecture rapprochée.
    super.refreshEvery = const Duration(seconds: 20),
  }) : super(service);

  final String orderId;
  Dispute? _dispute;
  bool _sending = false;
  Failure? _sendFailure;

  Dispute? get dispute => _dispute;
  bool get ready => _dispute != null && _config != null && !failed;

  /// Liens signés des photos jointes (lus une fois).
  Map<String, String> photoUrls = const {};
  bool _photosRead = false;
  bool get sending => _sending;
  Failure? get sendFailure => _sendFailure;

  @override
  Future<Failure?> read() async {
    final result = await service.dispute(orderId);
    switch (result) {
      case Ok(value: final d?):
        _dispute = d;
        if (d.photoKeys.isNotEmpty && !_photosRead) {
          _photosRead = true;
          photoUrls = (await service.photoUrls(orderId)).valueOrNull ?? {};
        }
        return null;
      case Ok():
        return const NotFoundFailure('litige');
      case Err(:final failure):
        return failure;
    }
  }

  /// Envoie [body] ; `true` si envoyé (le champ peut être vidé).
  Future<bool> send(String body) async {
    final d = _dispute;
    if (d == null || body.trim().isEmpty || _sending) return false;
    _sending = true;
    _sendFailure = null;
    notifyListeners();
    final result = await service.replyDispute(d.id, body.trim());
    _sending = false;
    switch (result) {
      case Ok(:final value):
        _dispute = value;
        notifyListeners();
        return true;
      case Err(:final failure):
        _sendFailure = failure;
        notifyListeners();
        return false;
    }
  }
}
