import 'dart:async';

import 'package:dym_auth/src/place/place_finder.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_data/dym_data.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:flutter/widgets.dart';
import 'package:neon_kit/neon_kit.dart';

/// Où en est la personne.
enum AuthStatus {
  /// Aucune session : bienvenue et connexion.
  signedOut,

  /// Session ouverte, profil à compléter (prénom, quartier).
  needsProfile,

  /// Prête : profil complet et rôle de l'app.
  ready,
}

/// État d'authentification et utilisateur connecté.
@immutable
class AuthState {
  const new(this.status, [this.me]);

  const new signedOut() : status = AuthStatus.signedOut, me = null;

  final AuthStatus status;
  final Me? me;
}

/// Opérations d'authentification utilisées par les écrans. Interface : les
/// tests de vues et de viewmodels la remplacent par une version simulée.
abstract interface class AuthService {
  /// App qui ouvre la session (rôle donné, trace de connexion).
  AccountApp get app;

  /// Vrai si la connexion Google est disponible ici.
  bool get googleAvailable;

  /// Utilisateur connecté, s'il est connu.
  Me? get me;

  /// Email de la session (affiché à sa propriétaire seulement).
  String? get email;

  /// Au démarrage : session enregistrée → état.
  Future<Result<AuthState>> bootstrap();

  Future<Result<void>> sendEmailCode(String email);

  Future<Result<AuthState>> verifyEmailCode(String email, String code);

  /// Email + mot de passe (comptes de test ; aucune vérification d'email).
  Future<Result<AuthState>> signInWithPassword(String email, String password);

  /// Crée le compte puis envoie le code qui prouve l'email.
  Future<Result<void>> signUpWithPassword(String email, String password);

  /// Mot de passe oublié : envoie un code.
  Future<Result<void>> requestPasswordReset(String email);

  /// Nouveau mot de passe avec le code reçu, puis connexion.
  Future<Result<AuthState>> resetPassword(
    String email,
    String code,
    String password,
  );

  /// `Ok(null)` : la personne a annulé le choix du compte Google.
  Future<Result<AuthState?>> signInWithGoogle();

  /// Connexion avec un `idToken` Google déjà obtenu (bouton Google du web).
  Future<Result<AuthState>> signInWithGoogleIdToken(String idToken);

  Future<Result<List<Country>>> countries();

  Future<Result<CountryConfig>> countryConfig(String countryCode);

  /// Choix du lieu : position, carte, recherche (spec 117).
  PlaceFinder get places;

  Future<Result<AuthState>> completeProfile({
    required String firstName,
    required String zoneId,
    required String locale,
  });

  /// Prénom et langue (C-PROF-01/07) ; nul : inchangé.
  Future<Result<AuthState>> updateProfile({String? firstName, String? locale});

  /// Langues proposées par la configuration (codes ISO 639-1).
  Future<Result<List<String>>> supportedLocales();

  Future<Result<void>> signOut();

  Future<Result<void>> deleteAccount();
}

/// Langue affichée : celle du profil, sinon celle choisie sur l'appareil
/// (écran d'entrée), sinon celle du téléphone (valeur nulle).
/// La racine de l'app l'écoute pour se traduire tout de suite.
class LocalePreference extends ValueNotifier<Locale?> {
  new({this._store}) : super(null);

  /// Choix gardé sur l'appareil ; nul en test.
  final DeviceLocaleStore? _store;
  String? _chosen;

  /// Langue choisie explicitement sur cet appareil.
  String? get chosen => _chosen;

  /// Relit le choix gardé, au démarrage.
  Future<void> load() async {
    _chosen = await _store?.read();
    setCode(null);
  }

  /// La personne choisit sa langue : appliquée et gardée.
  Future<void> choose(String code) async {
    _chosen = code;
    setCode(code);
    await _store?.write(code);
  }

  /// Code ISO 639-1 du profil ; nul ou vide : langue de l'appareil.
  void setCode(String? code) {
    final next = code == null || code.isEmpty ? _chosen : code;
    value = next == null || next.isEmpty ? null : Locale(next);
  }
}

