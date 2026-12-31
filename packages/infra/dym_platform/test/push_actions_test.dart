import 'dart:io';

import 'package:dym_platform/src/push_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('boutons par type de notification (spec 097)', () {
    expect(pushActionsFor('new_order'), ['accept', 'view']);
    expect(pushActionsFor('mission_available'), ['accept', 'view']);
    expect(pushActionsFor('incoming_call_vendor'), ['answer', 'decline']);
    expect(pushActionsFor('new_message_vendor'), ['reply', 'view']);
    expect(pushActionsFor('order_delivered'), isEmpty);
  });

  test("l'appel a sa propre notification (spec 118)", () {
    final call = {'kind': 'incoming_call', 'call_id': 'a', 'tag': 'conv'};
    final message = {'kind': 'new_message', 'tag': 'conv'};
    expect(pushIdFor(call, 3).$2, 'call-a');
    expect(pushIdFor(call, 3).$1, isNot(pushIdFor(message, 3).$1));
    expect(pushIdFor(message, 3).$2, 'conv');
    expect(pushIdFor({'kind': 'other'}, 3), (3, null));
  });

  test('geste signalé deux fois : compté une fois (spec 118)', () {
    var now = DateTime(2026, 12, 31, 10);
    final gestures = PushGestures(clock: () => now);
    expect(gestures.accept('reply|Oui|m1'), isTrue);
    expect(gestures.accept('reply|Oui|m1'), isFalse);
    expect(gestures.accept('reply|Oui|m2'), isTrue);
    now = now.add(const Duration(seconds: 30));
    expect(gestures.accept('reply|Oui|m2'), isTrue);
  });

  test('boutons sans ouvrir l’app : reçus par les trois apps (spec 118)', () {
    for (final app in ['client', 'vendor', 'delivery']) {
      final manifest = File(
        '../../../apps/dym_$app/android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();
      expect(
        manifest,
        contains('flutterlocalnotifications.ActionBroadcastReceiver'),
        reason: app,
      );
    }
  });

  test('libellés gardés et relus', () {
    const labels = PushLabels(accept: 'Accept', decline: 'Decline');
    final back = PushLabels.fromJson(labels.toJson());
    expect(back.accept, 'Accept');
    expect(back.decline, 'Decline');
    const channels = PushChannels(calls: 'Calls');
    expect(PushChannels.fromJson(channels.toJson()).calls, 'Calls');
    expect(channels.nameOf(PushChannels.callsId), 'Calls');
  });
}
