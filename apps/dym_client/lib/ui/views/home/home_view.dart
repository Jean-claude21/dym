import 'dart:async';

import 'package:dym_account/dym_account.dart';
import 'package:dym_auth/dym_auth.dart';
import 'package:dym_chat/dym_chat.dart';
import 'package:dym_client/app/app.locator.dart';
import 'package:dym_client/features/cart/cart_service.dart';
import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/content/content_service.dart';
import 'package:dym_client/features/content/data_saver.dart';
import 'package:dym_client/features/content/stories.dart';
import 'package:dym_client/features/discovery/copilot/copilot_service.dart';
import 'package:dym_client/features/discovery/discovery_service.dart';
import 'package:dym_client/features/discovery/home/discovery_home_view.dart';
import 'package:dym_client/features/discovery/market/market_view.dart';
import 'package:dym_client/features/discovery/search_ai_service.dart';
import 'package:dym_client/features/favorites/favorites_service.dart';
import 'package:dym_client/features/group_buy/group_buy_view.dart';
import 'package:dym_client/features/inbox/inbox_view.dart';
import 'package:dym_client/features/orders/active_order_banner.dart';
import 'package:dym_client/features/orders/orders_service.dart';
import 'package:dym_client/features/shopping/shopping_service.dart';
import 'package:dym_client/features/spaces/spaces_service.dart';
import 'package:dym_client/features/wallet/wallet_service.dart';
import 'package:dym_client/ui/navigation.dart';
import 'package:dym_client/ui/views/home/cuisine_view.dart';
import 'package:dym_client/ui/views/home/visitor_gate.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Onglets de la cliente (design « Épuré », PARCOURS §3).
enum ClientTab { home, market, cuisine, cart, me }

/// Coquille de la cliente : Accueil · Marché · Cuisine · Panier · Moi.
/// « Cuisine » n'apparaît que si les contenus sont activés.
class HomeView extends StatefulWidget {
  const new({
    super.key,
    this.service,
    this.discovery,
    this.navigator,
    this.orders,
    this.content,
    this.copilot,
    this.initialTab = ClientTab.home,
  });

  /// Contenus shoppables (tests) ; onglet « Cuisine » si le flag est actif.
  final ContentService? content;

  /// Copilote (tests) ; onglet « Cuisine › Composer » si le flag est actif.
  final CopilotService? copilot;

  /// Service d'authentification (tests).
  final AuthService? service;

  /// Découverte (tests).
  final DiscoveryService? discovery;

  /// Navigation (tests).
  final AppNavigator? navigator;

  /// Commandes et notifications (tests).
  final OrdersService? orders;

  final ClientTab initialTab;

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  late ClientTab _tab = widget.initialTab;

  late final AuthService _service = widget.service ?? locator<AuthService>();
  late final DiscoveryService _discovery =
      widget.discovery ?? locator<DiscoveryService>();
  late final AppNavigator _navigator =
      widget.navigator ?? StackedAppNavigator();
  late final OrdersService? _orders =
      widget.orders ??
      (locator.isRegistered<OrdersService>() ? locator<OrdersService>() : null);
  late final ContentService? _content =
      widget.content ??
      (locator.isRegistered<ContentService>()
          ? locator<ContentService>()
          : null);

  /// Favoris et achats groupés (blocs de l'accueil et du Marché) ; absents
  /// pour la visiteuse.
  late final FavoritesService? _favorites =
      !_visitor && locator.isRegistered<FavoritesService>()
      ? locator<FavoritesService>()
      : null;
  late final GroupBuyService? _groupBuys =
      locator.isRegistered<GroupBuyService>()
      ? locator<GroupBuyService>()
      : null;
  bool _cartLoaded = false;

  /// Cuisine (décision 0025) : « Composer » si le copilote est actif, vidéos
  /// et recettes si les contenus le sont.
  late final CopilotService? _copilot =
      widget.copilot ??
      (locator.isRegistered<CopilotService>()
          ? locator<CopilotService>()
          : null);
  bool _copilotOn = false;
  bool _contentOn = false;