/// Implémentation sur Neon (`neon_kit`) et les dépôts `dym_data`.
class NeonAuthService implements AuthService {
  new({
    required this._neon,
    required this._account,
    required this._reference,
    required this._google,
    required this.app,
    this._location = const PluginLocationProvider(),
    this._locale,
  }) : _discovery = DiscoveryRepository(_neon.data),
       _events = EventsRepository(
         _neon.data,
         app: EventApp.values.byName(app.name),
       );

  /// Langue de l'app, alignée sur le profil.
  final LocalePreference? _locale;

  final NeonClient _neon;
  final LocationProvider _location;
  final DiscoveryRepository _discovery;
  final EventsRepository _events;
  final AccountRepository _account;
  final ReferenceRepository _reference;
  final GoogleIdTokenProvider _google;

  @override
  final AccountApp app;

  @override
  Me? me;

  @override
  bool get googleAvailable => _google.isAvailable;

  @override
  String? get email => _neon.auth.currentSession?.email;

  @override
  Future<Result<AuthState>> bootstrap() async {
    switch (await _neon.auth.restore()) {
      case Ok(value: null):
        return const Ok(AuthState.signedOut());
      case Ok():
        return await _afterSession(recordSignIn: false);
      case Err(:final failure):
        return Err(failure);
    }
  }

  /// Compte créé ici et pas encore confirmé (mémoire seulement). Son code
  /// confirme l'email, puis le mot de passe ouvre la session. Un compte créé
  /// ailleurs n'entre jamais ici : son ancien mot de passe ne survit pas.
  ({String email, String password})? _unconfirmed;

  bool _awaitsConfirmation(String email) =>
      _unconfirmed?.email == email.trim().toLowerCase();

  @override
  Future<Result<void>> sendEmailCode(String email) => _awaitsConfirmation(email)
      ? _neon.auth.sendEmailConfirmation(email)
      : _neon.auth.sendEmailOtp(email);

  @override
  Future<Result<AuthState>> verifyEmailCode(String email, String code) async {
    if (_unconfirmed case final account? when _awaitsConfirmation(email)) {
      final confirmed = await _neon.auth.confirmEmail(email, code);
      if (confirmed case Err(:final failure)) return Err(failure);
      _unconfirmed = null;
      return await signInWithPassword(account.email, account.password);
    }
    final session = await _neon.auth.verifyEmailOtp(email, code);
    if (session case Err(:final failure)) return Err(failure);
    return await _afterSession(recordSignIn: true);
  }

  @override
  Future<Result<AuthState>> signInWithPassword(
    String email,
    String password,
  ) async {
    final session = await _neon.auth.signInWithPassword(email, password);
    if (session case Err(:final failure)) return Err(failure);
    return await _afterSession(recordSignIn: true);
  }

  @override
  Future<Result<void>> signUpWithPassword(String email, String password) async {
    final created = await _neon.auth.signUpWithPassword(email, password);
    if (created is Err) return created;
    _unconfirmed = (email: email.trim().toLowerCase(), password: password);
    return await _neon.auth.sendEmailConfirmation(email);
  }

  @override
  Future<Result<void>> requestPasswordReset(String email) =>
      _neon.auth.requestPasswordReset(email);

  @override
  Future<Result<AuthState>> resetPassword(
    String email,
    String code,
    String password,
  ) async {
    final reset = await _neon.auth.resetPassword(
      email: email,
      otp: code,
      password: password,
    );
    if (reset case Err(:final failure)) return Err(failure);
    return await signInWithPassword(email, password);
  }

  @override
  Future<Result<AuthState?>> signInWithGoogle() async {
    final token = await _google.obtainIdToken();
    switch (token) {
      case Err(:final failure):
        return Err(failure);
      case Ok(value: null):
        return const Ok(null);
      case Ok(:final value?):
        return await signInWithGoogleIdToken(value);
    }
  }

