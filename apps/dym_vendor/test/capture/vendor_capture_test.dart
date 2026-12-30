@Tags(['golden'])
library;

import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:dym_vendor/features/catalog/editor/product_editor_view.dart';
import 'package:dym_vendor/features/catalog/import/import_products_view.dart';
import 'package:dym_vendor/features/catalog/products/products_view.dart';
import 'package:dym_vendor/features/catalog/testing.dart';
import 'package:dym_vendor/features/dashboard/dashboard_service.dart';
import 'package:dym_vendor/features/dashboard/dashboard_view.dart';
import 'package:dym_vendor/features/orders/new_order_alert.dart';
import 'package:dym_vendor/features/orders/orders_views.dart';
import 'package:dym_vendor/features/orders/testing.dart';
import 'package:dym_vendor/features/store/my_store/my_store_view.dart';
import 'package:dym_vendor/features/store/open_tile/store_open_tile.dart';
import 'package:dym_vendor/features/till/qr_charge_view.dart';
import 'package:dym_vendor/features/till/till_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/catalog_fixtures.dart';
import '../support/store_fixtures.dart';

/// Captures de contrôle de la vendeuse (design « Épuré », planche 04).
Future<void> _capture(
  WidgetTester tester,
  String name,
  Widget child, {
  Size size = const Size(412, 915),
}) async {
  tester.view
    ..physicalSize = size * 2
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: DymTheme.light(),
      locale: const Locale('fr'),
      localizationsDelegates: DymLocalizations.localizationsDelegates,
      supportedLocales: DymLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          devicePixelRatio: 2,
          disableAnimations: true,
          padding: const EdgeInsets.only(top: 24, bottom: 16),
        ),
        child: Builder(
          builder: (context) {
            final l10n = DymLocalizations.of(context);
            return DymAdaptiveScaffold(
              currentIndex: 0,
              onDestinationSelected: (_) {},
              destinations: [
                DymNavItem(icon: Icons.today_outlined, label: l10n.navToday),
                DymNavItem(
                  icon: Icons.receipt_long_outlined,
                  label: l10n.navOrders,
                ),
                DymNavItem(
                  icon: Icons.grid_view_outlined,
                  label: l10n.navCatalog,
                ),
                DymNavItem(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: l10n.chatMessagesTitle,
                ),
                DymNavItem(
                  icon: Icons.storefront_outlined,
                  label: l10n.navStore,
                ),
              ],
              body: child,
            );
          },
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 600));
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

class _Dashboard implements DashboardService {
  @override
  Future<Result<VendorInsights>> insights(DashboardPeriod period) async =>
      const Ok(VendorInsights(currencyCode: 'XOF'));

  @override
  Stream<LiveSignal> get live => const Stream.empty();

  @override
  Future<Result<CountryConfig>> countryConfig() async => Ok(togoConfig());

  @override
  Future<Result<VendorDashboard>> summary(DashboardPeriod period) async => Ok(
    VendorDashboard(
      period: period,
      currencyCode: 'XOF',
      revenueMinor: 18450,
      orderCount: 9,
      pendingPayments: 2,
      pendingOrders: 3,
      activeOrders: 2,
      outOfStock: 2,
      criticalNotifications: 0,
      previousRevenueMinor: 16400,
      previousOrderCount: 8,
      respondBy: DateTime.utc(2026, 11, 11, 12, 35),
    ),
  );

  @override
  Future<Result<int>> unreadMessages() async => const Ok(4);
}

/// Accueil poussé (spec 098) : tendance, clientes, produits, stock.
class _DashboardPlus extends _Dashboard {
  @override
  Future<Result<VendorInsights>> insights(DashboardPeriod period) async {
    const sales = [12000, 18500, 9000, 21000, 15500, 26000, 17000];
    return Ok(
      VendorInsights(
        currencyCode: 'XOF',
        days: [
          for (var i = 0; i < 7; i++)
            InsightDay(
              day: DateTime.utc(2026, 11, 10 + i),
              revenueMinor: sales[i],
              orders: 3 + i,
            ),
        ],
        orderCount: 42,
        averageBasketMinor: 2850,
        customers: 27,
        newCustomers: 6,
        returningCustomers: 21,
        topProducts: const [
          TopProduct(
            productId: 'p1',
            name: 'Tomates',
            quantity: 38,
            revenueMinor: 19000,
          ),
          TopProduct(
            productId: 'p2',
            name: 'Gombo',
            quantity: 22,
            revenueMinor: 8800,
          ),
        ],
        loyalCustomers: const [
          LoyalCustomer(firstName: 'Awa', orders: 7),
          LoyalCustomer(firstName: 'Mia', orders: 4),
        ],
        lowStock: const [
          LowStockItem(
            productId: 'p2',
            name: 'Gombo',
            variant: 'le tas',
            stock: 2,
          ),
        ],
      ),
    );
  }
}

