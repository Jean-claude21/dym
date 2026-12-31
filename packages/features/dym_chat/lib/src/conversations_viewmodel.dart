part of 'chat_viewmodels.dart';

/// Conversations (écran 61 ; « Mes messages » côté cliente), relues toutes
/// les [refreshEvery] ; la liste déjà chargée reste affichée hors ligne.
class ConversationsViewModel extends BaseViewModel {
  new({required this.service, this.refreshEvery = const Duration(seconds: 60)});

  final ChatService service;

  /// Relecture en filet ; le temps réel (spec 067) prévient d'abord.
  final Duration? refreshEvery;

  /// Au-delà, un champ de recherche apparaît (spec 070).
  static const searchFrom = 6;

  List<Conversation>? _conversations;
  Failure? _failure;
  Timer? _timer;
  StreamSubscription<LiveSignal>? _live;
  String _query = '';

  List<Conversation> get conversations => _conversations ?? const [];

  /// Filtre de la liste (spec 111).
  ConversationFilter filter = ConversationFilter.all;

  void setFilter(ConversationFilter value) {
    filter = value;
    notifyListeners();
  }

  /// Fils de commande proposés en filtre (au moins un dans la liste).
  bool get hasOrderThreads => conversations.any((c) => c.isOrderThread);

  /// Groupes (spec 112) : filtre dès qu'il y en a un.
  bool get hasGroups => conversations.any((c) => c.isGroup);

  /// Seule une cliente crée un groupe famille.
  bool get canCreateGroups => service.role == ChatRole.client;

  /// Crée un groupe famille ; son identifiant (nul : échec).
  Future<String?> createFamilyGroup(String title) async {
    final result = await service.createFamilyGroup(title);
    switch (result) {
      case Ok(:final value):
        await load();
        return value.id;
      case Err(:final failure):
        _failure = failure;
        notifyListeners();
        return null;
    }
  }

  bool _delivered = false;
  Failure? get failure => _failure;
  bool get ready => _conversations != null;
  bool get offline => _failure is NetworkFailure;
  int get unread => conversations.fold(0, (sum, c) => sum + c.unread);
  bool get searchable => conversations.length >= searchFrom;
  String get query => _query;

  /// Conversations filtrées (nom, non lues, commandes) ; les fils d'une
  /// commande en cours restent en tête.
  List<Conversation> get shown {
    final q = _query.trim().toLowerCase();
    final list = [
      for (final c in conversations)
        if ((q.isEmpty || c.title(service.role).toLowerCase().contains(q)) &&
            switch (filter) {
              ConversationFilter.all => true,
              ConversationFilter.unread => c.unread > 0,
              ConversationFilter.orders => c.isOrderThread,
              ConversationFilter.groups => c.isGroup,
            })
          c,
    ];
    final pinned = [
      for (final c in list)
        if (c.isOrderThread && !c.closed) c,
    ];
    return [...pinned, ...list.where((c) => !pinned.contains(c))];
  }

  /// Fil d'une commande en cours : épinglé en tête.
  bool pinned(Conversation c) => c.isOrderThread && !c.closed;

  void setQuery(String value) {
    _query = value;
    notifyListeners();
  }

  Future<void> load() async {
    if (_conversations == null) setBusy(true);
    final result = await service.conversations();
    switch (result) {
      case Ok(:final value):
        _conversations = value;
        _failure = null;
        // App ouverte : les messages reçus passent « reçus » chez l'autre.
        if (!_delivered) {
          _delivered = true;
          unawaited(service.markDelivered());
        }
      case Err(:final failure):
        _failure = failure;
    }
    setBusy(false);
    final every = refreshEvery;
    if (every != null) {
      _timer ??= activeTimer(every, () => unawaited(load()));
      _live ??= watchLive(
        service.live,
        when: (s) => s.kind == 'message',
        reload: () => unawaited(load()),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_live?.cancel());
    super.dispose();
  }
}

/// Filtres de la liste des conversations (spec 111).
enum ConversationFilter { all, unread, orders, groups }