  @override
  Future<Result<AuthState>> signInWithGoogleIdToken(String idToken) async {
    final session = await _neon.signInWithGoogleIdToken(idToken);
    if (session case Err(:final failure)) return Err(failure);
    return await _afterSession(recordSignIn: true);
  }

  // ---------------------------------------------------------------- spec 105

  Future<Result<({bool available, bool simulated})>> whatsAppStatus() =>
      _neon.whatsAppStatus();

  Future<Result<String?>> whatsAppStart(String phone) =>
      _neon.whatsAppStart(phone);

  Future<Result<AuthState>> signInWithWhatsApp(
    String phone,
    String code,
  ) async {
    final session = await _neon.signInWithWhatsApp(phone, code);
    if (session case Err(:final failure)) return Err(failure);
    return await _afterSession(recordSignIn: true);
  }

  @override
  Future<Result<List<Country>>> countries() => _reference.countries();

  @override
  Future<Result<CountryConfig>> countryConfig(String countryCode) =>
      _reference.countryConfig(countryCode);

  @override
  late final PlaceFinder places = NeonPlaceFinder(
    discovery: _discovery,
    reference: _reference,
    events: _events,
    location: _location,
  );

  @override
  Future<Result<AuthState>> completeProfile({
    required String firstName,
    required String zoneId,
    required String locale,
  }) async {
    // Conditions cochées à l'écran : date et version gardées en base (0106).
    if (await _account.acceptTerms(app) case Err(:final failure)) {
      return Err(failure);
    }
    final result = await _account.completeProfile(
      firstName: firstName,
      zoneId: zoneId,
      app: app,
      locale: locale,
    );
    return result.map(_stateFor);
  }

  @override
  Future<Result<AuthState>> updateProfile({
    String? firstName,
    String? locale,
  }) async {
    final result = await _account.updateProfile(
      firstName: firstName,
      locale: locale,
    );
    if (result is Ok && locale != null) await _locale?.choose(locale);
    return result.map(_stateFor);
  }

  @override
  Future<Result<List<String>>> supportedLocales() =>
      _account.supportedLocales();

  @override
  Future<Result<void>> signOut() async {
    await _google.signOut();
    me = null;
    _locale?.setCode(null);
    return await _neon.auth.signOut();
  }

  @override
  Future<Result<void>> deleteAccount() async {
    final deleted = await _account.deleteMyAccount();
    if (deleted case Err(:final failure)) return Err(failure);
    return await signOut();
  }

  /// Après l'ouverture d'une session : trace de connexion (ou simple lecture
  /// au redémarrage), puis état. L'admin sans rôle admin est refusé et
  /// déconnecté ; la vendeuse déjà cliente reçoit le rôle vendeuse.
  Future<Result<AuthState>> _afterSession({required bool recordSignIn}) async {
    final result = recordSignIn
        ? await _account.recordSignIn(app)
        : await _account.me();
    switch (result) {
      case Err(:final failure):
        if (failure is ForbiddenFailure || failure is UnauthenticatedFailure) {
          await signOut();
        }
        return Err(failure);
      case Ok(:final value):
        if (app == AccountApp.admin && !value.hasRole(UserRole.admin)) {
          await signOut();
          return const Err(ForbiddenFailure('rôle admin requis'));
        }
        final profile = value.profile;
        if (app == AccountApp.vendor &&
            profile != null &&
            profile.zoneId != null &&
            !value.hasRole(UserRole.vendor)) {
          final upgraded = await _account.completeProfile(
            firstName: profile.firstName,
            zoneId: profile.zoneId!,
            app: app,
            locale: profile.locale,
          );
          return upgraded.map(_stateFor);
        }
        return Ok(_stateFor(value));
    }
  }

  AuthState _stateFor(Me value) {
    me = value;
    _locale?.setCode(value.profile?.locale);
    return AuthState(
      value.needsProfile ? AuthStatus.needsProfile : AuthStatus.ready,
      value,
    );
  }
}
