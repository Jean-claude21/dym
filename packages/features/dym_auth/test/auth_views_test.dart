import 'dart:async';

import 'package:dym_auth/dym_auth.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_map/dym_map.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_auth_service.dart';

const _sizes = [
  Size(360, 640),
  Size(412, 915),
  Size(915, 412),
  Size(640, 360),
  Size(800, 1280),
  Size(1280, 800),
  Size(1440, 900),
];

/// Service WhatsApp dont la réponse arrive après l'affichage.
class _LateWhatsApp implements WhatsAppSignIn {
  new(this.answer);

  final Future<({bool available, bool simulated})> answer;

  @override
  Future<({bool available, bool simulated})> status() => answer;

  @override
  Future<Result<String?>> send(String phone) async => const Ok(null);

  @override
  Future<Result<AuthState>> verify(String phone, String code) async =>
      const Err(ValidationFailure('code'));
}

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
        child: child,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
}

/// Amène le parcours à l'étape voulue avec le service simulé (le profil est
/// ouvert directement par `startWithProfile`). Les boutons sont déclenchés
/// directement : ce test vérifie les mises en page, pas le défilement.
Future<void> _goTo(WidgetTester tester, AuthStep step) async {
  if (step == AuthStep.welcome || step == AuthStep.profile) return;
  Future<void> press(String label) async {
    final target = find.text(label);
    // Paysage : le bouton peut être sous la ligne de flottaison.
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        120,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await tester.pump(const Duration(milliseconds: 400));
  }

  await press('Continuer avec mon email');
  if (step == AuthStep.email) return;
  await tester.enterText(find.byType(TextField).first, 'awa@example.com');
  await tester.pump();
  await press('Déjà un compte ? Se connecter');
  await press(
    step == AuthStep.reset
        ? 'Mot de passe oublié ?'
        : 'Recevoir un code par email',
  );
}

void main() {
  for (final variant in AuthVariant.values) {
    for (final step in [
      AuthStep.welcome,
      AuthStep.email,
      AuthStep.code,
      AuthStep.reset,
      AuthStep.profile,
    ]) {
      for (final size in _sizes) {
        for (final locale in const [Locale('fr'), Locale('en')]) {
          final name =
              '${variant.name} · ${step.name} · '
              '${size.width.toInt()}×${size.height.toInt()} · '
              '${locale.languageCode} · texte 130 %';
          testWidgets(name, (tester) async {
            final service = FakeAuthService();
            await _pump(
              tester,
              AuthFlowView(
                service: service,
                onReady: (_) {},
                variant: variant,
                startWithProfile: step == AuthStep.profile,
              ),
              size: size,
              locale: locale,
              textScale: 1.3,
            );
            if (locale.languageCode == 'fr') await _goTo(tester, step);
            expect(tester.takeException(), isNull);
          });
        }
      }
    }
  }

  testWidgets('bienvenue sans Google : seul le bouton email', (tester) async {
    await _pump(
      tester,
      AuthFlowView(
        service: FakeAuthService(googleAvailable: false),
        onReady: (_) {},
      ),
    );
    expect(find.text('Continuer avec Google'), findsNothing);
    expect(find.text('Continuer avec mon email'), findsOneWidget);
  });

  testWidgets('WhatsApp annoncé après coup : aucun bouton ne bouge', (
    tester,
  ) async {
    final answer = Completer<({bool available, bool simulated})>();
    await _pump(
      tester,
      AuthFlowView(
        service: FakeAuthService(),
        onReady: (_) {},
        whatsApp: _LateWhatsApp(answer.future),
      ),
    );
    final email = find.text('Continuer avec mon email');
    final before = tester.getTopLeft(email);
    expect(find.text('Continuer avec WhatsApp').hitTestable(), findsNothing);
    answer.complete((available: true, simulated: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.getTopLeft(email), before);
    expect(find.text('Continuer avec WhatsApp').hitTestable(), findsOneWidget);
  });

  testWidgets("parcours email jusqu'au profil, puis prête", (tester) async {
    final service = FakeAuthService();
    final ready = <String>[];
    await _pump(
      tester,
      AuthFlowView(
        service: service,
        onReady: (me) => ready.add(me.profile!.firstName),
      ),
    );
    await _goTo(tester, AuthStep.code);
    expect(find.text('Entre le code'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '482913');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Dernière étape'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Awa');
    expect(find.textContaining('Tokoin'), findsNothing, reason: 'aucune liste');
    await tester.tap(find.text('Utiliser ma position'));
    await tester.pump();
    expect(find.text('Tokoin, Lomé'), findsOneWidget);
    // Sans l'accord sur les conditions : rien n'est créé.
    await tester.tap(find.text("C'est parti"));
    await tester.pump(const Duration(milliseconds: 400));
    expect(ready, isEmpty);
    expect(find.textContaining('Coche la case'), findsOneWidget);
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.text("C'est parti"));
    await tester.pump(const Duration(milliseconds: 400));
    expect(ready, ['Awa']);
    expect(service.calls.last, 'profile:Awa:tokoin:fr');
  });

  testWidgets('position refusée : le dire, la carte reste possible', (
    tester,
  ) async {
    DymMap.engine = FakeMapEngine();
    final service = FakeAuthService()
      ..places.position = const Err(ForbiddenFailure('refusée'))
      ..places.known = const [
        KnownPlace(
          name: 'Agoè',
          cityName: 'Lomé',
          latitude: 6.23,
          longitude: 1.2,
        ),
      ];
    final chosen = <DeliveryPlace>[];
    await _pump(
      tester,
      AuthFlowView(service: service, onReady: (_) {}, onBrowse: chosen.add),
    );
    await tester.ensureVisible(find.text('Découvrir sans compte'));
    await tester.tap(find.text('Découvrir sans compte'));
    await tester.pumpAndSettle();
    expect(find.text('On livre où ?'), findsOneWidget);
    expect(find.text('Togo'), findsNothing, reason: 'aucune liste de pays');
    expect(service.places.calls, isEmpty, reason: 'rien sans geste');

    await tester.tap(find.text('Utiliser ma position'));
    await tester.pump();
    expect(find.textContaining("Tu n'as pas autorisé"), findsOneWidget);
    expect(chosen, isEmpty);

    await tester.tap(find.text('Choisir sur la carte'));
    await tester.pumpAndSettle();
    expect(find.text('Tokoin, Lomé'), findsOneWidget);
    expect(find.text('12 boutiques livrent ici'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'ago');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.textContaining('Agoè'));
    await tester.pumpAndSettle();
    expect(service.places.calls.last, 'describe:6.23,1.2');
    await tester.tap(find.text('Livrer ici'));
    await tester.pumpAndSettle();
    expect(chosen.single.zoneId, 'tokoin');
    expect(service.places.calls.last, 'chosen:map');
  });

  testWidgets('langue choisie sur la bienvenue : appliquée et gardée', (
    tester,
  ) async {
    final preference = LocalePreference();
    await _pump(
      tester,
      AuthFlowView(
        service: FakeAuthService(),
        onReady: (_) {},
        localePreference: preference,
        legalBase: Uri.parse('https://fn.test'),
      ),
    );
    expect(find.text('Confidentialité'), findsOneWidget);
    await tester.tap(find.byType(LanguageButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(preference.value, const Locale('en'));
    preference.setCode(null); // déconnexion : le choix reste
    expect(preference.value, const Locale('en'));
  });
}
