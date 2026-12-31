@Tags(['golden'])
library;

import 'dart:io';

import 'package:dym_chat/dym_chat.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'capture.dart';

/// Appel figé dans un état ; une photo tient lieu d'image de caméra.
class _Calls implements CallService, CallProvider {
  new(this.session, {this.photo, this.mine});

  final CallSession session;
  final String? photo;
  final String? mine;

  @override
  CallDevice get device => const NoCallDevice();
  @override
  CallProvider providerFor(CallSession call) => this;
  @override
  Future<Result<CallSession>> state(String callId) async => Ok(session);
  @override
  Future<Result<CallSession>> end(String callId) async => Ok(session);
  @override
  bool get simulated => false;
  @override
  Listenable get changes => ValueNotifier(0);
  @override
  bool get microphoneOn => true;
  @override
  bool get speakerOn => session.kind == CallKind.video;
  @override
  bool get cameraOn => mine != null;
  @override
  bool get cameraBlocked => false;
  @override
  bool get peerLeft => false;
  @override
  bool get reconnecting => false;
  @override
  Future<Result<void>> join(String callId, {required bool video}) async =>
      const Ok(null);
  @override
  Future<void> leave() async {}

  Widget? _image(String? name) => name == null
      ? null
      : Image.memory(
          File('test/capture/photos/$name').readAsBytesSync(),
          fit: BoxFit.cover,
        );
  @override
  Widget? remoteVideo() => _image(photo);
  @override
  Widget? localVideo() => _image(mine);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CallSession _call(CallKind kind, CallStatus status, {bool outgoing = false}) =>
    CallSession(
      id: 'a1',
      conversationId: 'c1',
      kind: kind,
      status: status,
      outgoing: outgoing,
      callerName: 'Tantie Akossiwa',
      provider: 'livekit',
      durationS: 83,
    );

void main() {
  Widget view(_Calls calls) => CallView(
    service: calls,
    session: calls.session,
    peerName: 'Tantie Akossiwa',
    onClose: () {},
  );

  testWidgets('appel entrant', (tester) async {
    await capture(
      tester,
      'appel_entrant',
      view(_Calls(_call(CallKind.audio, CallStatus.ringing))),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('appel audio', (tester) async {
    await capture(
      tester,
      'appel_audio',
      view(_Calls(_call(CallKind.audio, CallStatus.ongoing))),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('appel vidéo', (tester) async {
    await capture(
      tester,
      'appel_video',
      view(
        _Calls(
          _call(CallKind.video, CallStatus.ongoing),
          photo: 'tomates.webp',
          mine: 'cover.webp',
        ),
      ),
    );
    await tester.pumpWidget(const SizedBox());
  });
}
