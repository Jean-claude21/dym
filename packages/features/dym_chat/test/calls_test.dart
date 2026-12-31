import 'dart:async';
import 'dart:typed_data';

import 'package:dym_chat/dym_chat.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Recorder implements VoiceRecorder {
  Duration length = const Duration(seconds: 4);
  bool cancelled = false;

  @override
  Stream<double> get level => const Stream.empty();

  @override
  Future<Result<void>> start() async => const Ok(null);

  @override
  Future<Result<RecordedAudio?>> stop() async => Ok(
    RecordedAudio(
      bytes: Uint8List(8),
      contentType: 'audio/wav',
      duration: length,
    ),
  );

  @override
  Future<void> cancel() async => cancelled = true;

  @override
  Future<void> dispose() async {}
}

class _Calls implements CallService {
  CallSession session = const CallSession(
    id: 'call1',
    conversationId: 'c1',
    kind: CallKind.video,
    status: CallStatus.ringing,
    outgoing: true,
    callerName: 'Awa',
  );
  final joined = <String>[];
  final ended = <String>[];
  bool lost = false;

  @override
  final _Device device = _Device();

  CallSession _with(CallStatus status) => session = CallSession(
    id: session.id,
    conversationId: session.conversationId,
    kind: session.kind,
    status: status,
    outgoing: session.outgoing,
    callerName: session.callerName,
    provider: session.provider,
  );

  CallProvider provider = SimulatedCallProvider();

  @override
  CallProvider providerFor(CallSession call) => provider;

  @override
  Future<Result<CallSession>> start(
    String conversationId,
    CallKind kind,
  ) async => Ok(session);

  @override
  Future<Result<CallSession>> answer(
    String callId, {
    required bool accept,
  }) async => lost
      ? const Err(ConflictFailure('call_not_ringing'))
      : Ok(_with(accept ? CallStatus.ongoing : CallStatus.declined));

  @override
  Future<Result<CallSession>> end(String callId) async {
    ended.add(callId);
    return Ok(
      _with(
        session.status == CallStatus.ongoing
            ? CallStatus.ended
            : CallStatus.missed,
      ),
    );
  }

  @override
  Future<Result<CallSession>> state(String callId) async => Ok(session);

  @override
  Future<Result<CallSession?>> incoming() async => Ok(session);
}

/// Téléphone factice : retient les gestes dans l'ordre.
class _Device implements CallDevice {
  final log = <String>[];
  bool ringing = false;

  @override
  Future<void> ringback({required bool on}) async => ringing = on;

  @override
  Future<void> stopRinging(String callId) async => log.add('silence $callId');

  @override
  Future<void> window({required bool open, bool video = false}) async =>
      log.add('window $open $video');

  @override
  Future<void> keepAlive({
    required String title,
    required String body,
    required bool video,
  }) async => log.add('alive $title $video');

  @override
  Future<void> release() async {
    ringing = false;
    log.add('release');
  }
}

/// Média réel factice (LiveKit en vrai) : retient les gestes.
class _Media implements CallProvider {
  new({this.fail = false, this.denied = false, this.cameraBlocked = false});

  final bool fail;
  final bool denied;

  @override
  final bool cameraBlocked;

  @override
  bool peerLeft = false;

  @override
  bool reconnecting = false;

  @override
  bool cameraOn = false;
  int flips = 0;

  void leaveByPeer() {
    peerLeft = true;
    _changes.value++;
  }

  @override
  Future<void> setCamera({required bool on}) async {
    cameraOn = on;
    _changes.value++;
  }

  @override
  Future<void> flipCamera() async => flips++;

  final ValueNotifier<int> _changes = ValueNotifier(0);
  final joins = <(String, bool)>[];
  bool left = false;
  bool _mic = true;
  bool _speaker = false;

  @override
  bool get simulated => false;

  @override
  Listenable get changes => _changes;

  @override
  bool get microphoneOn => _mic;

