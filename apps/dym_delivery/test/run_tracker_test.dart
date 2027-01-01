import 'dart:async';

import 'package:dym_delivery/features/missions/run_tracker.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<StreamController<GeoPoint>> gps;
  late List<GeoPoint> sent;
  late bool network;
  late int checks;
  late RunTracker tracker;
  var now = DateTime(2027, 1, 1, 9);

  Future<void> point(double latitude, {int after = 0}) async {
    now = now.add(Duration(seconds: after));
    gps.last.add(GeoPoint(latitude, 1.2));
    await Future<void>.delayed(Duration.zero);
  }

  setUp(() {
    gps = [];
    sent = [];
    network = true;
    checks = 0;
    tracker = RunTracker(
      watch: () {
        gps.add(StreamController<GeoPoint>());
        return gps.last.stream;
      },
      send: (p) async {
        if (network) sent.add(p);
        return network;
      },
      onCheck: () async => checks++,
      now: () => now,
    );
  });

  test('premier point envoyé tout de suite, puis un toutes les 30 s', () async {
    tracker.follow(active: true);
    await point(6.1);
    await point(6.2, after: 10);
    await point(6.3, after: 20);
    expect(sent.map((p) => p.latitude), [6.1, 6.3]);
  });

  test('un seul GPS ouvert pour toute la course, éteint à la fin', () async {
    for (var i = 0; i < 5; i++) {
      tracker.follow(active: true);
    }
    expect(gps, hasLength(1));
    await point(6.1);
    tracker.follow(active: false);
    await Future<void>.delayed(Duration.zero);
    expect(gps.single.hasListener, isFalse);
    await point(6.2, after: 60);
    expect(sent, hasLength(1));
  });

  test('sans réseau : le point suivant est essayé aussitôt', () async {
    network = false;
    tracker.follow(active: true);
    await point(6.1);
    network = true;
    await point(6.2, after: 10);
    expect(sent.single.latitude, 6.2);
  });

  test(
    'courses relues toutes les 5 min : une annulation arrête tout',
    () async {
      tracker.follow(active: true);
      await point(6.1, after: 60);
      expect(checks, 0);
      await point(6.2, after: 240);
      expect(checks, 1);
    },
  );

  testWidgets('GPS éteint : nouvel essai 30 s plus tard, sauf course finie', (
    tester,
  ) async {
    tracker.follow(active: true);
    gps.last.addError(StateError('éteint'));
    await tester.pump();
    await tester.pump(RunTracker.retryAfter);
    expect(gps, hasLength(2));
    gps.last.addError(StateError('éteint'));
    await tester.pump();
    tracker.follow(active: false);
    await tester.pump(RunTracker.retryAfter * 2);
    expect(gps, hasLength(2));
  });
}
