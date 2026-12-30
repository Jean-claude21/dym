/// Parcours de connexion DYM (bienvenue, email + code, Google, profil),
/// partagé par les apps.
library;

export 'src/auth_flow_view.dart';
export 'src/auth_flow_viewmodel.dart'
    show AuthError, AuthFlowViewModel, AuthStep, ZoneLocation;
export 'src/auth_service.dart';
export 'src/legal_links.dart';
export 'src/steps/welcome_step.dart' show LanguageButton;
export 'src/whatsapp_sign_in.dart';
export 'src/widgets/step_scaffold.dart' show AuthErrorBanner;
