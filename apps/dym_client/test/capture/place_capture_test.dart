@Tags(['golden'])
library;

import 'package:dym_auth/dym_auth.dart';
import 'package:dym_auth/testing.dart';
import 'package:dym_client/features/cart/addresses/address_form_view.dart';
import 'package:dym_client/features/discovery/home/discovery_home_view.dart';
import 'package:dym_client/features/discovery/testing.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_map/dym_map.dart';
import 'package:dym_models/dym_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/cart_fixtures.dart';
import '../support/discovery_fixtures.dart';
import 'capture.dart';

/// Lieu de livraison (spec 117) : entrée, carte, feuille de l'accueil,
/// panier non livré, aucune boutique, adresse d'un proche.
const _mum = CustomerAddress(
  id: 'mum',
  kind: AddressKind.other,
  zoneId: 'agoe',
  zoneName: 'Agoè',
  cityName: 'Lomé',
  countryCode: 'TG',
  landmark: 'Face à la boulangerie',
  phone: '+228 91 22 33 44',
  latitude: 6.23,
  longitude: 1.2,
  recipientName: 'Maman Adjo',
);

void _noop([Object? _]) {}

void main() {
  setUp(() => DymMap.engine = FakeMapEngine());

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder.first);
    await tester.tap(finder.first);
    await tester.pumpAndSettle();
  }

  Widget home(MemoryDiscoveryService service) => Scaffold(
    body: DiscoveryHomeView(
      service: service,
      firstName: 'Awa',
      onSearch: _noop,
      onOpenStore: _noop,
      savedPlaces: () async => const Ok([homeAddress, _mum]),
    ),
  );

  testWidgets('feuille « On livre où ? »', (tester) async {
    await capture(
      tester,
      'lieu_feuille',
      home(memoryDiscovery(photos: capturePhoto)),
      before: (t) => tap(t, find.textContaining('Bè, Lomé')),
    );
  });

  testWidgets('position refusée', (tester) async {
    await capture(
      tester,
      'lieu_refuse',
      home(
        memoryDiscovery(
          photos: capturePhoto,
          places: MemoryPlaceFinder(
            position: const Err(ForbiddenFailure('refusée')),
          ),
        ),
      ),
      before: (t) async {
        await tap(t, find.textContaining('Bè, Lomé'));
        await tap(t, find.text('Utiliser ma position'));
      },
    );
  });

  testWidgets('panier non livré', (tester) async {
    await capture(
      tester,
      'lieu_panier',
      home(
        memoryDiscovery(photos: capturePhoto)
          ..unserved = const [
            UnservedStore(id: 'esi', name: "Les jus d'Esi", itemCount: 3),
          ],
      ),
      before: (t) async {
        await tap(t, find.textContaining('Bè, Lomé'));
        await tap(t, find.text('Utiliser ma position'));
      },
    );
  });

  testWidgets('aucune boutique', (tester) async {
    await capture(
      tester,
      'lieu_aucune',
      home(memoryDiscovery(photos: capturePhoto)..nearbyOnly = true),
    );
  });

  testWidgets('carte', (tester) async {
    await capture(
      tester,
      'lieu_carte',
      PlaceMapView(finder: MemoryPlaceFinder()),
      before: (t) => t.pumpAndSettle(),
    );
  });

  testWidgets('adresse d’un proche', (tester) async {
    await capture(
      tester,
      'lieu_proche',
      AddressFormView(
        service: memoryCart(addresses: const [homeAddress, _mum]),
        initial: _mum,
        onDone: _noop,
      ),
    );
  });

  testWidgets('nouvelle adresse', (tester) async {
    await capture(
      tester,
      'lieu_adresse',
      AddressFormView(service: memoryCart(), onDone: _noop),
    );
  });
}
