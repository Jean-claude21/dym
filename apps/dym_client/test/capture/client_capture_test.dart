@Tags(['golden'])
library;

import 'package:dym_auth/dym_auth.dart';
import 'package:dym_client/app/app.locator.dart';
import 'package:dym_client/features/cart/cart/cart_view.dart';
import 'package:dym_client/features/content/content_service.dart';
import 'package:dym_client/features/favorites/favorites_service.dart';
import 'package:dym_client/features/favorites/testing.dart';
import 'package:dym_client/features/group_buy/group_buy_view.dart';
import 'package:dym_client/features/orders/testing.dart';
import 'package:dym_client/ui/navigation.dart';
import 'package:dym_client/ui/views/home/home_view.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_data/dym_data.dart';
import 'package:dym_models/dym_models.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/cart_fixtures.dart';
import '../support/discovery_fixtures.dart';
import 'capture.dart';

/// Captures de contrôle de la cliente (design « Épuré ») : 412 × 915, ×2.
class _Auth implements AuthService {
  @override
  AccountApp get app => AccountApp.client;

  @override
  String? get email => 'awa.mensah@gmail.com';

  @override
  Me? me = const Me(
    userId: 'u1',
    roles: {UserRole.client},
    profile: Profile(
      userId: 'u1',
      firstName: 'Awa',
      countryCode: 'TG',
      locale: 'fr',
      zoneId: 'z',
    ),
  );

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Nav implements AppNavigator {
  @override
  Object? noSuchMethod(Invocation invocation) => null;
}

MemoryOrdersService _orders() =>
    MemoryOrdersService(
        config: togoConfig(),
        orders: [
          CustomerOrder(
            id: 'o1',
            purchaseId: 'pu-o1',
            status: OrderStatus.preparing,
            fulfillment: Fulfillment.delivery,
            createdAt: DateTime.utc(2026, 11, 11, 10),
            currencyCode: 'XOF',
            totalMinor: 3450,
            subtotalMinor: 2950,
            deliveryFeeMinor: 500,
            itemCount: 1,
            etaAt: DateTime.utc(2026, 11, 11, 12, 40),
            store: const OrderStoreRef(
              id: 's1',
              name: 'Chez Fatou',
              origin: 'magasin',
            ),
            courier: const OrderCourier(
              name: 'Kossi',
              phone: '+228 90 11 22 33',
            ),
          ),
        ],
      )
      // Code de remise au livreur (spec 042).
      ..handoverCodes['o1'] = '4821';

/// Stories du quartier : photo du jour de trois boutiques.
List<StoryGroup> _stories() => [
  for (final (i, (name, origin, key)) in const [
    ("Étal d'Akossiwa", 'marche', 'tomates'),
    ('Chez Fatou', 'magasin', 'gombo'),
    ("Les jus d'Esi", 'maison', 'bissap'),
    ('Étal de Kodjo', 'marche', 'cover'),
  ].indexed)
    StoryGroup(
      store: ContentStore(id: 's$i', name: name, origin: origin),
      stories: [
        ContentItem(
          id: 'st$i',
          kind: ContentKind.story,
          mediaKey: key,
          isVideo: false,
          createdAt: DateTime.utc(2026, 11, 11, 7),
        ),
      ],
    ),
];

/// Achat groupé ouvert près d'Awa (spec 051).
class _Groups implements GroupBuyService {
  @override
  ImageProvider photo(String objectKey) => capturePhoto(objectKey);

  @override
  Future<Result<CountryConfig>> countryConfig() async => Ok(togoConfig());

  @override
  Future<Result<List<GroupOffer>>> near() async => Ok([
    GroupOffer(
      id: 'g1',
      storeId: 's1',
      storeName: 'Chez Fatou',
      productId: 'p1',
      productName: 'Tomates fraîches',
      variantId: 'v1',
      groupPriceMinor: 400,
      priceMinor: 500,
      minQuantity: 10,
      closesAt: DateTime(2026, 11, 13, 18),
      status: 'open',
      committed: 7,
      members: 4,
      photoKey: 'tomates',
    ),
  ]);

  @override
  Future<Result<GroupOffer>> join(GroupOffer offer, int quantity) async =>
      Ok(offer);
}

void main() {
  // Favoris et achats groupés : lus par l'accueil et le Marché via le locator.
  setUp(() {
    locator
      ..registerSingleton<FavoritesService>(
        MemoryFavoritesService(
          favoriteProducts: [for (final p in products().skip(2)) p.item],
        ),
      )
      ..registerSingleton<GroupBuyService>(_Groups());
  });
  tearDown(() {
    locator
      ..unregister<FavoritesService>()
      ..unregister<GroupBuyService>();
  });

  HomeView home(ClientTab tab) {
    final discovery =
        memoryDiscovery(
            photos: capturePhoto,
            flags: const [FeatureFlag(key: 'intent_copilot', isEnabled: true)],
          )
          // Fil réaliste : dernière commande, demandés, nouveautés.
          ..feed = HomeFeed(
            // Racheter (spec 113) : seuls les produits disponibles.
            lastOrder: LastOrder(
              orderId: 'o0',
              storeName: 'Étal de Kodjo',
              itemCount: 4,
              items: [
                for (final p in products())
                  if (p.item.available) p.item,
              ],
            ),
            popular: [for (final p in products()) p.item],
            fresh: [for (final p in products().reversed) p.item],
          );
    return HomeView(
      service: _Auth(),
      discovery: discovery,
      content: MemoryContentService(discovery: discovery, groups: _stories()),
      navigator: _Nav(),
      orders: _orders(),
      initialTab: tab,
    );
  }

  testWidgets('accueil', (t) => capture(t, 'accueil', home(ClientTab.home)));
  testWidgets(
    'accueil bas',
    (t) => capture(t, 'accueil_bas', home(ClientTab.home), scroll: 800),
  );
  testWidgets(
    'accueil boutiques',
    (t) => capture(t, 'accueil_boutiques', home(ClientTab.home), scroll: 4000),
  );
  testWidgets('marché', (t) => capture(t, 'marche', home(ClientTab.market)));
  testWidgets('moi', (t) => capture(t, 'moi', home(ClientTab.me)));
  testWidgets(
    'moi bas',
    (t) => capture(t, 'moi_bas', home(ClientTab.me), scroll: 800),
  );
  testWidgets('panier bas', (t) async {
    await capture(
      t,
      'panier_bas',
      CartPageView(
        service: memoryCart(photos: capturePhoto, withWallet: true),
        wallet: () async => const Ok(
          Wallet(
            currencyCode: 'XOF',
            balanceMinor: 12500,
            simulatedTopup: false,
            pockets: [],
            movements: [],
          ),
        ),
        onDelivery: () {},
        onOrdered: (_) {},
        onBrowse: () {},
      ),
      scroll: 900,
    );
  });
  testWidgets('panier', (t) async {
    await capture(
      t,
      'panier',
      CartPageView(
        service: memoryCart(photos: capturePhoto, withWallet: true),
        wallet: () async => const Ok(
          Wallet(
            currencyCode: 'XOF',
            balanceMinor: 12500,
            simulatedTopup: false,
            pockets: [],
            movements: [],
          ),
        ),
        onDelivery: () {},
        onOrdered: (_) {},
        onBrowse: () {},
      ),
    );
  });
}
