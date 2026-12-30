@Tags(['golden'])
library;

import 'package:dym_chat/dym_chat.dart';
import 'package:dym_client/features/cart/addresses/addresses_view.dart';
import 'package:dym_client/features/cart/cart/cart_view.dart';
import 'package:dym_client/features/cart/delivery/delivery_view.dart';
import 'package:dym_client/features/cart/sent/order_sent_view.dart';
import 'package:dym_client/features/discovery/aisle/aisle_view.dart';
import 'package:dym_client/features/discovery/product/product_page_view.dart';
import 'package:dym_client/features/discovery/search/search_view.dart';
import 'package:dym_client/features/discovery/store/store_page_view.dart';
import 'package:dym_client/features/favorites/favorites_views.dart';
import 'package:dym_client/features/favorites/testing.dart';
import 'package:dym_client/features/inbox/inbox_view.dart';
import 'package:dym_client/features/orders/orders_views.dart';
import 'package:dym_client/features/orders/testing.dart';
import 'package:dym_client/features/spaces/spaces_views.dart';
import 'package:dym_client/features/spaces/testing.dart';
import 'package:dym_client/features/wallet/testing.dart';
import 'package:dym_client/features/wallet/wallet_view.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_models/dym_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/cart_fixtures.dart';
import '../support/discovery_fixtures.dart';
import 'capture.dart';

final _cash = PaymentMethod.fromJson(const {
  'id': 'cash',
  'country_code': 'TG',
  'provider_code': 'cash',
  'label': {'fr': 'Cash à la livraison', 'en': 'Cash on delivery'},
});

CustomerOrder _order(
  String id,
  OrderStatus status,
  String store, {
  OrderCourier? courier,
}) => copyOrder(
  CustomerOrder(
    courier: courier,
    id: id,
    purchaseId: 'pu-$id',
    status: OrderStatus.pending,
    fulfillment: Fulfillment.delivery,
    createdAt: DateTime.utc(2026, 11, 10, 10),
    currencyCode: 'XOF',
    totalMinor: 2300,
    subtotalMinor: 1800,
    deliveryFeeMinor: 500,
    itemCount: 4,
    photoKeys: const ['bissap', 'tomate'],
    etaAt: DateTime.utc(2026, 11, 10, 11, 30),
    store: OrderStoreRef(id: 's-$id', name: store, origin: 'maison'),
    paymentMethod: _cash,
    items: const [
      OrderLine(
        productId: 'p1',
        variantId: 'v1',
        name: 'Jus de bissap',
        variantLabel: '50 cl',
        unitPriceMinor: 400,
        quantity: 2,
        amountMinor: 800,
        photoKey: 'bissap',
      ),
      OrderLine(
        productId: 'p2',
        variantId: 'v2',
        name: 'Tomates fraîches',
        unitPriceMinor: 500,
        quantity: 2,
        amountMinor: 1000,
        photoKey: 'tomate',
      ),
    ],
    history: [
      if (status != OrderStatus.pending)
        OrderStatusEvent(
          toStatus: OrderStatus.accepted,
          actorRole: 'vendor',
          occurredAt: DateTime.utc(2026, 11, 10, 10, 5),
        ),
    ],
  ),
  status: status,
);

AppNotification _notif(String id, String kind, {bool read = false}) =>
    AppNotification(
      id: id,
      kind: kind,
      category: kind.startsWith('payment')
          ? NotificationCategory.payments
          : NotificationCategory.orders,
      orderId: 'o1',
      params: const {'store_name': "Les jus d'Esi"},
      readAt: read ? DateTime.utc(2026, 11, 10, 9) : null,
      createdAt: DateTime.utc(2026, 11, 10, 10, 50),
    );

