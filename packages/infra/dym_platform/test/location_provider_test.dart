import 'dart:async';

import 'package:dym_core/dym_core.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';

/// Téléphone simulé : ne répond qu'aux précisions de [answers].
class _Phone extends GeolocatorPlatform {
  Map<LocationAccuracy, Position> answers = {};
  Position? last;
  LocationPermission permission = LocationPermission.whileInUse;
  final asked = <LocationAccuracy>[];
  final streamed = <LocationSettings?>[];

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async => permission;

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    final accuracy = locationSettings!.accuracy;
    asked.add(accuracy);
    return answers[accuracy] ?? (throw TimeoutException('rien'));
  }

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) {
    streamed.add(locationSettings);
    return Stream.fromIterable([_at(6.1), _at(6.2)]);
  }

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => last;
}

Position _at(double latitude) => Position(
  latitude: latitude,
  longitude: 1.2,
  timestamp: DateTime(2026, 12, 31),
  accuracy: 5,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

void main() {
  late _Phone phone;
  const provider = PluginLocationProvider();

  setUp(() => GeolocatorPlatform.instance = phone = _Phone());

  test('point exact demandé en premier (spec 117)', () async {
    phone.answers = {LocationAccuracy.high: _at(6.15)};
    expect((await provider.current()).valueOrNull?.latitude, 6.15);
    expect(phone.asked, [LocationAccuracy.high]);
  });

  test('GPS muet : réseau, puis dernier point connu', () async {
    phone
      ..answers = {LocationAccuracy.medium: _at(6.2)}
      ..last = _at(6.3);
    expect((await provider.current()).valueOrNull?.latitude, 6.2);
    phone.answers = {};
    expect((await provider.current()).valueOrNull?.latitude, 6.3);
  });

  test('rien ne répond : introuvable, pas « refusée »', () async {
    final failure = (await provider.current()).failureOrNull;
    expect(failure, isNotNull);
    expect(failure, isNot(isA<ForbiddenFailure>()));
  });

  test('refusée : rien n’est demandé au GPS', () async {
    phone.permission = LocationPermission.denied;
    expect((await provider.current()).failureOrNull, isA<ForbiddenFailure>());
    expect(phone.asked, isEmpty);
  });

  test('geste de l’app : point récent, GPS jamais allumé (spec 121)', () async {
    phone
      ..answers = {
        LocationAccuracy.high: _at(6.15),
        LocationAccuracy.medium: _at(6.2),
      }
      ..last = _at(6.3);
    Future<double?> silent(Duration age) async => (await PluginLocationProvider(
      clock: () => DateTime(2026, 12, 31).add(age),
    ).current(ask: false)).valueOrNull?.latitude;

    expect(await silent(const Duration(minutes: 5)), 6.3);
    expect(phone.asked, isEmpty);
    // Trop vieux : le réseau, toujours sans GPS.
    expect(await silent(const Duration(hours: 2)), 6.2);
    expect(phone.asked, [LocationAccuracy.medium]);
  });

  const notice = LocationNotice(title: 'Course', text: 'Suivi', channel: 'c');

  test('suivi continu : un seul GPS ouvert, points dans l’ordre', () async {
    final points = await provider.watch(notice: notice).toList();
    expect(points.map((p) => p.latitude), [6.1, 6.2]);
    expect(phone.streamed, hasLength(1));
    expect(phone.asked, isEmpty);
  });

  test('suivi continu refusé : erreur, GPS jamais ouvert', () async {
    phone.permission = LocationPermission.deniedForever;
    await expectLater(
      provider.watch(notice: notice),
      emitsError(isA<PermissionDeniedException>()),
    );
    expect(phone.streamed, isEmpty);
  });
}