  /// Vrai tant que le serveur n'a pas dit ce qui est actif : l'onglet garde sa
  /// place, pour ne pas décaler les autres sous le doigt (spec 121).
  late bool _cuisinePending = _content != null || _copilot != null;
  bool get _cuisine => _cuisinePending || _copilotOn || _contentOn;

  /// Valeurs des lignes de « Moi » : commandes en cours, solde du wallet.
  int _activeOrders = 0;
  String? _wallet;
  int? _baskets;

  /// Listes de courses (« Mes courses · 3 listes », maquette m5).
  int? _lists;
  List<String> _spaces = const [];
  DateTime? _memberUntil;

  /// Non-lus de la boîte de réception (pastille de l'accueil).
  late final InboxUnread? _inbox = switch (_visitor ? null : _orders) {
    final orders? => InboxUnread(
      orders: orders,
      chat: locator.isRegistered<ChatService>() ? locator<ChatService>() : null,
    ),
    null => null,
  };

  /// Visiteuse sans compte (spec 093) : découverte libre, compte demandé
  /// pour le panier, le compte, les notifications.
  bool get _visitor => _service.me == null;

  /// Connexion par-dessus l'accueil (retour possible) pour la visiteuse.
  void _signIn() => switch (_navigator) {
    final StackedAppNavigator nav => nav.toSignInOverApp(),
    final nav => nav.toSignIn(),
  };

  @override
  void dispose() {
    _inbox?.dispose();
    super.dispose();
  }

  /// Boîte de réception ; au retour, les non-lus sont relus.
  void _openInbox() {
    _navigator.toInbox();
    unawaited(_inbox?.refresh());
  }

  @override
  void initState() {
    super.initState();
    unawaited(_inbox?.refresh());
    if (!_visitor) unawaited(_loadMe());
    if (!_visitor && locator.isRegistered<PushNotifications>()) {
      unawaited(locator<PushNotifications>().start());
    }
    if (_cuisinePending) unawaited(_readCuisine());
  }

  Future<void> _readCuisine() async {
    final [contentOn, copilotOn] = await Future.wait([
      _content?.enabled() ?? Future.value(false),
      _copilot?.enabled() ?? Future.value(false),
    ]);
    if (!mounted) return;
    setState(() {
      _contentOn = contentOn;
      _copilotOn = copilotOn;
      _cuisinePending = false;
      if (!_cuisine && _tab == ClientTab.cuisine) _tab = ClientTab.home;
    });
  }

  List<ClientTab> get _tabs => [
    for (final t in ClientTab.values)
      if (t != ClientTab.cuisine || _cuisine) t,
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Panier conservé côté serveur : le mini-panier le montre dès l'accueil.
    final cart = CartScope.maybeOf(context);
    if (cart != null && !_cartLoaded && !_visitor) {
      _cartLoaded = true;
      cart.service.refresh().ignore();
    }
  }

  /// Recommander (spec 027) : articles encore disponibles au panier, puis
  /// ouverture du panier ; message si rien n'a pu être ajouté.
  Future<void> _reorder(String orderId) async {
    final l10n = DymLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final orders = _orders;
    if (orders == null) return;
    final result = await orders.reorder(orderId);
    if (!mounted) return;
    switch (result) {
      // Rien de la commande n'est encore en vente : on le dit, sans ouvrir un
      // panier vide.
      case Ok(:final value) when value.added == 0:
        messenger?.showSnackBar(SnackBar(content: Text(l10n.reorderNothing)));
      case Ok():
        await CartScope.maybeOf(context)?.service.refresh();
        _navigator.toCart();
      case Err():
        messenger?.showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
    }
  }

  void _select(ClientTab tab) {
    setState(() => _tab = tab);
    if (tab == ClientTab.me && !_visitor) unawaited(_loadMe());
  }

