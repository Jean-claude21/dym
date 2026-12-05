import 'dart:async';

import 'package:dym_client/features/orders/orders_service.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:stacked/stacked.dart';

/// Base : chargement, échec, hors ligne ; devise du pays ; relecture
/// périodique silencieuse (les gestes de la vendeuse arrivent sans geste).
abstract class _OrdersLoadingViewModel extends BaseViewModel {
  new(this.service, {this.refreshEvery});

  final OrdersService service;

  /// Nul : pas de relecture automatique.
  final Duration? refreshEvery;
  Failure? _failure;
  CountryConfig? _config;
  Timer? _timer;
  StreamSubscription<LiveSignal>? _live;
  bool _offline = false;

  /// Signaux temps réel qui concernent l'écran (spec 067) ; aucun par défaut.
  bool liveWhen(LiveSignal signal) => false;

  Failure? get failure => _failure;
  bool get failed => _failure != null;
  CountryConfig? get config => _config;

  /// Dernière relecture hors ligne (l'écran reste affiché).
  bool get offline => _offline;

  Money? money(int minor) => _config?.money(minor);

  /// Lecture des données ; renvoie l'échec éventuel.
  Future<Failure?> read();

  Future<void> load() async {
    _failure = null;
    setBusy(true);
    final config = await service.countryConfig();
    switch (config) {
      case Err(:final failure):
        _failure = failure;
      case Ok(:final value):
        _config = value;
        _failure = await read();
    }
    setBusy(false);
    final every = refreshEvery;
    if (every != null) {
      _timer ??= Timer.periodic(every, (_) => unawaited(refresh()));
      _live ??= watchLive(
        service.live,
        when: liveWhen,
        reload: () => unawaited(refresh()),
      );
    }
  }

  /// Relecture silencieuse.
  Future<void> refresh() async {
    final failure = await read();
    _offline = failure is NetworkFailure;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_live?.cancel());
    super.dispose();
  }
}

/// Mes commandes (écran 43) : en cours puis terminées.
class MyOrdersViewModel extends _OrdersLoadingViewModel {
  new({
    required OrdersService service,
    super.refreshEvery = const Duration(seconds: 60),
  }) : super(service);

  @override
  bool liveWhen(LiveSignal signal) =>
      signal.kind == 'order_status' || signal.kind == 'notification';

  List<CustomerOrder> _orders = const [];

  bool get ready => _config != null && !failed;
  List<CustomerOrder> get active =>
      _orders.where((o) => o.status.isActive).toList();
  List<CustomerOrder> get done =>
      _orders.where((o) => !o.status.isActive).toList();
  bool get isEmpty => _orders.isEmpty;

  /// Commande remise au panier en ce moment (revue O11).
  String? reordering;

  /// Ce qui n'a pas pu être remis, par commande.
  final reorderNotes = <String, String>{};

  /// `true` : au moins un article remis au panier. [describe] dit ce qui
  /// manque (textes de l'écran).
  Future<bool> reorder(
    CustomerOrder order, {
    required String Function(ReorderResult? result, Failure? failure) describe,
  }) async {
    if (reordering != null) return false;
    reordering = order.id;
    reorderNotes.remove(order.id);
    notifyListeners();
    final result = await service.reorder(order.id);
    reordering = null;
    var ok = false;
    switch (result) {
      case Ok(:final value):
        ok = value.added > 0;
        if (!ok || value.skipped.isNotEmpty) {
          reorderNotes[order.id] = describe(value, null);
        }
      case Err(:final failure):
        reorderNotes[order.id] = describe(null, failure);
    }
    notifyListeners();
    return ok;
  }

  @override
  Future<Failure?> read() async {
    final result = await service.orders();
    if (result case Ok(:final value)) _orders = value;
    return result.failureOrNull;
  }
}

/// Phase d'une commande, dite en clair en tête du suivi (spec 074).
enum TrackPhase { waiting, preparing, ready, onTheWay, delivered, ended }

/// Suivi d'une commande (écran 06, sans carte) : étapes, heure estimée,
/// cash à payer, annulation avant préparation.
class TrackingViewModel extends _OrdersLoadingViewModel {
  new({
    required OrdersService service,
    required this.orderId,
    super.refreshEvery = const Duration(seconds: 60),
  }) : super(service);