class _Till implements TillService {
  @override
  Future<Result<CountryConfig>> countryConfig() async => Ok(togoConfig());

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

VendorOrder _order(
  String id,
  String name,
  int total, {
  OrderStatus status = OrderStatus.pending,
  OrderCourier? courier,
}) => VendorOrder(
  id: id,
  createdAt: DateTime.utc(2026, 11, 11, 12, 15),
  status: status,
  courier: courier,
  fulfillment: Fulfillment.delivery,
  currencyCode: 'XOF',
  subtotalMinor: total - 500,
  deliveryFeeMinor: 500,
  totalMinor: total,
  itemCount: 3,
  customerFirstName: name,
  zoneName: 'Bè',
  paymentStatus: PaymentStatus.cashOnDelivery,
  paymentMethod: PaymentMethod.fromJson(const {
    'id': 'cash',
    'country_code': 'TG',
    'provider_code': 'cash',
    'label': {'fr': 'Cash à la livraison'},
  }),
  items: const [
    OrderLine(
      productId: 'p1',
      variantId: 'v1',
      name: 'Tomates',
      unitLabel: LocalizedText({'fr': '2 kg'}),
      unitPriceMinor: 600,
      quantity: 2,
      amountMinor: 1200,
    ),
    OrderLine(
      productId: 'p2',
      variantId: 'v2',
      name: 'Oignons',
      unitLabel: LocalizedText({'fr': '1 kg'}),
      unitPriceMinor: 750,
      quantity: 1,
      amountMinor: 750,
    ),
  ],
  delivery: const VendorOrderDelivery(
    zoneName: 'Bè',
    cityName: 'Lomé',
    landmark: 'Portail bleu après la pharmacie',
    phone: '+228 90 00 00 00',
  ),
);

/// Six minutes après la commande : 14 min pour répondre.
DateTime _respondClock() => DateTime.utc(2026, 11, 11, 12, 21);

MemoryOrdersService _orders() => MemoryOrdersService(
  config: togoConfig(),
  orders: [_order('o1', 'Awa', 3450), _order('o2', 'Mariama', 2500)],
);

void main() {
  testWidgets('aujourdhui', (t) async {
    await _capture(
      t,
      'aujourdhui',
      DashboardView(
        service: _Dashboard(),
        greeting: 'Bonjour Fatou',
        openTile: StoreOpenTile(service: memoryStores(initial: openStore())),
        onOrders: () {},
        onProducts: () {},
        onMessages: () {},
        onCharge: () {},
        onTill: () {},
      ),
    );
  });
  testWidgets('aujourdhui plus', (t) async {
    await _capture(
      t,
      'aujourdhui_plus',
      DashboardView(
        service: _DashboardPlus(),
        greeting: 'Bonjour Fatou',
        openTile: StoreOpenTile(service: memoryStores(initial: openStore())),
        onOrders: () {},
        onProducts: () {},
        onCharge: () {},
        onTill: () {},
      ),
      size: const Size(412, 1900),
    );
  });
  testWidgets('commandes', (t) async {
    await _capture(
      t,
      'commandes',
      OrdersView(service: _orders(), onOpen: (_) {}, clock: _respondClock),
    );
  });
  testWidgets('import', (t) async {
    await _capture(
      t,
      'import_produits',
      ImportProductsView(
        service: MemoryCatalogService(config: togoConfig()),
        onBack: () {},
      ),
    );
  });
  testWidgets('nouvelle commande', (t) async {
    final order = (await _orders().order('o1')).valueOrNull!;
    await _capture(
      t,
      'nouvelle_commande',
      NewOrderAlert(
        order: order,
        amount: '3 450 F CFA',
        othersWaiting: 1,
        clock: _respondClock,
        ring: false,
      ),
    );
  });
  testWidgets('commande', (t) async {
    await _capture(
      t,
      'commande',
      OrderDetailView(
        service: _orders(),
        orderId: 'o1',
        onBack: () {},
        onCall: (_) {},
        clock: _respondClock,
      ),
    );
  });
  // Commande prête confiée à un livreur DYM (spec 068).
  testWidgets('commande livreur', (t) async {
    await _capture(
      t,
      'commande_livreur',
      OrderDetailView(
        service: MemoryOrdersService(
          config: togoConfig(),
          orders: [
            _order(
              'o3',
              'Awa',
              3450,
              status: OrderStatus.ready,
              courier: const OrderCourier(
                name: 'Kofi',
                phone: '+228 90 11 22 33',
                isDym: true,
              ),
            ),
          ],
        ),
        orderId: 'o3',
        onBack: () {},
      ),
    );
  });
  testWidgets('catalogue', (t) async {
    await _capture(
      t,
      'catalogue',
      ProductsView(
        service: memoryCatalog(),
        onEdit: (_) async {},
        onCategories: () async {},
      ),
    );
  });
  testWidgets('boutique', (t) async {
    await _capture(
      t,
      'boutique',
      MyStoreView(
        service: memoryStores(initial: openStore()),
        // Portrait de la propriétaire (spec 113).
        uploadPortrait: (_) async => const Ok(null),
        onEdit: (_) async {},
        onMoney: ({till = true, courierCash = true}) {},
        onShare: () {},
        onContents: () {},
        onBroadcast: () {},
        onWholesale: () {},
        onStaff: () {},
        onCouriers: () {},
        onGroupOffers: () {},
        onReviews: () {},
        onAccount: () {},
      ),
    );
  });
  testWidgets('encaisser', (t) async {
    await _capture(
      t,
      'encaisser',
      QrChargeView(service: _Till(), onDone: () {}),
    );
  });
  testWidgets('éditeur', (t) async {
    await _capture(
      t,
      'editeur',
      ProductEditorView(
        service: memoryCatalog(),
        product: esiProducts().first,
        onDone: (_) {},
        onCancel: () {},
      ),
      size: const Size(412, 1500),
    );
  });
  testWidgets('nouveau produit', (t) async {
    Widget view() => ProductEditorView(
      service: memoryCatalog(products: const []),
      initialSource: PhotoSource.camera,
      onDone: (_) {},
      onCancel: () {},
    );
    await _capture(t, 'nouveau_produit', view());
    await t.tap(find.text('Continuer'));
    await t.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/nouveau_produit_prix.png'),
    );
    await t.tap(find.text('Catégorie de ma boutique'));
    await t.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/nouveau_produit_choix.png'),
    );
  });
}