  /// Relit les valeurs de « Moi » (une lecture à l'ouverture de l'onglet).
  Future<void> _loadMe() async {
    if (_orders case final orders?) {
      if (await orders.orders() case Ok(:final value)) {
        final active = value.where((o) => o.status.isActive).length;
        if (mounted) setState(() => _activeOrders = active);
      }
    }
    if (_favorites case final favorites?) {
      if (await favorites.baskets() case Ok(:final value)) {
        if (mounted) setState(() => _baskets = value.length);
      }
    }
    if (locator.isRegistered<ShoppingService>()) {
      if (await locator<ShoppingService>().lists() case Ok(:final value)) {
        if (mounted) setState(() => _lists = value.length);
      }
    }
    if (locator.isRegistered<SpacesService>()) {
      if (await locator<SpacesService>().spaces() case Ok(:final value)) {
        if (mounted) setState(() => _spaces = [for (final s in value) s.name]);
      }
    }
    if (locator.isRegistered<MembershipService>()) {
      if (await locator<MembershipService>().offer() case Ok(:final value)) {
        final now = DateTime.now();
        final until = value.plans
            .map((p) => p.activeUntil)
            .whereType<DateTime>()
            .where((d) => d.isAfter(now))
            .firstOrNull;
        if (mounted) setState(() => _memberUntil = until);
      }
    }
    if (!locator.isRegistered<WalletService>()) return;
    final wallets = locator<WalletService>();
    final (wallet, config) = (
      await wallets.wallet(),
      await wallets.countryConfig(),
    );
    if (wallet case Ok(value: final w)) {
      if (config case Ok(value: final cfg)) {
        final label = cfg.money(w.balanceMinor).format();
        if (mounted) setState(() => _wallet = label);
      }
    }
  }

