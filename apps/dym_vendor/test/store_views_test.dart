import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:dym_vendor/features/store/my_store/my_store_view.dart';
import 'package:dym_vendor/features/store/onboarding/store_onboarding_view.dart';
import 'package:dym_vendor/features/store/onboarding/store_onboarding_viewmodel.dart';
import 'package:dym_vendor/features/store/open_tile/store_open_tile.dart';
import 'package:dym_vendor/features/store/opened/store_opened_view.dart';
import 'package:dym_vendor/features/store/staff/staff_view.dart';
import 'package:dym_vendor/features/store/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/store_fixtures.dart';

const _sizes = [
  Size(360, 640),
  Size(412, 915),
  Size(915, 412),
  Size(640, 360),
  Size(800, 1280),
  Size(1280, 800),
  Size(1440, 900),
];

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(412, 915),
  Locale locale = const Locale('fr'),
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: DymTheme.light(),
      locale: locale,
      localizationsDelegates: DymLocalizations.localizationsDelegates,
      supportedLocales: DymLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          disableAnimations: true,
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(body: child),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Brouillon arrêté à l'étape [step], étapes précédentes remplies.
MemoryStoreService _atStep(int step) {
  if (step == 1) return memoryStores();
  final full = openStore();
  return memoryStores(
    initial: MyStore(
      id: full.id,
      name: full.name,
      origin: step > 2 ? full.origin : null,
      zoneId: full.zoneId,
      mainCategoryId: step > 4 ? full.mainCategoryId : null,
      prepTimeMinutes: full.prepTimeMinutes,
      offersPickup: full.offersPickup,
      status: StoreStatus.draft,
      isOpen: false,
      onboardingStep: step,
      pickupAddress: step > 3 ? full.pickupAddress : null,
      deliveryZoneIds: step > 5 ? full.deliveryZoneIds : const [],
    ),
  );
}

