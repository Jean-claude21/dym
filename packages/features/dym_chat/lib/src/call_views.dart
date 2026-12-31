import 'dart:async';

import 'package:dym_chat/src/call_service.dart';
import 'package:dym_chat/src/call_viewmodel.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

String callStatusLabel(DymLocalizations l10n, CallSession call) =>
    switch (call.status) {
      CallStatus.ringing =>
        call.outgoing ? l10n.callRinging : l10n.callIncoming,
      CallStatus.ongoing => l10n.callOngoing,
      CallStatus.declined => l10n.callDeclined,
      CallStatus.missed => l10n.callMissed,
      CallStatus.ended || CallStatus.unknown => l10n.callEnded,
    };

/// Écran d'appel : qui, depuis combien de temps, et des commandes au pouce.
/// En vidéo, l'image de l'autre personne occupe tout l'écran.
class CallView extends StackedView<CallViewModel> {
  const new({
    required this.service,
    required this.onClose,
    required this.peerName,
    super.key,
    this.conversationId,
    this.kind = CallKind.audio,
    this.session,
    this.autoAnswer = false,
  });

  final CallService service;
  final VoidCallback onClose;
  final String peerName;

  /// Appel sortant : conversation et type.
  final String? conversationId;
  final CallKind kind;

  /// Appel entrant déjà connu.
  final CallSession? session;

  /// « Décrocher » déjà touché dans la notification.
  final bool autoAnswer;

  @override
  CallViewModel viewModelBuilder(BuildContext context) => CallViewModel(
    service: service,
    conversationId: conversationId,
    kind: kind,
    session: session,
    autoAnswer: autoAnswer,
    title: peerName,
    ongoingLabel: DymLocalizations.of(context).callOngoing,
    onClosed: onClose,
  );

  @override
  void onViewModelReady(CallViewModel viewModel) => unawaited(viewModel.init());

  String _status(DymLocalizations l10n, CallViewModel vm) {
    final call = vm.call;
    if (call == null) {
      return vm.failure == null ? l10n.callRinging : l10n.callUnavailable;
    }
    if (!vm.ongoing) return callStatusLabel(l10n, call);
    if (vm.reconnecting) return l10n.callReconnecting;
    final e = vm.elapsed;
    String two(int n) => n.toString().padLeft(2, '0');
    final hours = e.inHours > 0 ? '${e.inHours}:' : '';
    return '$hours${two(e.inMinutes % 60)}:${two(e.inSeconds % 60)}';
  }

