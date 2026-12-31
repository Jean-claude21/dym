part of 'missions_views.dart';

// ---------------------------------------------------------------- mes courses

class MyRunsViewModel extends BaseViewModel {
  new({required this.service});

  final MissionsService service;

  /// Courses en cours rechargées (commande prête, annulée) ; l'historique
  /// n'en a pas besoin.
  FieldRefresher? _refresher;

  StreamSubscription<LiveSignal>? _live;

  /// Démarre le chargement ; [live] : courses en cours suivies en direct
  /// (spec 067), avec une relecture régulière en filet.
  Future<void> start({required bool live}) {
    if (live) {
      _live ??= watchLive(
        service.live,
        when: (s) => s.kind == 'order_status' || s.kind == 'notification',
        reload: () => unawaited(load()),
      );
      _refresher ??= FieldRefresher(
        load,
        active: () => runs?.any((r) => r.status != 'delivered') ?? false,
        every: const Duration(seconds: 60),
      );
      // Position envoyée toutes les 30 s pendant une course (spec 096).
      _pinger ??= Timer.periodic(const Duration(seconds: 30), (_) {
        if (hasActive) unawaited(service.ping());
      });
    }
    return load();
  }

  Timer? _pinger;

  /// Course en cours (non livrée).
  bool get hasActive => runs?.any((r) => !r.delivered) ?? false;

  @override
  void dispose() {
    unawaited(_live?.cancel());
    _refresher?.dispose();
    _pinger?.cancel();
    super.dispose();
  }

  /// Code de récupération (QR montré à la vendeuse).
  Future<String?> pickupCode(Mission mission) async {
    final result = await service.pickupCode(mission);
    if (result case Err(failure: final f)) {
      problem = missionErrorOf(f);
      notifyListeners();
    }
    return result.valueOrNull;
  }

  /// Cliente injoignable : minutes d'attente, nul si refusé.
  Future<int?> reportUnreachable(Mission mission) async {
    final result = await service.reportUnreachable(mission);
    if (result case Err(failure: final f)) {
      problem = missionErrorOf(f);
      notifyListeners();
    }
    return result.valueOrNull;
  }

  /// Lien de suivi de la course en cours (spec 104) ; null si impossible.
  Future<Uri?> shareRun() async {
    final active = runs?.where((r) => !r.delivered).firstOrNull;
    if (active == null) return null;
    final result = await service.shareRun(active);
    if (result case Err(failure: final f)) {
      problem = missionErrorOf(f);
      notifyListeners();
    }
    return result.valueOrNull;
  }

  /// SOS : vrai si l'équipe est prévenue.
  Future<bool> sos() async {
    final active = runs?.where((r) => !r.delivered).firstOrNull;
    final result = await service.sos(mission: active);
    if (result case Err(failure: final f)) {
      problem = missionErrorOf(f);
      notifyListeners();
    }
    return result.isOk;
  }

  CountryConfig? config;
  List<Mission>? runs;
  Failure? failure;
  MissionError? problem;
  String? acting;

  Future<void> load() async {
    failure = null;
    config ??= (await service.countryConfig()).valueOrNull;
    switch (await service.mine()) {
      case Ok(:final value):
        final hadActive = hasActive;
        runs = value;
        // Course prise : la cliente et la boutique voient le livreur tout de
        // suite, sans attendre l'envoi régulier (spec 121).
        if (_pinger != null && !hadActive && hasActive) {
          unawaited(service.ping());
        }
      case Err(failure: final f):
        failure = f;
    }
    notifyListeners();
  }

  String money(int minor) => config?.money(minor).format() ?? '';

  Future<void> advance(Mission mission, String to) async {
    if (acting != null) return;
    acting = mission.orderId;
    problem = null;
    notifyListeners();
    final result = await service.advance(mission, to);
    acting = null;
    if (result case Err(failure: final f)) problem = missionErrorOf(f);
    await load();
  }

  /// Remise : `null` si livrée, sinon essais restants.
  Future<int?> deliver(Mission mission, String code) async {
    if (acting != null) return null;
    acting = mission.orderId;
    problem = null;
    notifyListeners();
    final result = await service.deliver(mission, code.trim());
    acting = null;
    int? left;
    switch (result) {
      case Ok(:final value) when value.ok:
        left = null;
      case Ok(:final value):
        left = value.attemptsLeft;
      case Err(failure: final f):
        problem = missionErrorOf(f);
        left = 0;
    }
    await load();
    return left;
  }

  Future<void> release(Mission mission) async {
    if (await service.release(mission) case Err(failure: final f)) {
      problem = missionErrorOf(f);
    }
    await load();
  }
}

