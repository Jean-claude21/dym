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

part 'incoming_call.dart';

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
    final problem = vm.finished
        ? null
        : vm.microphoneDenied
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
