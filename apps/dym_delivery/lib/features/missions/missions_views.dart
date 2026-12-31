import 'dart:async';

import 'package:dym_core/dym_core.dart';
import 'package:dym_delivery/features/missions/mission_card.dart';
import 'package:dym_delivery/features/missions/missions_service.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_order_live/dym_order_live.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stacked/stacked.dart';

export 'courier_onboarding_view.dart';
export 'mission_card.dart';

part 'mission_actions.dart';
part 'mission_errors.dart';
part 'runs_views.dart';

// ---------------------------------------------------------------- missions

/// Rafraîchissement du terrain (spec 066) : le push n'est pas garanti et le
/// réseau est instable ; la liste se recharge au retour dans l'app et à
/// intervalle régulier tant que le livreur est actif et l'app au premier plan.
class FieldRefresher {
  new(this._reload, {required this._active, Duration? every}) {
    _life = AppLifecycleListener(onResume: _tick);
    _timer = Timer.periodic(every ?? const Duration(seconds: 30), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (_active() &&
          AppPresence.instance.active &&
          (state == null || state == AppLifecycleState.resumed)) {
        _tick();
      }
    });
  }

  final Future<void> Function() _reload;
  final bool Function() _active;
  late final AppLifecycleListener _life;
  late final Timer _timer;
  bool _running = false;

  void _tick() {
    if (_running) return;
    _running = true;
    unawaited(_reload().whenComplete(() => _running = false));
  }

  void dispose() {
    _timer.cancel();
    _life.dispose();
  }
}

class MissionsViewModel extends BaseViewModel {
  new({required this.service});

  final MissionsService service;

  /// Courses proposées rechargées tant que le livreur est en ligne.
  FieldRefresher? _refresher;

  StreamSubscription<LiveSignal>? _live;

  /// Démarre le chargement, le temps réel (spec 067) et, en filet, une
  /// relecture régulière.
  Future<void> start() {
    _live ??= watchLive(
      service.live,
      when: (s) =>
          s.kind == 'order_status' ||
          s.notificationKind == 'mission_available' ||
          s.notificationKind == 'order_ready_pickup',
      reload: () => unawaited(load()),
    );
    _refresher ??= FieldRefresher(
      load,
      active: () => profile?.isOnline ?? false,
      every: const Duration(seconds: 60),
    );
    return load();
  }

  @override
  void dispose() {
    unawaited(_live?.cancel());
    _refresher?.dispose();
    super.dispose();
  }

  CourierProfile? profile;
  CountryConfig? config;
  List<Mission>? missions;
  Failure? failure;
  MissionError? problem;
  String? accepting;

  Future<void> load() async {
    failure = null;
    config ??= (await service.countryConfig()).valueOrNull;
    switch (await service.profile()) {
      case Ok(:final value):
        profile = value;
      case Err(failure: final f):
        failure = f;
        notifyListeners();
        return;
    }
    switch (await service.available()) {
      case Ok(:final value):
        missions = value;
      case Err(failure: final f):
        failure = f;
    }
    notifyListeners();
  }

  String money(int minor) => config?.money(minor).format() ?? '';

  Future<void> setOnline({required bool online}) async {
    problem = null;
    switch (await service.setOnline(online: online)) {
      case Ok(:final value):
        profile = value;
        await load();
      case Err(failure: final f):
        problem = missionErrorOf(f);
        notifyListeners();
    }
  }

  /// `true` : mission obtenue (l'écran passe à « Mes courses »).
  Future<bool> accept(Mission mission) async {
    if (accepting != null) return false;
    accepting = mission.orderId;
    problem = null;
    notifyListeners();
    final result = await service.accept(mission);
    accepting = null;
    if (result case Err(failure: final f)) problem = missionErrorOf(f);
    await load();
    return result.isOk;
  }
}

