import 'dart:async';

import 'package:dym_auth/src/auth_service.dart';
import 'package:dym_auth/src/place/place_finder.dart';
import 'package:dym_auth/src/whatsapp_sign_in.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:stacked/stacked.dart';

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

/// Parcours bienvenue → email → code → profil, ou Google. Toute la logique est
/// ici ; les vues ne font qu'afficher et transmettre les gestes.
class AuthFlowViewModel extends BaseViewModel {
  new({
    required this._service,
    required this.onReady,
    this.onBrowse,
    this.placeStore,
    this.whatsApp,
    this.locale = 'fr',
    this.chosenLocale,
    this.supportedLocales,
    this.resendDelay = const Duration(seconds: 60),
    AuthStep initialStep = AuthStep.welcome,
    String initialEmail = '',
  }) : _step = initialStep,
       _email = initialEmail;

  final AuthService _service;

  /// Connexion WhatsApp (spec 105) ; nulle : pas proposée.
  final WhatsAppSignIn? whatsApp;

  /// Appelé quand le profil est complet : la personne entre dans l'app.
  final void Function(Me me) onReady;

  /// Découvrir sans compte (spec 093) : lieu choisi, sans session. Nul :
  /// parcours absent (vendeuse, livreur, admin).
  final void Function(DeliveryPlace place)? onBrowse;

  /// Lieu déjà choisi sur ce téléphone : repris, jamais redemandé (spec 117).
  final DeliveryPlaceStore? placeStore;

  PlaceFinder get places => _service.places;

  /// Lieu choisi pendant ce parcours, sinon celui de la visite.
  DeliveryPlace? get place => _place;
  DeliveryPlace? _place;

  /// Étape « où découvrir » : le profil sans prénom ni session.
  bool get browsing => _browsing;
  bool _browsing = false;

  bool get canBrowse => onBrowse != null;

  /// Langue de l'appareil.
  final String locale;

  /// Langue choisie sur l'écran d'entrée ; elle passe avant celle du pays.
  final String? Function()? chosenLocale;

  /// Langues traduites dans l'app ; nul : toutes acceptées.
  final List<String>? supportedLocales;

  /// Langue du profil (spec 068) : celle du pays choisi si l'app la parle
  /// (un téléphone réglé en anglais au Togo reçoit l'app en français), sinon
  /// celle de l'appareil. Modifiable ensuite dans « Moi ».
  String get profileLocale {
    if (chosenLocale?.call() case final chosen?) return chosen;
    final country = _countries
        .where((c) => c.code == _place?.countryCode)
        .firstOrNull
        ?.defaultLocale;
    final known = supportedLocales;
    if (country != null && (known == null || known.contains(country))) {
      return country;
    }
    return locale;
  }

  /// Délai avant de pouvoir renvoyer un code.
  final Duration resendDelay;

  static const codeLength = 6;
  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[a-zA-Z]{2,}$');

  AuthStep _step;
  String _email;
  String _code = '';
  int _resendSeconds = 0;
  Timer? _resendTimer;
  String _firstName = '';
  List<Country> _countries = const [];
  bool _termsAccepted = false;
  AuthError? _error;
  bool _codeRejected = false;

  AuthStep get step => _step;
  bool get googleAvailable => _service.googleAvailable;
  String get email => _email;
  bool get emailValid => _emailPattern.hasMatch(_email.trim());
  bool get emailTouched => _email.trim().isNotEmpty;
  String get code => _code;
  bool get codeRejected => _codeRejected;
  int get resendSeconds => _resendSeconds;
  bool get canResend => _resendSeconds == 0 && !isBusy;
  String get firstName => _firstName;
  bool get firstNameValid {
    final n = _firstName.trim().length;
    return n >= 1 && n <= 40;
  }

  List<Country> get countries => _countries;

  AuthError? get authError => _error;
  bool get canSubmitProfile => firstNameValid && _place != null && !isBusy;

  // --- bienvenue

  void chooseEmail() {
    _viaWhatsApp = false;
    _goTo(AuthStep.email);
  }

  /// « Découvrir sans compte » : choix du lieu.
  void chooseBrowse() {
    _browsing = true;
    _goTo(AuthStep.profile);
  }

  /// Lieu choisi : la visite s'ouvre tout de suite ; à l'inscription, il
  /// reste à valider le profil.
  void choosePlace(DeliveryPlace place) {
    _place = place;
    _clearError(notify: false);
    notifyListeners();
    if (_browsing) onBrowse?.call(place);
  }