  @override
  Widget builder(BuildContext context, CallViewModel vm, Widget? child) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final call = vm.call;
    final remote = vm.ongoing && vm.video ? vm.media?.remoteVideo() : null;
    final local = vm.ongoing && vm.video && vm.cameraOn
        ? vm.media?.localVideo()
        : null;
    final incoming =
        call != null && call.status == CallStatus.ringing && !call.outgoing;
    final problem = vm.microphoneDenied
        ? l10n.callMicrophoneDenied
        : vm.mediaFailed
        ? l10n.callMediaFailed
        : vm.ongoing && vm.cameraBlocked
        ? l10n.callCameraDenied
        : null;
    final status = Semantics(
      liveRegion: !vm.ongoing,
      child: Text(
        _status(l10n, vm),
        textAlign: TextAlign.center,
        style: t.body.copyWith(
          color: c.onBrand,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
    return PopScope(
      // Le retour ne coupe pas un appel par mégarde : on raccroche.
      canPop: call == null || vm.finished,
      child: Scaffold(
        backgroundColor: c.brandDeep,
        body: Stack(
          children: [
            if (remote != null) ...[
              Positioned.fill(child: remote),
              // Voile : nom et commandes lisibles sur n'importe quelle image.
              const Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0, 0.22, 0.6, 1],
                        colors: [
                          Color(0x99000000),
                          Color(0x00000000),
                          Color(0x00000000),
                          Color(0xCC000000),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(
                  children: [
                    if (vm.simulated)
                      Text(
                        l10n.callSimulated,
                        textAlign: TextAlign.center,
                        style: t.label.copyWith(color: c.plantain),
                      ),
                    if (remote != null)
                      Align(
                        alignment: AlignmentDirectional.topStart,
                        child: Padding(
                          // La vignette occupe le coin opposé.
                          padding: const EdgeInsetsDirectional.only(end: 112),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                peerName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.title.copyWith(color: c.onBrand),
                              ),
                              status,
                            ],
                          ),
                        ),
                      )
                    else
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _CallAvatar(name: peerName),
                                const SizedBox(height: 20),
                                Text(
                                  peerName,
                                  textAlign: TextAlign.center,
                                  style: t.display.copyWith(
                                    color: c.onBrand,
                                    fontSize: 28,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                status,
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (remote != null) const Spacer(),
                    if (problem != null) ...[
                      Text(
                        problem,
                        textAlign: TextAlign.center,
                        style: t.body.copyWith(color: c.plantain),
                      ),
                      const SizedBox(height: 16),
                    ],
                    _controls(vm, l10n, incoming: incoming),
                  ],
                ),
              ),
            ),
            if (local != null)
              PositionedDirectional(
                top: MediaQuery.paddingOf(context).top + 16,
                end: 20,
                width: 96,
                height: 136,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(DymTokenRadius.image),
                  child: local,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _controls(
    CallViewModel vm,
    DymLocalizations l10n, {
    required bool incoming,
  }) {
    if (incoming) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _CallButton(
            icon: Icons.call_end_rounded,
            label: l10n.callDecline,
            tone: _CallTone.end,
            size: 72,
            onTap: () => vm.answer(accept: false),
          ),
          _CallButton(
            icon: vm.video ? Icons.videocam_rounded : Icons.call_rounded,
            label: l10n.callAnswer,
            tone: _CallTone.on,
            size: 72,
            onTap: () => vm.answer(accept: true),
          ),
        ],
      );
    }
    if (vm.call == null || vm.finished) {
      return _CallButton(
        icon: Icons.close_rounded,
        label: l10n.callClose,
        size: 64,
        onTap: onClose,
      );
    }
    final end = _CallButton(
      icon: Icons.call_end_rounded,
      label: l10n.callHangUp,
      tone: _CallTone.end,
      size: 72,
      onTap: vm.hangUp,
    );
    if (!vm.ongoing) return end;
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final button in [
              _CallButton(
                icon: vm.microphoneOn
                    ? Icons.mic_rounded
                    : Icons.mic_off_rounded,
                label: vm.microphoneOn
                    ? l10n.callMicrophoneOn
                    : l10n.callMicrophoneOff,
                tone: vm.microphoneOn ? _CallTone.idle : _CallTone.on,
                onTap: vm.toggleMicrophone,
              ),
              _CallButton(
                icon: vm.speakerOn
                    ? Icons.volume_up_rounded
                    : Icons.hearing_rounded,
                label: vm.speakerOn ? l10n.callSpeakerOn : l10n.callSpeakerOff,
                tone: vm.speakerOn ? _CallTone.on : _CallTone.idle,
                onTap: vm.toggleSpeaker,
              ),
              if (vm.video) ...[
                _CallButton(
                  icon: vm.cameraOn
                      ? Icons.videocam_rounded
                      : Icons.videocam_off_rounded,
                  label: vm.cameraOn ? l10n.callCameraOn : l10n.callCameraOff,
                  tone: vm.cameraOn ? _CallTone.idle : _CallTone.on,
                  onTap: vm.toggleCamera,
                ),
                _CallButton(
                  icon: Icons.cameraswitch_rounded,
                  label: l10n.callCameraFlip,
                  onTap: vm.cameraOn ? vm.flipCamera : null,
                ),
              ],
            ])
              Expanded(child: button),
          ],
        ),
        const SizedBox(height: 20),
        end,
      ],
    );
  }
}

