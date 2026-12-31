part of 'orders_viewmodels.dart';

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