void main() {
  group('onboarding : 3 pages aux 7 tailles, texte 130 %', () {
    for (final (page, step) in const [(1, 1), (2, 3), (3, 6)]) {
      for (final size in _sizes) {
        for (final locale in const [Locale('fr'), Locale('en')]) {
          testWidgets(
            'page $page · ${size.width.toInt()}×${size.height.toInt()} · '
            '${locale.languageCode}',
            (tester) async {
              await _pump(
                tester,
                StoreOnboardingView(
                  service: _atStep(step),
                  onOpened: (_, _) {},
                ),
                size: size,
                locale: locale,
                textScale: 1.3,
              );
              expect(tester.takeException(), isNull);
              expect(
                find.text(
                  locale.languageCode == 'fr'
                      ? 'Étape $page sur 3'
                      : 'Step $page of 3',
                ),
                findsOneWidget,
              );
            },
          );
        }
      }
    }
  });

  testWidgets('parcours nominal au toucher : 3 pages puis ouverture', (
    tester,
  ) async {
    final stores = memoryStores();
    MyStore? opened;
    await _pump(
      tester,
      StoreOnboardingView(
        service: stores,
        onOpened: (store, _) => opened = store,
      ),
    );
    Future<void> next(String label) async {
      final button = find.text(label);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    Future<void> choose(Finder target) async {
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tester.enterText(find.byType(TextField).first, "Les jus d'Esi");
    await tester.pumpAndSettle();
    // « Fait maison » : la provenance, puis le rayon.
    await choose(find.text('Fait maison').first);
    await choose(find.text('Fait maison').last);
    await next('Continuer');

    expect(find.text('Étape 2 sur 3'), findsOneWidget);
    expect(find.textContaining('Ton adresse reste privée'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).first,
      'Rue des Hibiscus, maison bleue',
    );
    await tester.pumpAndSettle();
    await choose(find.text('Tout sélectionner'));
    await next('Continuer');

    expect(find.text('Étape 3 sur 3'), findsOneWidget);
    expect(find.text('Bientôt'), findsNWidgets(2));
    expect(find.text('Fermé'), findsOneWidget, reason: 'dimanche fermé');
    await next('Ouvrir ma boutique');

    expect(opened?.status, StoreStatus.active);
    expect(opened?.deliveryZoneIds, hasLength(7));
    expect(stores.calls.where((c) => c == 'publish'), hasLength(1));
  });

  testWidgets('étape vide : bouton inactif', (tester) async {
    final stores = memoryStores();
    await _pump(
      tester,
      StoreOnboardingView(service: stores, onOpened: (_, _) {}),
    );
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
    expect(stores.calls, isNot(contains('start')));
  });

  testWidgets('enregistrement hors ligne : message, page conservée', (
    tester,
  ) async {
    final stores = _atStep(3);
    await _pump(
      tester,
      StoreOnboardingView(service: stores, onOpened: (_, _) {}),
    );
    await tester.enterText(find.byType(TextField).first, 'Rue des Hibiscus');
    await tester.ensureVisible(find.text('Tout sélectionner'));
    await tester.tap(find.text('Tout sélectionner'));
    await tester.pumpAndSettle();
    stores.failNext = const NetworkFailure('hors ligne');
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
    expect(find.text('Tout sélectionner'), findsOneWidget);
    expect(find.textContaining('Pas de connexion'), findsOneWidget);
  });

  group('boutique ouverte et « Ma boutique »', () {
    for (final size in _sizes) {
      for (final locale in const [Locale('fr'), Locale('en')]) {
        final name =
            '${size.width.toInt()}×${size.height.toInt()} · '
            '${locale.languageCode} · texte 130 %';
        testWidgets('boutique ouverte · $name', (tester) async {
          await _pump(
            tester,
            StoreOpenedView(
              store: openStore(),
              config: togoConfig(),
              onSeeStore: () {},
              onAddProduct: () {},
            ),
            size: size,
            locale: locale,
            textScale: 1.3,
          );
          expect(tester.takeException(), isNull);
        });
        testWidgets('Ma boutique · $name', (tester) async {
          await _pump(
            tester,
            MyStoreView(
              service: memoryStores(initial: openStore()),
              onEdit: (_) async {},
            ),
            size: size,
            locale: locale,
            textScale: 1.3,
          );
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('résumé : quartiers, paiement et horaires', (tester) async {
      await _pump(
        tester,
        StoreOpenedView(
          store: openStore(),
          config: togoConfig(),
          onSeeStore: () {},
          onAddProduct: () {},
        ),
      );
      expect(find.text('Ta boutique est ouverte !'), findsOneWidget);
      expect(find.text("Les jus d'Esi · Tokoin"), findsOneWidget);
      expect(find.text('Livraison dans 4 quartiers'), findsOneWidget);
      expect(find.text('Cash à la livraison'), findsOneWidget);
      expect(find.textContaining('Lundi au samedi'), findsOneWidget);
    });

    testWidgets('interrupteur : fermer en un geste', (tester) async {
      final stores = memoryStores(initial: openStore());
      await _pump(tester, Scaffold(body: StoreOpenTile(service: stores)));
      expect(find.text('Ouverte'), findsOneWidget);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.text('Fermée'), findsOneWidget);
      expect(stores.current?.isOpen, isFalse);
    });

    testWidgets('réglage : la ligne ouvre l’étape correspondante', (
      tester,
    ) async {
      final edited = <StoreStep>[];
      await _pump(
        tester,
        MyStoreView(
          service: memoryStores(initial: openStore()),
          onEdit: (step) async => edited.add(step),
        ),
      );
      await tester.scrollUntilVisible(find.text('Ma fiche'), 200);
      await tester.tap(find.text('Ma fiche'));
      await tester.pumpAndSettle();
      final row = find.textContaining('Horaires');
      // Liste paresseuse : la ligne peut être hors de l'écran.
      await tester.scrollUntilVisible(
        row,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(edited, [StoreStep.hours]);
    });

    testWidgets('suspendue : message et interrupteur inactif', (tester) async {
      final stores = memoryStores(
        initial: openStore(open: false, status: StoreStatus.suspended),
      );
      await _pump(tester, Scaffold(body: StoreOpenTile(service: stores)));
      expect(find.textContaining('suspendue'), findsOneWidget);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(stores.calls, isNot(contains('setOpen')));
    });
  });

  group('personnel des boutiques (spec 087)', () {
    testWidgets('préparatrice : rôle affiché, ni réglages ni équipe', (
      tester,
    ) async {
      final stores = memoryStores(initial: openStore())
        ..staffRole = 'preparer'
        ..staffPermissions = const ['chat', 'orders'];
      await _pump(
        tester,
        MyStoreView(service: stores, onEdit: (_) async {}, onStaff: () {}),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Tu travailles ici comme Préparatrice.'),
        findsOneWidget,
      );
      expect(find.textContaining('Horaires'), findsNothing);
      expect(find.text('Équipe'), findsNothing);
    });

    testWidgets('propriétaire : équipe, invitation avec un rôle', (
      tester,
    ) async {
      final stores = memoryStores(initial: openStore());
      var opened = false;
      await _pump(
        tester,
        MyStoreView(
          service: stores,
          onEdit: (_) async {},
          onStaff: () => opened = true,
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Équipe').last, 200);
      await tester.tap(find.text('Équipe').last);
      expect(opened, isTrue);

      await _pump(tester, StaffView(service: stores));
      await tester.pumpAndSettle();
      expect(find.text("Personne dans l'équipe"), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'ama@example.com');
      await tester.tap(find.text('Caissière'));
      await tester.tap(find.text('Inviter'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Caissière · Invitation envoyée'),
        findsOneWidget,
      );
      expect(stores.staff.single.role, 'cashier');
    });

    testWidgets("succursales : changer de boutique recharge l'app", (
      tester,
    ) async {
      final stores = memoryStores(initial: openStore())
        ..stores = const [
          StoreAccess(
            id: 'store',
            name: 'Super Frais',
            role: 'owner',
            active: true,
          ),
          StoreAccess(id: 'b2', name: 'Super Frais Bè', role: 'manager'),
        ];
      var switched = false;
      await _pump(
        tester,
        MyStoreView(
          service: stores,
          onEdit: (_) async {},
          onStoreSwitched: () => switched = true,
        ),
      );
      await tester.pumpAndSettle();
      final row = find.textContaining(
        'Changer de boutique',
        findRichText: true,
      );
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Super Frais Bè'));
      await tester.pumpAndSettle();
      expect(stores.calls, contains('setActiveStore:b2'));
      expect(switched, isTrue);
    });
  });
}
