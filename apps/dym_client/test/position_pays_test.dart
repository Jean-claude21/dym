import 'package:dym_auth/testing.dart';
import 'package:dym_client/features/discovery/discovery_viewmodels.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/discovery_fixtures.dart';

const _rouen = DeliveryPlace(
  zoneId: 'rouen-centre',
  countryCode: 'FR',
  latitude: 49.44,
  longitude: 1.09,
  name: 'Centre',
  city: 'Rouen',
);

void main() {
  test('ailleurs que le profil : proposé, sans rien demander', () async {
    final finder = MemoryPlaceFinder(place: _rouen);
    final service = memoryDiscovery(places: finder);
    final vm = DiscoveryHomeViewModel(service: service);
    await vm.load();
    await vm.suggestOnStart();
    expect(finder.calls.first, 'locate:silent');
    expect(vm.suggestion?.city, 'Rouen');
    await vm.choosePlace(vm.suggestion!);
    expect(service.moves, ['FR:rouen-centre']);
    expect(vm.suggestion, isNull);

    // Lieu choisi exprès : jamais remis en cause.
    finder.calls.clear();
    final later = DiscoveryHomeViewModel(service: service);
    await later.load();
    await later.suggestOnStart();
    expect(finder.calls, isEmpty);
  });

  test('même ville ou position non autorisée : rien à proposer', () async {
    for (final finder in [
      MemoryPlaceFinder(),
      MemoryPlaceFinder(
        place: _rouen,
        position: const Err(ForbiddenFailure('refusée')),
      ),
    ]) {
      final vm = DiscoveryHomeViewModel(
        service: memoryDiscovery(places: finder),
      );
      await vm.load();
      await vm.suggestOnStart();
      expect(vm.suggestion, isNull);
    }
  });
}
