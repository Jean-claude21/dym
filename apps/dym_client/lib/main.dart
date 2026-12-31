import 'dart:async';

import 'package:dym_account/dym_account.dart';
import 'package:dym_auth/dym_auth.dart';
import 'package:dym_chat/dym_chat.dart';
import 'package:dym_client/app/app.locator.dart';
import 'package:dym_client/app/client_app.dart';
import 'package:dym_client/app/config_error_app.dart';
import 'package:dym_client/features/cart/cart_service.dart';
import 'package:dym_client/features/content/content_service.dart';
import 'package:dym_client/features/creator/creator_service.dart';
import 'package:dym_client/features/discovery/copilot/copilot_service.dart';
import 'package:dym_client/features/discovery/copilot/recent_asks.dart';
import 'package:dym_client/features/discovery/discovery_service.dart';
import 'package:dym_client/features/discovery/search_ai_service.dart';
import 'package:dym_client/features/favorites/favorites_service.dart';
import 'package:dym_client/features/group_buy/group_buy_view.dart';
import 'package:dym_client/features/haggle/haggle_sheet.dart';
import 'package:dym_client/features/orders/adjustments_view.dart';
import 'package:dym_client/features/orders/orders_service.dart';
import 'package:dym_client/features/shopping/shopping_service.dart';
import 'package:dym_client/features/spaces/spaces_service.dart';
import 'package:dym_client/features/wallet/people/people_wallet.dart';
import 'package:dym_client/features/wallet/wallet_service.dart';
import 'package:dym_client/ui/navigation.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_data/dym_data.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_order_live/dym_order_live.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:flutter/material.dart';
import 'package:neon_kit/neon_kit.dart';
import 'package:stacked_services/stacked_services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final DymEnvironment environment;
  try {
    environment = DymEnvironment.fromDefines();
  } on DymConfigurationException {
    // Compilation sans configuration valide : l'app refuse de démarrer.
    runApp(const ConfigErrorApp());
    return;
  }
  await runWithErrorReporting(
    environment: environment,
    app: 'client',
    body: () => _start(environment),
  );
}

/// Services de l'app, puis premier écran.
Future<void> _start(DymEnvironment environment) async {
  await configureServices(environment);
  runApp(const ClientApp());
}