  Future<void> chooseGoogle() async {
    if (!_service.googleAvailable) {
      _setError(AuthError.googleUnavailable);
      return;
    }
    _clearError();
    final result = await runBusyFuture(_service.signInWithGoogle());
    switch (result) {
      case Ok(value: null):
        break; // annulé : on reste sur la bienvenue, sans message
      case Ok(:final value?):
        await _handleState(value);
      case Err(:final failure):
        _setError(_errorFor(failure));
    }
  }

  // --- WhatsApp (spec 105)

  bool _whatsAppAvailable = false;
  bool _whatsAppSimulated = false;
  bool _viaWhatsApp = false;
  String _dialCode = '';
  String _phone = '';
  String? _simulatedCode;

  bool get whatsAppAvailable => _whatsAppAvailable;
  bool get viaWhatsApp => _viaWhatsApp;
  String get dialCode => _dialCode;
  String get phone => _phone;

  /// Code rendu en mode simulé (staging) : affiché, signalé « simulé ».
  String? get simulatedCode => _whatsAppSimulated ? _simulatedCode : null;

  /// Numéro international (+228…) : chiffres seuls, sans 0 de tête.
  String get phoneE164 {
    final digits = _phone
        .replaceAll(RegExp('[^0-9]'), '')
        .replaceFirst(RegExp('^0+'), '');
    return '$_dialCode$digits';
  }

  bool get phoneValid => RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(phoneE164);

  /// Indicatifs proposés (pays ouverts).
  List<Country> get dialCountries => _countries;

  /// Interroge le service une fois (bienvenue).
  Future<void> loadWhatsApp() async {
    final service = whatsApp;
    if (service == null) return;
    final status = await service.status();
    _whatsAppAvailable = status.available;
    _whatsAppSimulated = status.simulated;
    notifyListeners();
  }

  Future<void> chooseWhatsApp() async {
    _clearError();
    if (_countries.isEmpty) {
      final countries = await runBusyFuture(_service.countries());
      if (countries case Ok(:final value)) _countries = value;
    }
    if (_dialCode.isEmpty) {
      _dialCode = _countries.firstOrNull?.dialCode ?? '+228';
    }
    _goTo(AuthStep.phone);
  }

  void setDialCode(String value) {
    _dialCode = value;
    notifyListeners();
  }

  void setPhone(String value) {
    _phone = value;
    _clearError(notify: false);
    notifyListeners();
  }

  Future<void> submitPhone() async {
    final service = whatsApp;
    if (service == null) return;
    if (!phoneValid) {
      _setError(AuthError.phoneInvalid);
      return;
    }
    _clearError();
    final result = await runBusyFuture(service.send(phoneE164));
    switch (result) {
      case Ok(:final value):
        _viaWhatsApp = true;
        _simulatedCode = value;
        _code = '';
        _codeRejected = false;
        _startResendTimer();
        _goTo(AuthStep.code);
      case Err(:final failure):
        _setError(_errorFor(failure));
    }
  }

  // --- email

  void setEmail(String value) {
    _email = value;
    _clearError(notify: false);
    notifyListeners();
  }

  Future<void> submitEmail() async {
    if (!emailValid) {
      _setError(AuthError.emailInvalid);
      return;
    }
    _clearError();
    final result = await runBusyFuture(
      _service.sendEmailCode(_email.trim().toLowerCase()),
    );
    switch (result) {
      case Ok():
        _code = '';
        _codeRejected = false;
        _startResendTimer();
        _goTo(AuthStep.code);
      case Err(:final failure):
        _setError(_errorFor(failure));
    }
  }

  // --- mot de passe

  /// Longueur demandée par le service de connexion.
  static const minPasswordLength = 8;

  bool _creating = true;
  String _password = '';
  String _passwordAgain = '';
  String _resetCode = '';

  /// Créer un compte (vrai) ou se connecter (faux).
  bool get creating => _creating;

  void toggleCreating() {
    _creating = !_creating;
    _password = '';
    _passwordAgain = '';
    _clearError(notify: false);
    notifyListeners();
  }

  void setPassword(String value) {
    _password = value;
    _clearError(notify: false);
    notifyListeners();
  }

  void setPasswordAgain(String value) {
    _passwordAgain = value;
    _clearError(notify: false);
    notifyListeners();
  }

  void setResetCode(String value) {
    _resetCode = value;
    _clearError(notify: false);
    notifyListeners();
  }

  String get _address => _email.trim().toLowerCase();