  @override
  bool liveWhen(LiveSignal signal) => signal.entityId == orderId;

  final String orderId;
  CustomerOrder? _order;
  Dispute? _dispute;
  Review? _review;
  bool _reordering = false;
  ReorderResult? _reordered;
  Failure? _reorderFailure;
  bool _cancelling = false;
  Failure? _cancelFailure;
  String? _handoverCode;
  LiveTracking? _tracking;
  Timer? _liveTimer;
  bool _sharing = false;

  CustomerOrder? get order => _order;

  /// Suivi en direct (spec 096) : nul hors livraison en cours.
  LiveTracking? get live => _tracking;
  bool get sharing => _sharing;

  /// Carte affichée : livraison en cours et au moins un point connu.
  bool get showMap =>
      (_tracking?.live ?? false) &&
      (_tracking?.store != null || _tracking?.destination != null);

  /// Lit la position du livreur toutes les 15 s tant que la course dure.
  Future<void> _readLive() async {
    final o = _order;
    if (o == null ||
        o.fulfillment != Fulfillment.delivery ||
        !o.status.isActive) {
      _tracking = null;
      _liveTimer?.cancel();
      _liveTimer = null;
      return;
    }
    final first = await service.liveTracking(orderId);
    if (first case Ok(:final value)) _tracking = value;
    if (!first.isOk) return;
    _liveTimer ??= Timer.periodic(const Duration(seconds: 15), (_) async {
      if (await service.liveTracking(orderId) case Ok(:final value)) {
        _tracking = value;
        notifyListeners();
      }
    });
  }

  /// Lien de suivi à partager ; nul si la base l'a refusé.
  Future<Uri?> shareTracking() async {
    if (_sharing) return null;
    _sharing = true;
    notifyListeners();
    final result = await service.shareTracking(orderId);
    _sharing = false;
    notifyListeners();
    return result.valueOrNull;
  }

  @override
  void dispose() {
    _liveTimer?.cancel();
    super.dispose();
  }

  /// Code à donner au livreur DYM à la remise (spec 042).
  String? get handoverCode => _handoverCode;
  Dispute? get dispute => _dispute;

  /// Mon avis sur la commande (nul : pas encore donné).
  Review? get review => _review;
  bool get canReview =>
      _order?.status == OrderStatus.delivered && _review == null;
  bool get reordering => _reordering;
  ReorderResult? get reordered => _reordered;
  Failure? get reorderFailure => _reorderFailure;

  /// Réachat : livrée, refusée ou annulée.
  bool get canReorder => switch (_order?.status) {
    OrderStatus.delivered ||
    OrderStatus.refused ||
    OrderStatus.cancelled => true,
    _ => false,
  };

  /// Remet les articles au panier ; `true` si au moins un a été ajouté.
  Future<bool> reorder() async {
    final o = _order;
    if (o == null || _reordering) return false;
    _reordering = true;
    _reorderFailure = null;
    notifyListeners();
    final result = await service.reorder(o.id);
    _reordering = false;
    switch (result) {
      case Ok(:final value):
        _reordered = value;
      case Err(:final failure):
        _reorderFailure = failure;
    }
    notifyListeners();
    return (_reordered?.added ?? 0) > 0 && result.isOk;
  }

  bool get ready => _order != null && _config != null && !failed;
  bool get cancelling => _cancelling;

  /// Signalement possible : acceptée, en cours, ou livrée depuis 7 jours au
  /// plus, sans litige ouvert (la base décide en dernier).
  bool get canReport {
    final o = _order;
    if (o == null || (_dispute?.isOpen ?? false)) return false;
    if (o.status == OrderStatus.delivered) {
      final at = o.deliveredAt ?? o.reachedAt(OrderStatus.delivered);
      return at == null || clock().difference(at) <= const Duration(days: 7);
    }
    return o.status.isActive && o.status != OrderStatus.pending;
  }

  /// Horloge (tests).
  DateTime Function() clock = DateTime.now;
  Failure? get cancelFailure => _cancelFailure;