MemoryOrdersService _orders() => MemoryOrdersService(
  config: togoConfig(),
  photos: capturePhoto,
  orders: [
    _order('o1', OrderStatus.preparing, "Les jus d'Esi"),
    _order('o2', OrderStatus.accepted, "Étal d'Akossiwa"),
    _order('o3', OrderStatus.delivered, "Étal d'Akossiwa"),
    _order('o4', OrderStatus.cancelled, 'Chez Afi'),
    _order(
      'o5',
      OrderStatus.outForDelivery,
      "Les jus d'Esi",
      courier: OrderCourier(
        name: 'Kofi',
        phone: '+000 90 11 22 33',
        assignedAt: DateTime.utc(2026, 11, 10, 10, 40),
        isDym: true,
      ),
    ),
  ],
  notifications: [
    _notif('n1', 'payment_succeeded'),
    _notif('n2', 'order_preparing'),
    _notif('n3', 'order_delivered', read: true),
  ],
);

void _noop() {}

void main() {
  testWidgets('rayon', (t) async {
    await capture(
      t,
      'rayon',
      AisleView(
        service: memoryDiscovery(photos: capturePhoto),
        categoryId: 'legumes',
        onBack: _noop,
        onSearch: _noop,
        onOpenProduct: (_) {},
      ),
    );
  });
  testWidgets('boutique', (t) async {
    await capture(
      t,
      'boutique',
      StorePageView(
        service: memoryDiscovery(photos: capturePhoto),
        storeId: 'esi',
        onBack: _noop,
        onOpenProduct: (_) {},
        // Comme dans l'app : favori, écrire, avis.
        favorites: MemoryFavoritesService(),
        onMessage: _noop,
        onReviews: _noop,
      ),
    );
  });
  testWidgets('produit', (t) async {
    await capture(
      t,
      'produit',
      ProductPageView(
        service: memoryDiscovery(photos: capturePhoto),
        productId: 'bissap',
        onBack: _noop,
        onOpenStore: (_) {},
        onOpenProduct: (_) {},
        // Achat groupé ouvert sur ce produit (F2).
        groupOffers: () async => Ok([
          GroupOffer(
            id: 'g1',
            storeId: 'esi',
            storeName: "Les jus d'Esi",
            productId: 'bissap',
            productName: 'Jus de bissap',
            variantId: 'v50',
            groupPriceMinor: 350,
            priceMinor: 400,
            minQuantity: 10,
            closesAt: DateTime(2026, 11, 13, 18),
            status: 'open',
            committed: 6,
            members: 3,
          ),
        ]),
        onGroupOffer: _noop,
      ),
    );
  });
  testWidgets('recherche', (t) async {
    await capture(
      t,
      'recherche',
      SearchView(
        // Les plus demandés près d'elle, proposés avant la saisie (Q1).
        service: memoryDiscovery(photos: capturePhoto)
          ..feed = HomeFeed(popular: [for (final p in products()) p.item]),
        onBack: _noop,
        onOpenProduct: (_) {},
        onOpenStore: (_) {},
        debounce: Duration.zero,
      ),
    );
  });
  testWidgets('livraison', (t) async {
    await capture(
      t,
      'livraison',
      // Feuille du bas posée sur le panier, comme dans l'app.
      Stack(
        children: [
          CartPageView(
            service: memoryCart(photos: capturePhoto),
            onDelivery: _noop,
            onOrdered: (_) {},
            onBrowse: _noop,
          ),
          const ModalBarrier(color: Colors.black54),
          Align(
            alignment: Alignment.bottomCenter,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
              child: DeliveryView(
                service: memoryCart(),
                onBack: _noop,
                onAddAddress: () async => false,
              ),
            ),
          ),
        ],
      ),
    );
  });
  testWidgets('adresses', (t) async {
    await capture(
      t,
      'adresses',
      AddressesView(
        service: memoryCart(),
        onBack: _noop,
        onEdit: (_) async => false,
      ),
    );
  });
  testWidgets('commande envoyée', (t) async {
    final purchase = (await memoryCart().placeOrder()).valueOrNull!;
    await capture(
      t,
      'commande_envoyee',
      OrderSentView(
        service: memoryCart(),
        purchase: purchase,
        onHome: _noop,
        onTrack: _noop,
      ),
    );
  });
  testWidgets('mes commandes', (t) async {
    await capture(
      t,
      'mes_commandes',
      MyOrdersView(
        service: _orders(),
        onOpen: (_) {},
        onNotifications: _noop,
        onBack: _noop,
        onReordered: _noop,
      ),
    );
  });
  testWidgets('suivi', (t) async {
    await capture(
      t,
      'suivi',
      TrackingView(
        service: _orders(),
        orderId: 'o1',
        onBack: _noop,
        onChat: (_) {},
        onReport: (_, _) async => false,
        clock: () => DateTime.utc(2026, 11, 10, 10, 50),
      ),
    );
  });
  testWidgets('suivi en route', (t) async {
    await capture(
      t,
      'suivi_en_route',
      TrackingView(
        service: _orders()..handoverCodes['o5'] = '4827',
        orderId: 'o5',
        onBack: _noop,
        onChat: (_) {},
        onCall: (_) {},
        onReport: (_, _) async => false,
        clock: () => DateTime.utc(2026, 11, 10, 11, 10),
      ),
    );
  });
  for (final (tab, name) in const [
    (0, 'boite_messages'),
    (1, 'boite_notifs'),
  ]) {
    testWidgets('boîte de réception $tab', (t) async {
      await capture(
        t,
        name,
        InboxView(
          orders: _orders(),
          chat: MemoryChatService.demo(
            role: ChatRole.client,
            config: togoConfig(),
          ),
          onBack: _noop,
          onOpenConversation: (_) {},
          onOpenOrder: (_) {},
          initialTab: tab,
          clock: () => DateTime.utc(2026, 11, 10, 11),
          refreshEvery: null,
        ),
      );
    });
  }
  testWidgets('notifications', (t) async {
    await capture(
      t,
      'notifications',
      NotificationsView(
        service: _orders(),
        onBack: _noop,
        onOpenOrder: (_) {},
        clock: () => DateTime.utc(2026, 11, 10, 11),
      ),
    );
  });
  testWidgets('wallet', (t) async {
    await capture(
      t,
      'wallet',
      WalletView(
        // Recharge cash, achat par QR, avantages DYM+ : un mois ordinaire.
        service: MemoryWalletService(config: togoConfig(), balanceMinor: 12500)
          ..pockets.add(
            const WalletPocket(
              id: 'k1',
              name: 'Courses du mois',
              balanceMinor: 8000,
              goalMinor: 30000,
            ),
          )
          ..movements.addAll([
            WalletMovement(
              id: 'm1',
              kind: WalletMovementKind.cashTopup,
              amountMinor: 15000,
              occurredAt: DateTime(2026, 11, 8, 9, 12),
            ),
            WalletMovement(
              id: 'm2',
              kind: WalletMovementKind.qrPayment,
              amountMinor: -3500,
              occurredAt: DateTime(2026, 11, 9, 10, 40),
              counterpart: "Étal d'Akossiwa",
            ),
            WalletMovement(
              id: 'm3',
              kind: WalletMovementKind.memberBenefit,
              amountMinor: 700,
              occurredAt: DateTime(2026, 11, 9, 13, 5),
            ),
            WalletMovement(
              id: 'm4',
              kind: WalletMovementKind.cashback,
              amountMinor: 300,
              occurredAt: DateTime(2026, 11, 10, 8, 30),
            ),
          ]),
        onBack: _noop,
      ),
    );
  });
  testWidgets('favoris', (t) async {
    await capture(
      t,
      'favoris',
      FavoritesView(
        service: MemoryFavoritesService(),
        discovery: memoryDiscovery(photos: capturePhoto),
        onBack: _noop,
        onOpenStore: (_) {},
        onOpenProduct: (_) {},
      ),
    );
  });
  testWidgets('espaces', (t) async {
    await capture(
      t,
      'espaces',
      SpacesView(
        service: MemorySpacesService(
          discovery: memoryDiscovery(photos: capturePhoto),
        ),
        onBack: _noop,
        onOpen: (_) async {},
      ),
    );
  });
}