/// Enregistre les services de l'app (Neon, dépôts, plugins). Séparé du
/// lancement pour être vérifié en test (câblage complet, sans réseau).
Future<void> configureServices(DymEnvironment environment) async {
  await setupLocator();
  final neon = createNeonClient(environment);
  final installs = SecureInstallIdProvider();
  final reference = ReferenceRepository(neon.data);
  final locale = LocalePreference(store: const DeviceLocaleStore());
  await locale.load();
  // Visiteuse sans compte (spec 093) : quartier gardé sur l'appareil.
  final visitor = VisitorPlaceStore();
  // Économie de données (spec 103) : choix gardé sur l'appareil.
  final dataSaver = DataSaverPreference();
  await dataSaver.load();
  final auth = NeonAuthService(
    neon: neon,
    account: AccountRepository(neon.data),
    reference: reference,
    google: PluginGoogleIdTokenProvider.fromDefines(),
    app: AccountApp.client,
    locale: locale,
  );
  // Temps réel (spec 067) : ouvert tant qu'un écran écoute, au premier plan.
  final live = LiveConnection(neon.live)..attach();
  locator
    ..registerSingleton(environment)
    ..registerSingleton(neon)
    ..registerSingleton(dataSaver)
    // Livraison en direct avec itinéraire (spec 109).
    ..registerSingleton<OrderLiveService>(
      NeonOrderLiveService(
        DeliveryRepository(neon.data),
        RouteRepository(neon.functions),
      ),
    )
    ..registerSingleton<LiveFeed>(live)
    // Notifications du téléphone (spec 069) : démarrées à l'accueil, une fois
    // la personne connectée ; le toucher ouvre l'écran concerné.
    ..registerSingleton(
      PushNotifications(
        channels: _pushChannels,
        labels: _pushLabels,
        functionsUrl: environment.functionsUrl,
        register: (token, platform) async => (await NotificationRepository(
          neon.data,
        ).registerDevice(token: token, platform: platform, app: 'client')).isOk,
        onOpened: (data) => unawaited(_openPush(data, neon)),
      ),
    )
    ..registerSingleton(locale)
    ..registerSingleton<AuthService>(auth)
    // Connexion WhatsApp (spec 105).
    ..registerSingleton<WhatsAppSignIn>(NeonWhatsAppSignIn(auth))
    ..registerSingleton(visitor)
    ..registerLazySingleton<DiscoveryService>(
      () => NeonDiscoveryService(
        discovery: DiscoveryRepository(neon.data),
        reference: reference,
        events: EventsRepository(neon.data, app: EventApp.client),
        auth: auth,
        location: const PluginLocationProvider(),
        environment: environment,
        reviews: ReviewRepository(data: neon.data, functions: neon.functions),
        visitor: visitor,
      ),
    )
    ..registerLazySingleton<SearchAiService>(
      () => NeonSearchAiService(
        repository: SearchAiRepository(
          data: neon.data,
          functions: neon.functions,
        ),
        discovery: locator<DiscoveryService>(),
        auth: auth,
        recorder: PluginVoiceRecorder(),
        photos: PluginPhotoPicker(),
      ),
    )
    ..registerLazySingleton<CopilotService>(
      () => NeonCopilotService(
        repository: CopilotRepository(
          data: neon.data,
          functions: neon.functions,
        ),
        discovery: locator<DiscoveryService>(),
        cart: locator<CartService>(),
        events: EventsRepository(neon.data, app: EventApp.client),
        // Gardées sur le téléphone, une liste par personne (spec 116).
        recent: RecentAsks(
          store: FileJsonStore(),
          account: () => neon.auth.currentSession?.userId,
        ),
      ),
    )
    ..registerLazySingleton<ContentService>(
      () => NeonContentService(
        repository: ContentRepository(
          data: neon.data,
          functions: neon.functions,
          uploads: neon.uploads,
        ),
        discovery: locator<DiscoveryService>(),
        cart: locator<CartService>(),
        media: environment.media,
        installs: installs,
        shareBase: environment.functionsUrl,
      ),
    )
    ..registerLazySingleton<SupportService>(
      () => NeonSupportService(
        repository: SupportRepository(neon.data),
        app: 'client',
        recentOrders: () async => [
          for (final o
              in (await locator<OrdersService>().orders()).valueOrNull ??
                  const <CustomerOrder>[])
            (
              id: o.id,
              label: '${o.id.substring(0, 8).toUpperCase()} · ${o.store.name}',
            ),
        ].take(10).toList(),
      ),
    )
    ..registerLazySingleton<OrdersService>(
      () => NeonOrdersService(
        orders: OrderTrackingRepository(
          data: neon.data,
          functions: neon.functions,
        ),
        notifications: NotificationRepository(neon.data),
        disputes: DisputeRepository(data: neon.data, functions: neon.functions),
        reviews: ReviewRepository(data: neon.data, functions: neon.functions),
        reorders: ReorderRepository(neon.data),
        live: live,
        reference: reference,
        auth: auth,
        delivery: DeliveryRepository(neon.data),
        trackingBase: environment.functionsUrl,
        // Signaler avec photos (revue O1), portrait de la vendeuse (O7).
        photos: PluginPhotoPicker(),
        uploads: OrderAdjustmentRepository(
          data: neon.data,
          functions: neon.functions,
          uploads: neon.uploads,
        ),
        media: environment.media,
      ),
    )
    ..registerLazySingleton<ChatService>(() {
      final messages = MessagingRepository(
        data: neon.data,
        functions: neon.functions,
        uploads: neon.uploads,
      );
      return NeonChatService(
        repository: messages,
        // Chat de commerce (spec 099) : vidéo, position, devis, paiement.
        commerce: NeonChatCommerce(
          repository: messages,
          videos: PluginVideoPicker(),
          location: const PluginLocationProvider(),
        ),
        role: ChatRole.client,
        countryConfig: () => locator<OrdersService>().countryConfig(),
        photos: PluginPhotoPicker(),
        productPhoto: (key) =>
            dymNetworkImage(environment.media(key).toString()),
        recorder: PluginVoiceRecorder(),
        playback: PluginAudioPlayback(),
        // Documents et leur ouverture (spec 111).
        documents: const PluginDocumentPicker(),
        opener: const PluginExternalPageOpener(),
        calls: _callService(
          CallRepository(neon.data, functions: neon.functions),
        ),
        liveFeed: live,
      );
    })
    ..registerLazySingleton<CreatorService>(
      () => NeonCreatorService(
        repository: ContentRepository(
          data: neon.data,
          functions: neon.functions,
          uploads: neon.uploads,
        ),
        discovery: locator<DiscoveryService>(),
        photos: PluginPhotoPicker(),
        videos: PluginVideoPicker(),
        lists: ShoppingListRepository(
          data: neon.data,
          functions: neon.functions,
        ),
        installs: installs,
        shareBase: environment.functionsUrl,
      ),
    )
    ..registerLazySingleton<AdjustmentsService>(
      () => NeonAdjustmentsService(
        repository: OrderAdjustmentRepository(
          data: neon.data,
          functions: neon.functions,
          uploads: neon.uploads,
        ),
        photos: PluginPhotoPicker(),
      ),
    )
    ..registerLazySingleton<SpacesService>(
      () => NeonSpacesService(
        repository: SpaceRepository(neon.data),
        discovery: locator<DiscoveryService>(),
        cart: locator<CartService>(),
      ),
    )
    ..registerLazySingleton<MembershipService>(
      () => NeonMembershipService(
        repository: MembershipRepository(neon.data),
        audience: 'client',
        config: locator<DiscoveryService>().countryConfig,
      ),
    )
    ..registerLazySingleton<GroupBuyService>(
      () => NeonGroupBuyService(
        repository: GroupBuyRepository(neon.data),
        discovery: locator<DiscoveryService>(),
      ),
    )
    ..registerLazySingleton<HaggleService>(
      () => NeonHaggleService(
        repository: HaggleRepository(neon.data),
        cart: locator<CartService>(),
      ),
    )
    ..registerLazySingleton<FavoritesService>(
      () => NeonFavoritesService(FavoritesRepository(neon.data)),
    )
    ..registerLazySingleton<ShoppingService>(
      () => NeonShoppingService(
        repository: ShoppingListRepository(
          data: neon.data,
          functions: neon.functions,
        ),
        copilot: locator<CopilotService>(),
        discovery: locator<DiscoveryService>(),
        cart: locator<CartService>(),
        events: EventsRepository(neon.data, app: EventApp.client),
      ),
    )
    ..registerLazySingleton<WalletService>(
      () => NeonWalletService(
        wallet: WalletRepository(neon.data),
        reference: reference,
        auth: auth,
        qr: QrPaymentRepository(neon.data),
      ),
    )
    // Avoir entre personnes (spec 100), simulé.
    ..registerLazySingleton<PeopleWalletService>(
      () => NeonPeopleWalletService(
        PeopleWalletRepository(neon.data),
        config: () => locator<WalletService>().countryConfig(),
      ),
    )
    ..registerLazySingleton<CartService>(
      () => NeonCartService(
        cart: CartRepository(neon.data),
        addresses: AddressRepository(neon.data),
        orders: OrderRepository(functions: neon.functions, data: neon.data),
        reference: reference,
        discovery: DiscoveryRepository(neon.data),
        events: EventsRepository(neon.data, app: EventApp.client),
        auth: auth,
        location: const PluginLocationProvider(),
        environment: environment,
        live: live,
      )..onAccountNeeded = () => StackedAppNavigator().toSignInOverApp(),
    );
}