  /// Phase en clair.
  TrackPhase get phase => switch (_order?.status) {
    OrderStatus.pending || null => TrackPhase.waiting,
    OrderStatus.accepted || OrderStatus.preparing => TrackPhase.preparing,
    OrderStatus.ready => TrackPhase.ready,
    OrderStatus.outForDelivery => TrackPhase.onTheWay,
    OrderStatus.delivered => TrackPhase.delivered,
    _ => TrackPhase.ended,
  };

  /// Minutes avant l'heure prévue (nul : pas d'heure ou dépassée).
  int? get minutesLeft {
    final eta = _order?.etaAt;
    if (eta == null || !(_order?.status.isActive ?? false)) return null;
    final m = eta.difference(clock()).inMinutes;
    return m > 0 ? m : null;
  }

  /// Avancement de 0 à 1 (barre sous la phase).
  double get progress {
    final o = _order;
    if (o == null) return 0;
    final pickup = o.fulfillment == Fulfillment.pickup;
    return switch (o.status) {
      OrderStatus.pending => 0.08,
      OrderStatus.accepted => 0.25,
      OrderStatus.preparing => 0.4,
      OrderStatus.ready => pickup ? 0.8 : 0.6,
      OrderStatus.outForDelivery => 0.8,
      OrderStatus.delivered => 1,
      _ => 0,
    };
  }

  /// La commande a changé entre la lecture et le geste.
  bool get statusChanged => switch (_cancelFailure) {
    ValidationFailure(message: 'status_changed') => true,
    _ => false,
  };

  @override
  Future<Failure?> read() async {
    final result = await service.order(orderId);
    if (result case Ok(:final value)) _order = value;
    if (await service.dispute(orderId) case Ok(:final value)) _dispute = value;
    _handoverCode =
        _order?.fulfillment == Fulfillment.delivery &&
            (_order?.status.isActive ?? false)
        ? (await service.handoverCode(orderId)).valueOrNull
        : null;
    if (_order?.status == OrderStatus.delivered) {
      if (await service.orderReview(orderId) case Ok(:final value)) {
        _review = value;
      }
    }
    await _readLive();
    return result.failureOrNull;
  }

  Future<void> cancel() async {
    final current = _order;
    if (current == null || _cancelling) return;
    _cancelling = true;
    _cancelFailure = null;
    notifyListeners();
    final result = await service.cancel(current);
    _cancelling = false;
    switch (result) {
      case Ok(:final value):
        _order = value;
      case Err(:final failure):
        _cancelFailure = failure;
        await read();
    }
    notifyListeners();
  }
}

/// Centre de notifications (écran 44).
class NotificationsViewModel extends _OrdersLoadingViewModel {
  new({required OrdersService service, this.clock = DateTime.now})
    : super(service);

  final DateTime Function() clock;
  List<AppNotification> _items = const [];

  List<AppNotification> get items => _items;
  bool get ready => _config != null && !failed;
  bool get hasUnread => _items.any((n) => n.unread);

  @override
  Future<Failure?> read() async {
    final result = await service.notifications();
    if (result case Ok(:final value)) _items = value;
    return result.failureOrNull;
  }

  Future<void> readAll() async {
    await service.markRead();
    await refresh();
  }

  /// Ouvre une notification : elle est lue.
  Future<void> open(AppNotification n) async {
    if (!n.unread) return;
    await service.markRead([n.id]);
    await refresh();
  }
}

/// Réglages des notifications (écran 46).
class NotificationSettingsViewModel extends _OrdersLoadingViewModel {
  new({required OrdersService service}) : super(service);

  List<NotificationPreference> _prefs = const [];
  Failure? _saveFailure;

  List<NotificationPreference> get preferences => _prefs;
  bool get ready => _config != null && !failed;
  Failure? get saveFailure => _saveFailure;

  @override
  Future<Failure?> read() async {
    final result = await service.preferences();
    if (result case Ok(:final value)) _prefs = value;
    return result.failureOrNull;
  }

  Future<void> toggle(NotificationCategory category, {required bool on}) async {
    _saveFailure = null;
    final result = await service.setPreference(category, enabled: on);
    switch (result) {
      case Ok(:final value):
        _prefs = value;
      case Err(:final failure):
        _saveFailure = failure;
    }
    notifyListeners();
  }
}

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