/// Courses du livreur : en cours (récupérer, livrer, rendre), posées dans
/// « Missions » ([embedded]), ou terminées dans « Historique ».
class MyRunsView extends StackedView<MyRunsViewModel> {
  const new({
    required this.service,
    super.key,
    this.history = false,
    this.onCall,
    this.onRoute,
    this.live,
    this.onChat,
  }) : embedded = !history;

  /// Course en direct sur la carte, itinéraire tracé (spec 109).
  final OrderLiveService? live;

  /// Fil de la commande : cliente, boutique et livreur (spec 109).
  final ValueChanged<String>? onChat;

  final MissionsService service;

  /// Appeler un lieu de la course (spec 078).
  final ValueChanged<String>? onCall;

  /// Itinéraire vers un lieu de la course (spec 078).
  final void Function(double latitude, double longitude)? onRoute;

  /// Historique : courses livrées seulement, page à part entière.
  final bool history;

  /// En cours : liste sans en-tête ni défilement, dans « Missions ».
  final bool embedded;

  @override
  MyRunsViewModel viewModelBuilder(BuildContext context) =>
      MyRunsViewModel(service: service);

  @override
  void onViewModelReady(MyRunsViewModel viewModel) =>
      unawaited(viewModel.start(live: embedded));

  @override
  Widget builder(BuildContext context, MyRunsViewModel vm, Widget? child) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final all = vm.runs;
    final runs = all?.where((m) => m.delivered == history).toList();
    Widget missionCard(Mission m) => MissionCard(
      mission: m,
      money: vm.money,
      onCall: onCall,
      onRoute: onRoute,
      action: switch (m.next.firstOrNull) {
        // Récupération : la vendeuse scanne le code du livreur (spec 096).
        'out_for_delivery' => DymButton(
          label: l10n.pickupCodeShow,
          icon: Icons.qr_code_2_rounded,
          onPressed: () => _showPickupCode(context, vm, m),
        ),
        'delivered' => DymButton(
          label: l10n.missionHandedOver,
          icon: Icons.task_alt_rounded,
          loading: vm.acting == m.orderId,
          onPressed: () => _askCode(context, vm, m),
        ),
        _ when !m.delivered => Text(
          l10n.missionWaitReady,
          style: t.body.copyWith(color: c.textSecondary),
        ),
        _ => null,
      },
      secondary: m.releasable
          ? TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => vm.release(m),
              child: Text(l10n.missionRelease),
            )
          : m.next.firstOrNull == 'delivered'
          ? TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => _reportUnreachable(context, vm, m),
              child: Text(l10n.courierUnreachable),
            )
          : null,
    );

    Widget card(Mission m) {
      final mission = missionCard(m);
      final service = live;
      if (service == null || !embedded || m.delivered) return mission;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          mission,
          const SizedBox(height: DymTokenSpace.s2),
          OrderLiveCard(
            service: service,
            orderId: m.orderId,
            height: 260,
            actions: [
              if (onChat case final chat?)
                DymButton(
                  label: l10n.orderLiveChatCourier,
                  icon: Icons.forum_rounded,
                  variant: DymButtonVariant.secondary,
                  onPressed: () => chat(m.orderId),
                ),
            ],
          ),
        ],
      );
    }

    if (embedded) {
      // Rien en cours : la section disparaît.
      if (runs == null || runs.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: DymTokenSpace.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(l10n.runsActiveTitle, style: t.title)),
                if (vm.hasActive)
                  IconButton(
                    tooltip: l10n.courierShareRun,
                    onPressed: () => _shareRun(context, vm),
                    icon: const Icon(Icons.share_location_rounded),
                  ),
                if (vm.hasActive)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: c.pimentStrong,
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: () => _sos(context, vm),
                    icon: const Icon(Icons.sos_rounded),
                    label: Text(l10n.courierSos),
                  ),
              ],
            ),
            if (vm.problem case final p?)
              Text(
                missionErrorText(l10n, p),
                style: t.body.copyWith(color: c.pimentStrong),
              ),
            const SizedBox(height: DymTokenSpace.s2),
            for (final m in runs) card(m),
          ],
        ),
      );
    }
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: vm.load,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            DymLayout.gutter(context),
            DymTokenSpace.s3,
            DymLayout.gutter(context),
            DymTokenSpace.s5,
          ),
          children: [
            DymContentWidth(
              child: Semantics(
                header: true,
                child: Text(l10n.runsHistoryTitle, style: t.display),
              ),
            ),
            const SizedBox(height: DymTokenSpace.s3),
            if (runs == null)
              LoadState(failure: vm.failure, onRetry: vm.load)
            else if (runs.isEmpty)
              DymStateView(
                kind: DymStateKind.empty,
                icon: Icons.history_rounded,
                title: l10n.runsHistoryTitle,
                message: l10n.runsHistoryNone,
              )
            else
              for (final m in runs) DymContentWidth(child: card(m)),
          ],
        ),
      ),
    );
  }
}
