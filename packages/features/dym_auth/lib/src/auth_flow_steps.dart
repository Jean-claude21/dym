import 'package:dym_core/dym_core.dart';

/// Étapes du parcours de connexion.
enum AuthStep {
  welcome,
  email,
  phone,
  code,

  /// Mot de passe oublié.
  reset,
  profile,
}

/// Erreur affichable du parcours (traduite par la vue).
enum AuthError {
  offline,
  generic,
  codeWrong,
  sessionExpired,
  emailInvalid,
  firstNameInvalid,
  zoneRequired,
  googleUnavailable,

  /// Aucun compte Google sur le téléphone.
  googleNoAccount,
  passwordWrong,
  passwordTooShort,
  passwordsDiffer,

  /// Un compte existe déjà avec cet email.
  accountExists,

  /// Numéro de téléphone incomplet (WhatsApp).
  phoneInvalid,

  /// Trop de codes demandés : réessayer plus tard.
  tooManyCodes,

  /// Conditions pas encore acceptées.
  termsRequired,
}

/// Message à montrer pour un refus, selon l'étape où il arrive.
AuthError authErrorFor(Failure failure, AuthStep step) => switch (failure) {
  RateLimitedFailure() when step == AuthStep.phone => AuthError.tooManyCodes,
  NetworkFailure() || RateLimitedFailure() => AuthError.offline,
  ValidationFailure() when step == AuthStep.phone => AuthError.phoneInvalid,
  NotFoundFailure(message: 'google_no_account') => AuthError.googleNoAccount,
  UnauthenticatedFailure() => AuthError.sessionExpired,
  // Un autre refus du serveur n'accuse pas l'adresse, déjà vérifiée ici.
  ValidationFailure(:final message)
      when step == AuthStep.email && message.toLowerCase().contains('email') =>
    AuthError.emailInvalid,
  _ => AuthError.generic,
};