  /// Appel du livreur depuis la commande en cours : composeur du téléphone.
  void _call(String phone) => unawaited(
    const PluginExternalPageOpener().open(
      Uri(scheme: 'tel', path: phone.replaceAll(' ', '')),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final hasCart = CartScope.maybeOf(context) != null;
    final miniCart = hasCart ? const DockedMiniCart() : null;
    // Pastille du panier sur l'onglet (maquettes m1 à m6).
    Widget scaffold(int cartCount) => DymAdaptiveScaffold(
      backgroundColor: c.background,
      currentIndex: _tabs.indexOf(_tab).clamp(0, _tabs.length - 1),
      onDestinationSelected: (i) => _select(_tabs[i]),
      destinations: [
        DymNavItem(icon: Icons.home_outlined, label: l10n.navHome),
        DymNavItem(icon: Icons.storefront_outlined, label: l10n.navMarket),
        if (_cuisine)
          DymNavItem(icon: Icons.soup_kitchen_outlined, label: l10n.navCuisine),
        DymNavItem(
          icon: Icons.shopping_basket_outlined,
          label: l10n.navCart,
          badge: cartCount,
        ),
        DymNavItem(
          icon: Icons.person_outline_rounded,
          label: l10n.accountTitle,
        ),
      ],
      body: switch (_tab) {
        ClientTab.home => DiscoveryHomeView(
          service: _discovery,
          firstName: _service.me?.profile?.firstName,
          onSearch: _navigator.toSearch,
          onVoice: () => _navigator.toSearch(listen: true),
          onCopilot: _navigator.toCopilot,
          onOpenStore: _navigator.toStore,
          onOpenProduct: _navigator.toProduct,
          favorites: switch (_favorites) {
            final f? => f.favorites,
            null => null,
          },
          onFavorites: _navigator.toFavorites,
          onReorder: _reorder,
          onShoppingLists: _visitor ? null : _navigator.toShoppingLists,
          savedPlaces: _visitor || !hasCart
              ? null
              : locator<CartService>().addresses,
          onPlaceChanged: _visitor || !hasCart
              ? null
              : () => unawaited(locator<CartService>().refresh()),
          onInbox: _visitor ? _signIn : _openInbox,
          inboxUnread: _inbox,
          floating: hasCart ? const DockedMiniCart() : null,
          activeOrder: switch (_visitor ? null : _orders) {
            final orders? => ActiveOrderBanner(
              service: orders,
              onOpen: _navigator.toOrder,
              onCall: _call,
            ),
            null => null,
          },
          stories: switch (_content) {
            final content? => StoriesRow(
              service: content,
              onOpen: _navigator.toStories,
            ),
            null => null,
          },
        ),
        ClientTab.market => MarketView(
          service: _discovery,
          onSearch: _navigator.toSearch,
          onVoice: () => _navigator.toSearch(listen: true),
          onOpenAisle: _navigator.toAisle,
          onOpenStore: _navigator.toStore,
          onGroupBuys: _navigator.toGroupBuys,
          groupOffers: switch (_groupBuys) {
            final g? => g.near,
            null => null,
          },
          onOpenProduct: _navigator.toProduct,
          floating: miniCart,
        ),
        ClientTab.cuisine when _cuisinePending => const Padding(
          padding: EdgeInsets.all(20),
          child: DymSkeleton(),
        ),
        ClientTab.cuisine => CuisineView(
          copilot: _copilotOn ? _copilot : null,
          ai: locator.isRegistered<SearchAiService>()
              ? locator<SearchAiService>()
              : null,
          content: _contentOn ? _content : null,
          onOpenStore: _navigator.toStore,
          onAdded: () => _select(ClientTab.cart),
          onSearchMyself: (text) => _navigator.toSearch(text: text),
        ),
        ClientTab.cart when _visitor => VisitorGate(
          message: l10n.visitorCartBody,
          onSignIn: _signIn,
        ),
        ClientTab.me when _visitor => VisitorGate(
          message: l10n.visitorMeBody,
          onSignIn: _signIn,
        ),
        ClientTab.cart =>
          hasCart
              ? _navigator.cartPage(onBrowse: () => _select(ClientTab.market))
              : const SizedBox.shrink(),
        ClientTab.me => AccountView(
          service: _service,
          legalBase: locator.isRegistered<DymEnvironment>()
              ? locator<DymEnvironment>().functionsUrl
              : null,
          onSignedOut: _navigator.toSignIn,
          ordersValue: _activeOrders > 0
              ? l10n.accountOrdersActive(_activeOrders)
              : null,
          walletValue: _wallet,
          basketsValue: switch ((_lists, _baskets)) {
            (final n?, _) when n > 0 => l10n.accountListsCount(n),
            (_, final n?) when n > 0 => l10n.accountBasketsCount(n),
            _ => null,
          },
          spacesValue: switch (_spaces) {
            [final one] => one,
            [] => null,
            final all => l10n.accountSpacesCount(all.length),
          },
          membershipValue: switch (_memberUntil) {
            final until? => l10n.accountMemberUntil(
              MaterialLocalizations.of(context).formatShortMonthDay(until),
            ),
            null => null,
          },
          onOrders: _navigator.toMyOrders,
          onAddresses: hasCart ? _navigator.toAddresses : null,
          onNotifications: _navigator.toNotificationSettings,
          onDataSaver: locator.isRegistered<DataSaverPreference>()
              ? () => unawaited(
                  showDataSaverSheet(context, locator<DataSaverPreference>()),
                )
              : null,
          onHelp: _navigator.toHelp,
          onWallet: _navigator.toWallet,
          onFavorites: _navigator.toFavorites,
          onBaskets: _navigator.toBaskets,
          onSpaces: _navigator.toSpaces,
          onMembership: _navigator.toMembership,
          onCreator: _navigator.toCreatorStudio,
        ),
      },
    );
    final scope = CartScope.maybeOf(context);
    if (scope == null) return scaffold(0);
    return ValueListenableBuilder<CartView>(
      valueListenable: scope.service.cart,
      builder: (context, cart, _) => scaffold(cart.itemCount),
    );
  }
}