  /// Nouveau mot de passe : assez long, et le même deux fois.
  AuthError? get _newPasswordError {
    if (_password.length < minPasswordLength) return AuthError.passwordTooShort;
    if (_password != _passwordAgain) return AuthError.passwordsDiffer;
    return null;
  }

  Future<void> submitPassword() async {
    if (isBusy) return;
    if (!emailValid) return _setError(AuthError.emailInvalid);
    if (_password.isEmpty) return _setError(AuthError.passwordWrong);
    _clearError();
    final result = await runBusyFuture(
      _service.signInWithPassword(_address, _password),
    );
    switch (result) {
      case Ok(:final value):
        await _handleState(value);
      case Err(failure: ValidationFailure() || UnauthenticatedFailure()):
        _setError(AuthError.passwordWrong);
      case Err(:final failure):
        _setError(_errorFor(failure));
    }
  }

  /// Crée le compte ; le code reçu par email l'ouvre.
  Future<void> submitSignUp() async {
    if (isBusy) return;
    if (!emailValid) return _setError(AuthError.emailInvalid);
    if (_newPasswordError case final error?) return _setError(error);
    _clearError();
    final result = await runBusyFuture(
      _service.signUpWithPassword(_address, _password),
    );
    switch (result) {
      case Ok():
        _code = '';
        _codeRejected = false;
        _startResendTimer();
        _goTo(AuthStep.code);
      case Err(failure: ConflictFailure()):
        // Déjà inscrite : l'écran passe à la connexion, l'email reste.
        _creating = false;
        _password = '';
        _passwordAgain = '';
        _setError(AuthError.accountExists);
      case Err(:final failure):
        _setError(_errorFor(failure));
    }
  }

  Future<void> requestReset() async {
    if (isBusy) return;
    if (!emailValid) return _setError(AuthError.emailInvalid);
    _clearError();
    final result = await runBusyFuture(_service.requestPasswordReset(_address));
    switch (result) {
      case Ok():
        _resetCode = '';
        _password = '';
        _passwordAgain = '';
        _startResendTimer();
        _goTo(AuthStep.reset);
      case Err(:final failure):
        _setError(_errorFor(failure));
    }
  }

  Future<void> submitReset() async {
    if (isBusy) return;
    if (_resetCode.length != codeLength) return _setError(AuthError.codeWrong);
    if (_newPasswordError case final error?) return _setError(error);
    _clearError();
    final result = await runBusyFuture(
      _service.resetPassword(_address, _resetCode, _password),
    );
    switch (result) {
      case Ok(:final value):
        _resendTimer?.cancel();
        await _handleState(value);
      case Err(failure: ValidationFailure() || UnauthenticatedFailure()):
        _setError(AuthError.codeWrong);
      case Err(:final failure):
        _setError(_errorFor(failure));
    }
  }

  // --- code

  void setCode(String value) {
    _code = value;
    _codeRejected = false;
    _clearError(notify: false);
    notifyListeners();
    if (value.length == codeLength) unawaited(verifyCode());
  }

  Future<void> verifyCode() async {
    if (_code.length != codeLength || isBusy) return;
    _clearError();
    final wa = whatsApp;
    final result = await runBusyFuture(
      _viaWhatsApp && wa != null
          ? wa.verify(phoneE164, _code)
          : _service.verifyEmailCode(_email.trim().toLowerCase(), _code),
    );
    switch (result) {
      case Ok(:final value):
        await _handleState(value);
      case Err(:final failure):
        if (failure is ValidationFailure || failure is UnauthenticatedFailure) {
          _codeRejected = true;
          _setError(AuthError.codeWrong);
        } else {
          _setError(_errorFor(failure));
        }
    }
  }