/// Noms des canaux de notification (spec 072), dans la langue du téléphone.
PushChannels _pushChannels() {
  final device = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  final supported = DymLocalizations.supportedLocales.any(
    (l) => l.languageCode == device,
  );
  final t = lookupDymLocalizations(Locale(supported ? device : 'fr'));
  return PushChannels(
    orders: t.pushChannelOrders,
    messages: t.pushChannelMessages,
    missions: t.pushChannelMissions,
    general: t.pushChannelGeneral,
    calls: t.pushChannelCalls,
  );
}

/// Appels du chat : états en base, média LiveKit quand la base le choisit
/// (spec 084), jeton émis par la Function.
CallService _callService(CallRepository calls) {
  return NeonCallService(
    repository: calls,
    livekit: LiveKitCallProvider(credentials: calls.mediaCredentials),
    device: PluginCallDevice(),
  );
}

/// Libellés des boutons des notifications (spec 097), langue du téléphone.
PushLabels _pushLabels() {
  final device = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  final supported = DymLocalizations.supportedLocales.any(
    (l) => l.languageCode == device,
  );
  final t = lookupDymLocalizations(Locale(supported ? device : 'fr'));
  return PushLabels(
    accept: t.pushActionAccept,
    view: t.pushActionView,
    reply: t.pushActionReply,
    replyHint: t.pushActionReplyHint,
    answer: t.pushActionAnswer,
    decline: t.pushActionDecline,
  );
}

/// Notification touchée ou bouton (spec 097) : répondre ou refuser sur place,
/// sinon l'écran concerné.
Future<void> _openPush(Map<String, String> data, NeonClient neon) async {
  final done = await quickChatAction(
    data,
    messages: MessagingRepository(
      data: neon.data,
      functions: neon.functions,
      uploads: neon.uploads,
    ),
    calls: CallRepository(neon.data, functions: neon.functions),
  );
  if (done) return;
  if (locator<ChatService>().calls case final calls?) {
    final opened = await openCallFromPush(
      data,
      calls: calls,
      navigator: StackedService.navigatorKey?.currentState,
    );
    if (opened) return;
  }
  final nav = StackedAppNavigator();
  final order = data['order_id'];
  final conversation = data['conversation_id'];
  if (conversation != null) {
    nav.toChat(conversation);
  } else if (data['kind'] == 'cart_reminder') {
    nav.toCart();
  } else if (order != null) {
    nav.toOrder(order);
  } else {
    nav.toNotifications();
  }
}