/// Missions proposées : interrupteur en ligne, liste, acceptation.
class MissionsView extends StackedView<MissionsViewModel> {
  const new({
    required this.service,
    required this.onAccepted,
    super.key,
    this.active,
    this.bell,
  });

  /// Cloche des notifications (spec 097) ; nulle : masquée.
  final Widget? bell;

  final MissionsService service;
  final VoidCallback onAccepted;

  /// Course en cours (tournée), posée au-dessus des propositions.
  final Widget? active;

  @override
  MissionsViewModel viewModelBuilder(BuildContext context) =>
      MissionsViewModel(service: service);

  @override
  void onViewModelReady(MissionsViewModel viewModel) =>
      unawaited(viewModel.start());

  @override
  Widget builder(BuildContext context, MissionsViewModel vm, Widget? child) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final missions = vm.missions;
    final online = vm.profile?.isOnline ?? false;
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
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(l10n.missionsTitle, style: t.display),
                    ),
                  ),
                  ?bell,
                ],
              ),
            ),
            DymContentWidth(
              child: DymSwitchTile(
                title: online ? l10n.courierOnline : l10n.courierOffline,
                subtitle: online
                    ? l10n.courierOnlineHint
                    : l10n.courierOfflineHint,
                value: online,
                onChanged:
                    vm.profile == null ||
                        (vm.profile?.pending ?? false) ||
                        (vm.profile?.rejected ?? false)
                    ? null
                    : (on) => vm.setOnline(online: on),
              ),
            ),
            if (vm.profile case final p? when p.pending || p.rejected)
              DymContentWidth(
                child: Padding(
                  padding: const EdgeInsets.only(top: DymTokenSpace.s3),
                  child: DymStateView(
                    kind: DymStateKind.empty,
                    title: p.pending
                        ? l10n.courierPending
                        : l10n.courierRejected,
                    message: p.pending
                        ? l10n.courierPendingHint
                        : (p.reviewNote ?? ''),
                  ),
                ),
              ),
            if (active case final a?) DymContentWidth(child: a),
            if (vm.problem case final p?)
              DymContentWidth(
                child: Padding(
                  padding: const EdgeInsets.only(top: DymTokenSpace.s2),
                  child: Text(
                    missionErrorText(l10n, p),
                    style: t.body.copyWith(color: c.pimentStrong),
                  ),
                ),
              ),
            const SizedBox(height: DymTokenSpace.s3),
            if (missions == null)
              LoadState(failure: vm.failure, onRetry: vm.load)
            else if (missions.isEmpty)
              DymStateView(
                kind: DymStateKind.empty,
                title: online ? l10n.missionsNone : l10n.missionsGoOnline,
                message: online
                    ? l10n.missionsNoneHint
                    : l10n.courierOfflineHint,
              )
            else
              for (final m in missions)
                DymContentWidth(
                  child: MissionCard(
                    mission: m,
                    money: vm.money,
                    proposed: true,
                    action: DymButton(
                      label: l10n.missionAccept,
                      loading: vm.accepting == m.orderId,
                      onPressed: vm.accepting != null
                          ? null
                          : () async {
                              if (await vm.accept(m)) onAccepted();
                            },
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// Chargement, puis erreur ou hors ligne avec « Réessayer ».
class LoadState extends StatelessWidget {
  const new({required this.failure, required this.onRetry, super.key});

  final Failure? failure;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final f = failure;
    if (f == null) {
      return Padding(
        padding: const EdgeInsets.all(DymTokenSpace.s5),
        child: Center(
          child: Semantics(
            label: l10n.startupPreparing,
            child: const CircularProgressIndicator(),
          ),
        ),
      );
    }
    final offline = f is NetworkFailure;
    return DymStateView(
      kind: offline ? DymStateKind.offline : DymStateKind.error,
      title: offline ? l10n.errorOffline : l10n.errorGeneric,
      message: l10n.retryHint,
      actionLabel: l10n.retry,
      onAction: onRetry,
    );
  }
}