  @override
  bool get speakerOn => _speaker;

  @override
  Future<Result<void>> join(String callId, {required bool video}) async {
    joins.add((callId, video));
    if (denied) return const Err(ForbiddenFailure('micro'));
    cameraOn = video && !cameraBlocked;
    return fail ? const Err(NetworkFailure('hors ligne')) : const Ok(null);
  }

  @override
  Future<void> setMicrophone({required bool on}) async {
    _mic = on;
    _changes.value++;
  }

  @override
  Future<void> setSpeaker({required bool on}) async {
    _speaker = on;
    _changes.value++;
  }

  @override
  Widget? remoteVideo() => null;

  @override
  Widget? localVideo() => null;

  @override
  Future<void> leave() async => left = true;
}

void main() {
  final config = CountryConfig(
    country: Country.fromJson(const {
      'code': 'TG',
      'name': {'fr': 'Pays test', 'en': 'Test country'},
      'currency_code': 'XOF',
      'dial_code': '+228',
      'default_locale': 'fr',
      'timezone': 'UTC',
    }),
    currency: Currency.xof,
    cities: const [],
    zones: const [],
    categories: const [],
    storeOrigins: const [],
    units: const [],
    paymentMethods: const [],
    deliveryFees: const [],
    featureFlags: const [],
  );

  group('vocaux et appels (spec 035)', () {
    test('vocal : enregistré puis envoyé ; trop court : rien', () async {
      final recorder = _Recorder();
      final service = MemoryChatService.demo(
        role: ChatRole.client,
        config: config,
      )..recorder = recorder;
      final vm = ChatViewModel(
        service: service,
        conversationId: 'c1',
        refreshEvery: null,
      );
      await vm.load();
      final before = vm.messages.length;
      expect(vm.canRecord, isTrue);
      await vm.startRecording();
      expect(vm.recording, isTrue);
      expect(await vm.stopAndSendRecording(), isTrue);
      expect(vm.messages.length, before + 1);
      expect(vm.messages.last.kind, MessageKind.audio);

      recorder.length = const Duration(milliseconds: 200);
      await vm.startRecording();
      expect(await vm.stopAndSendRecording(), isFalse);
      await vm.startRecording();
      await vm.cancelRecording();
      expect(recorder.cancelled, isTrue);
      vm.dispose();
    });

    test('appel : sonne, décroché, raccroché ; simulation signalée', () async {
      final calls = _Calls()
        ..session = const CallSession(
          id: 'call1',
          conversationId: 'c1',
          kind: CallKind.audio,
          status: CallStatus.ringing,
          callerName: 'Kodjo',
        );
      final vm = CallViewModel(
        service: calls,
        session: calls.session,
        pollEvery: const Duration(hours: 1),
      );
      await vm.init();
      expect(vm.simulated, isTrue);
      await vm.answer(accept: true);
      expect(vm.call!.status, CallStatus.ongoing);
      expect(vm.joined, isTrue);
      await vm.hangUp();
      expect(vm.finished, isTrue);
      vm.dispose();
    });

    test('appel réel (spec 084) : média rejoint au décroché, micro et '
        'haut-parleur, quitté à la fin', () async {
      final media = _Media();
      final calls = _Calls()
        ..provider = media
        ..session = const CallSession(
          id: 'call1',
          conversationId: 'c1',
          kind: CallKind.video,
          status: CallStatus.ringing,
          callerName: 'Kodjo',
          provider: 'livekit',
        );
      final vm = CallViewModel(
        service: calls,
        session: calls.session,
        pollEvery: const Duration(hours: 1),
      );
      var notified = 0;
      vm.addListener(() => notified++);
      await vm.init();
      expect(vm.simulated, isFalse);
      await vm.answer(accept: true);
      expect(media.joins, [('call1', true)]);
      expect(vm.mediaFailed, isFalse);
      await vm.toggleMicrophone();
      expect(vm.microphoneOn, isFalse);
      await vm.toggleSpeaker();
      expect(vm.speakerOn, isTrue);
      expect(notified, greaterThan(2));
      await vm.hangUp();
      expect(media.left, isTrue);
      vm.dispose();
    });

    test('appel réel : média injoignable signalé, appel gardé', () async {
      final calls = _Calls()
        ..provider = _Media(fail: true)
        ..session = const CallSession(
          id: 'call1',
          conversationId: 'c1',
          kind: CallKind.audio,
          status: CallStatus.ringing,
          callerName: 'Kodjo',
          provider: 'livekit',
        );
      final vm = CallViewModel(
        service: calls,
        session: calls.session,
        pollEvery: const Duration(hours: 1),
      );
      await vm.init();
      await vm.answer(accept: true);
      expect(vm.mediaFailed, isTrue);
      expect(vm.call!.status, CallStatus.ongoing);
      vm.dispose();
    });

    test('appel sortant : session créée par la base', () async {
      final vm = CallViewModel(
        service: _Calls(),
        conversationId: 'c1',
        kind: CallKind.video,
        pollEvery: const Duration(hours: 1),
      );
      await vm.init();
      expect(vm.call!.outgoing, isTrue);
      expect(vm.call!.kind, CallKind.video);
      vm.dispose();
    });

    CallViewModel incoming(
      _Calls calls, {
      bool autoAnswer = false,
      void Function()? onClosed,
    }) => CallViewModel(
      service: calls,
      session: calls.session,
      autoAnswer: autoAnswer,
      title: 'Awa',
      onClosed: onClosed,
      pollEvery: const Duration(hours: 1),
      closeAfter: const Duration(milliseconds: 10),
    );
    _Calls ringing({
      CallKind kind = CallKind.audio,
      bool outgoing = false,
      _Media? media,
    }) => _Calls()
      ..provider = media ?? _Media()
      ..session = CallSession(
        id: 'call1',
        conversationId: 'c1',
        kind: kind,
        status: CallStatus.ringing,
        outgoing: outgoing,
        callerName: 'Awa',
        provider: 'livekit',
      );

    test('« Décrocher » dans la notification (spec 118) : pris aussitôt, la '
        "sonnerie se tait, l'appel tient hors de l'app", () async {
      final media = _Media();
      final calls = ringing(kind: CallKind.video, media: media);
      final vm = incoming(calls, autoAnswer: true);
      await vm.init();
      expect(vm.ongoing, isTrue);
      expect(media.joins, [('call1', true)]);
      expect(calls.device.log, [
        'window true true',
        'silence call1',
        'silence call1',
        'alive Awa true',
      ]);
      expect(CallViewModel.open, contains('call1'));
      vm.dispose();
      expect(CallViewModel.open, isEmpty);
    });

    test(
      "l'autre personne n'est plus là : appel terminé, écran fermé",
      () async {
        final media = _Media();
        final calls = ringing(media: media);
        var closed = false;
        final vm = incoming(
          calls,
          autoAnswer: true,
          onClosed: () => closed = true,
        );
        await vm.init();
        media.leaveByPeer();
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(calls.ended, ['call1']);
        expect(vm.finished, isTrue);
        expect(media.left, isTrue);
        expect(calls.device.log, contains('release'));
        expect(closed, isTrue);
        vm.dispose();
      },
    );

    test('micro refusé : dit tel quel, aucun service lancé', () async {
      final calls = ringing(media: _Media(denied: true));
      final vm = incoming(calls, autoAnswer: true);
      await vm.init();
      expect(vm.microphoneDenied, isTrue);
      expect(calls.device.log.where((e) => e.startsWith('alive')), isEmpty);
      vm.dispose();
    });

    test('caméra refusée : la voix continue, service sans caméra', () async {
      final calls = ringing(
        kind: CallKind.video,
        media: _Media(cameraBlocked: true),
      );
      final vm = incoming(calls, autoAnswer: true);
      await vm.init();
      expect(vm.mediaFailed, isFalse);
      expect(vm.cameraBlocked, isTrue);
      expect(calls.device.log.last, 'alive Awa false');
      vm.dispose();
    });

    test('caméra : couper, rallumer, tourner', () async {
      final media = _Media();
      final vm = incoming(
        ringing(kind: CallKind.video, media: media),
        autoAnswer: true,
      );
      await vm.init();
      await vm.toggleCamera();
      expect(vm.cameraOn, isFalse);
      await vm.toggleCamera();
      await vm.flipCamera();
      expect((vm.cameraOn, media.flips), (true, 1));
      vm.dispose();
    });

    test('tonalité pendant la sonnerie ; écran quitté : appel clos', () async {
      final calls = ringing(outgoing: true);
      final vm = incoming(calls);
      await vm.init();
      expect(calls.device.ringing, isTrue);
      vm.dispose();
      expect(calls.device.ringing, isFalse);
      expect(calls.ended, ['call1']);
    });

    test('décroché trop tard : fini, sans erreur', () async {
      final calls = ringing()..lost = true;
      final vm = incoming(calls);
      await vm.init();
      calls._with(CallStatus.missed);
      await vm.answer(accept: true);
      expect(vm.call!.status, CallStatus.missed);
      expect(vm.joined, isFalse);
      vm.dispose();
    });

    testWidgets('notification touchée : écran de sonnerie ; « Décrocher » : '
        "appel pris ; appel fini : c'est la conversation", (tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          theme: DymTheme.light(),
          locale: const Locale('fr'),
          localizationsDelegates: DymLocalizations.localizationsDelegates,
          supportedLocales: DymLocalizations.supportedLocales,
          home: const SizedBox(),
        ),
      );
      final calls = ringing(kind: CallKind.video);
      Future<bool> push([String? action]) => openCallFromPush(
        {
          'kind': 'incoming_call',
          'call_id': 'call1',
          'conversation_id': 'c1',
          'action': ?action,
        },
        calls: calls,
        navigator: key.currentState,
      );
      expect(await push(), isTrue);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Décrocher'), findsOneWidget);
      expect(await push(), isTrue);
      await tester.tap(find.text('Refuser'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Appel refusé'), findsOneWidget);
      // L'écran se ferme seul.
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CallView), findsNothing);
      expect(await push(), isFalse);

      calls._with(CallStatus.ringing);
      expect(await push('answer'), isTrue);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Raccrocher'), findsOneWidget);
      expect(find.text('Tourner'), findsOneWidget);
      await tester.tap(find.text('Raccrocher'));
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('geste signalé deux fois : un seul écran, un seul appel pris '
        '(spec 118)', (tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          theme: DymTheme.light(),
          locale: const Locale('fr'),
          localizationsDelegates: DymLocalizations.localizationsDelegates,
          supportedLocales: DymLocalizations.supportedLocales,
          home: const SizedBox(),
        ),
      );
      final calls = ringing(kind: CallKind.video);
      Future<bool> push() => openCallFromPush(
        {'kind': 'incoming_call', 'call_id': 'call1', 'action': 'answer'},
        calls: calls,
        navigator: key.currentState,
      );
      final both = Future.wait([push(), push()]);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(await both, [isTrue, isTrue]);
      expect(find.byType(CallView, skipOffstage: false), findsOneWidget);
      await tester.tap(find.text('Raccrocher'));
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 1));
    });

    test("résumé d'appel lu dans le message", () {
      final summary = CallSummary.maybeFromJson(const {
        'kind': 'video',
        'status': 'ended',
        'duration_s': 125,
      });
      expect(summary!.kind, CallKind.video);
      expect(summary.durationS, 125);
      expect(CallSummary.maybeFromJson(null), isNull);
    });
  });
}
