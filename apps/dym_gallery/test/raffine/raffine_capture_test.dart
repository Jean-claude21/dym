@Tags(['golden'])
library;

import 'package:dym_gallery/raffine/raffine_screens.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Captures des écrans « Raffinés » (décision 0024) : téléphone 412 × 915
/// (×2), et l'Accueil en entier sur une hauteur de 2 300.
void main() {
  Future<void> capture(
    WidgetTester tester,
    RaffineScreen screen,
    Size size,
    String file,
  ) async {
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
            padding: const EdgeInsets.only(top: 24),
          ),
          child: Builder(builder: screen.builder),
        ),
      ),
    );
    await tester.pump();
    final providers = <ImageProvider>{
      for (final e in find.byType(Image).evaluate()) (e.widget as Image).image,
    };
    await tester.runAsync(() async {
      final context = tester.element(find.byType(MaterialApp));
      for (final p in providers) {
        await precacheImage(p, context);
      }
    });
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile(file));
  }

  for (final screen in raffineScreens) {
    testWidgets('raffiné ${screen.id} · ${screen.title}', (tester) async {
      await capture(
        tester,
        screen,
        const Size(412, 915),
        'goldens/${screen.id}.png',
      );
    });
  }

  for (final id in ['m1', 'm3', 'm4', 'm5']) {
    testWidgets('raffiné $id en entier', (tester) async {
      final screen = raffineScreens.firstWhere((s) => s.id == id);
      await capture(
        tester,
        screen,
        const Size(412, 2300),
        'goldens/$id-entier.png',
      );
    });
  }
}
