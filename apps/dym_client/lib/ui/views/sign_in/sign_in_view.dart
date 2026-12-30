import 'package:dym_auth/dym_auth.dart';
import 'package:dym_client/app/app.locator.dart';
import 'package:dym_client/ui/navigation.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:flutter/widgets.dart';

/// Connexion (parcours partagé `dym_auth`), puis accueil.
class SignInView extends StatelessWidget {
  const new({super.key, this.startWithProfile = false});

  /// Session déjà ouverte, profil à compléter.
  final bool startWithProfile;

  @override
  Widget build(BuildContext context) => AuthFlowView(
    service: locator<AuthService>(),
    whatsApp: locator.isRegistered<WhatsAppSignIn>()
        ? locator<WhatsAppSignIn>()
        : null,
    startWithProfile: startWithProfile,
    legalBase: locator.isRegistered<DymEnvironment>()
        ? locator<DymEnvironment>().functionsUrl
        : null,
    localePreference: locator.isRegistered<LocalePreference>()
        ? locator<LocalePreference>()
        : null,
    onReady: (_) => StackedAppNavigator().toHome(),
    onBrowse: (zoneId, countryCode) async {
      await locator<VisitorPlaceStore>().save(
        VisitorPlace(zoneId: zoneId, countryCode: countryCode),
      );
      StackedAppNavigator().toHome();
    },
  );
}