  Future<void> resendCode() async {
    if (!canResend) return;
    _clearError();
    final wa = whatsApp;
    if (_viaWhatsApp && wa != null) {
      final sent = await runBusyFuture(wa.send(phoneE164));
      switch (sent) {
        case Ok(:final value):
          _simulatedCode = value;
          _code = '';
          _codeRejected = false;
          _startResendTimer();
          notifyListeners();
        case Err(:final failure):
          _setError(_errorFor(failure));
      }
      return;
    }
    final result = await runBusyFuture(
      _service.sendEmailCode(_email.trim().toLowerCase()),
    );
    switch (result) {
      case Ok():
        _code = '';
        _codeRejected = false;
        _startResendTimer();
        notifyListeners();
      case Err(:final failure):
        _setError(_errorFor(failure));
    }
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    _resendSeconds = resendDelay.inSeconds;
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _resendSeconds = (_resendSeconds - 1).clamp(0, resendDelay.inSeconds);
      if (_resendSeconds == 0) timer.cancel();
      notifyListeners();
    });
  }

  // --- profil

  /// Ouvre l'étape profil (après connexion ou au démarrage).
  Future<void> startProfile() async {
    _browsing = false;
    _goTo(AuthStep.profile);
    // Lieu de la visite : repris s'il n'est pas à un autre compte.
    final known = await placeStore?.load();
    if (known != null && known.owner == null) _place ??= known;
    notifyListeners();
    await loadCountries();
  }

  /// Pays ouverts : la langue du profil suit celui du lieu.
  Future<void> loadCountries() async {
    if (_countries.isNotEmpty) return;
    switch (await runBusyFuture(_service.countries())) {
      case Err(:final failure):
        _setError(_errorFor(failure));
      case Ok(:final value):
        _countries = value;
        notifyListeners();
    }
  }

  void setFirstName(String value) {
    _firstName = value;
    _clearError(notify: false);
    notifyListeners();
  }

  /// Case « J'accepte » du profil.
  bool get termsAccepted => _termsAccepted;

  void setTermsAccepted({required bool accepted}) {
    _termsAccepted = accepted;
    _clearError(notify: false);
    notifyListeners();
  }

  Future<void> submitProfile() async {
    if (!firstNameValid) {
      _setError(AuthError.firstNameInvalid);
      return;
    }
    final place = _place;
    if (place == null) {
      _setError(AuthError.zoneRequired);
      return;
    }
    if (!_termsAccepted) {
      _setError(AuthError.termsRequired);
      return;
    }
    _clearError();
    final result = await runBusyFuture(
      _service.completeProfile(
        firstName: _firstName.trim(),
        zoneId: place.zoneId,
        locale: profileLocale,
      ),
    );
    switch (result) {
      case Ok(:final value):
        await placeStore?.save(place.ownedBy(value.me?.userId));
        await _handleState(value);
      case Err(:final failure):
        _setError(_errorFor(failure));
    }
  }

  // --- navigation

  /// Retour à l'étape précédente ; `false` si on est déjà au début.
  bool back() {
    switch (_step) {
      case AuthStep.welcome:
        return false;
      case AuthStep.email || AuthStep.phone:
        _goTo(AuthStep.welcome);
      case AuthStep.code:
        _resendTimer?.cancel();
        _goTo(_viaWhatsApp ? AuthStep.phone : AuthStep.email);
      case AuthStep.reset:
        _resendTimer?.cancel();
        _creating = false;
        _password = '';
        _passwordAgain = '';
        _goTo(AuthStep.email);
      case AuthStep.profile:
        // Visiteuse : retour à la bienvenue ; session ouverte : obligatoire.
        if (!_browsing) return false;
        _browsing = false;
        _goTo(AuthStep.welcome);
    }
    return true;
  }

  void changeEmail() {
    _resendTimer?.cancel();
    _goTo(_viaWhatsApp ? AuthStep.phone : AuthStep.email);
  }

  Future<void> _handleState(AuthState state) async {
    switch (state.status) {
      case AuthStatus.ready:
        onReady(state.me!);
      case AuthStatus.needsProfile:
        await startProfile();
      case AuthStatus.signedOut:
        _goTo(AuthStep.welcome);
    }
  }

  void _goTo(AuthStep step) {
    _step = step;
    _error = null;
    notifyListeners();
  }

  void _setError(AuthError error) {
    _error = error;
    if (error == AuthError.sessionExpired) _step = AuthStep.email;
    notifyListeners();
  }

  void _clearError({bool notify = true}) {
    if (_error == null) return;
    _error = null;
    if (notify) notifyListeners();
  }

  AuthError _errorFor(Failure failure) => switch (failure) {
    RateLimitedFailure() when _step == AuthStep.phone => AuthError.tooManyCodes,
    NetworkFailure() || RateLimitedFailure() => AuthError.offline,
    ValidationFailure() when _step == AuthStep.phone => AuthError.phoneInvalid,
    NotFoundFailure(message: 'google_no_account') => AuthError.googleNoAccount,
    UnauthenticatedFailure() => AuthError.sessionExpired,
    // Un autre refus du serveur n'accuse pas l'adresse, déjà vérifiée ici.
    ValidationFailure(:final message)
        when _step == AuthStep.email &&
            message.toLowerCase().contains('email') =>
      AuthError.emailInvalid,
    _ => AuthError.generic,
  };

  @override
  void dispose() {
    _resendTimer?.cancel();
    super.dispose();
  }
}