/// Initiale de la personne, comme dans la conversation.
class _CallAvatar extends StatelessWidget {
  const new({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final initial = name.trim().characters.firstOrNull?.toUpperCase();
    return CircleAvatar(
      radius: 56,
      backgroundColor: c.onBrand.withValues(alpha: 0.14),
      child: initial == null
          ? Icon(Icons.person_rounded, size: 48, color: c.onBrand)
          : Text(
              initial,
              style: context.dym.text.display.copyWith(
                color: c.onBrand,
                fontSize: 44,
              ),
            ),
    );
  }
}

enum _CallTone { idle, on, end }

/// Commande d'appel : rond et libellé dessous.
class _CallButton extends StatelessWidget {
  const new({
    required this.icon,
    required this.label,
    required this.onTap,
    this.tone = _CallTone.idle,
    this.size = 56,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final _CallTone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final (background, foreground) = switch (tone) {
      _CallTone.idle => (c.onBrand.withValues(alpha: 0.18), c.onBrand),
      _CallTone.on => (c.onBrand, c.brandDeep),
      _CallTone.end => (c.pimentStrong, c.onBrand),
    };
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      // Le libellé se touche aussi, pas seulement le rond.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? 0.4 : 1,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Material(
                color: background,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  child: SizedBox.square(
                    dimension: size,
                    child: Icon(icon, color: foreground, size: size * 0.42),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.dym.text.label.copyWith(color: c.onBrand),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Appel touché dans une notification (spec 118) : ouvre l'appel lui-même,
/// et le prend si « Décrocher » a été touché. Vrai si la notification est
/// traitée ici ; faux : l'app ouvre l'écran concerné (la conversation d'un
/// appel déjà fini, par exemple).
Future<bool> openCallFromPush(
  Map<String, String> data, {
  required CallService calls,
  required NavigatorState? navigator,
}) async {
  // Retour à l'appel en cours : son écran est déjà là.
  if (data['kind'] == 'call_ongoing') return true;
  final id = data['call_id'];
  if (id == null || !(data['kind'] ?? '').startsWith('incoming_call')) {
    return false;
  }
  if (CallViewModel.open.contains(id)) return true;
  final CallSession call;
  switch (await calls.state(id)) {
    case Ok(:final value) when value.active && !value.outgoing:
      call = value;
    case _:
      await calls.device.stopRinging(id);
      return false;
  }
  if (navigator == null) return false;
  // L'écran vit sa vie : on n'attend pas la fin de l'appel.
  final page = navigator.push<void>(
    MaterialPageRoute(
      builder: (route) => CallView(
        service: calls,
        session: call,
        peerName: call.callerName ?? '',
        autoAnswer: data['action'] == 'answer',
        onClose: () => _closeRoute(route),
      ),
    ),
  );
  unawaited(page);
  return true;
}

/// Ferme l'écran d'appel s'il est encore affiché.
void _closeRoute(BuildContext route) {
  if (route.mounted && (ModalRoute.of(route)?.isCurrent ?? false)) {
    Navigator.of(route).pop();
  }
}

/// Surveille les appels entrants (sondage) et propose de décrocher.
class IncomingCallWatcher extends StatefulWidget {
  const new({
    required this.service,
    required this.child,
    super.key,
    this.pollEvery = const Duration(seconds: 10),
    this.navigatorKey,
  });

  final CallService service;
  final Widget child;
  final Duration pollEvery;

  /// Navigateur de l'app, quand le surveillant est monté au-dessus de lui.
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  State<IncomingCallWatcher> createState() => _IncomingCallWatcherState();
}

class _IncomingCallWatcherState extends State<IncomingCallWatcher> {
  Timer? _timer;
  CallSession? _incoming;
  final _seen = <String>{};

  @override
  void initState() {
    super.initState();
    _timer = activeTimer(widget.pollEvery, () => unawaited(_check()));
  }

  Future<void> _check() async {
    if (await widget.service.incoming() case Ok(:final value)) {
      if (!mounted) return;
      setState(() {
        // La notification sonne déjà, ou l'appel est ouvert : pas de bandeau.
        _incoming =
            value != null &&
                !_seen.contains(value.id) &&
                !callsAnnounced.contains(value.id) &&
                !CallViewModel.open.contains(value.id)
            ? value
            : null;
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _open(CallSession call) async {
    _seen.add(call.id);
    setState(() => _incoming = null);
    final navigator =
        widget.navigatorKey?.currentState ?? Navigator.of(context);
    await navigator.push<void>(
      MaterialPageRoute(
        builder: (route) => CallView(
          service: widget.service,
          session: call,
          peerName: call.callerName ?? '',
          onClose: () => _closeRoute(route),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final call = _incoming;
    return Stack(
      children: [
        widget.child,
        if (call != null)
          Positioned(
            left: 12,
            right: 12,
            top: MediaQuery.paddingOf(context).top + 8,
            child: Material(
              color: c.brandDeep,
              elevation: 6,
              borderRadius: BorderRadius.circular(DymTokenRadius.tile),
              child: ListTile(
                minTileHeight: 64,
                leading: Icon(
                  call.kind == CallKind.video
                      ? Icons.videocam_rounded
                      : Icons.call_rounded,
                  color: c.onBrand,
                ),
                title: Text(
                  l10n.callIncomingFrom(call.callerName ?? ''),
                  style: t.title.copyWith(color: c.onBrand, fontSize: 17),
                ),
                trailing: FilledButton(
                  onPressed: () => _open(call),
                  child: Text(l10n.callOpen),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
