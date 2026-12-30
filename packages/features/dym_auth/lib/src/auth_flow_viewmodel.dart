import 'dart:async';

import 'package:dym_auth/src/auth_service.dart';
import 'package:dym_auth/src/whatsapp_sign_in.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_models/dym_models.dart';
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

/// Résultat d'une demande de position.
enum ZoneLocation {
  /// Quartier trouvé et choisi.
  found,

  /// Quartier trouvé dans un pays non proposé.
  outside,

  /// Position refusée ou impossible à obtenir.
  unavailable,
}

/// Parcours bienvenue → email → code → profil, ou Google. Toute la logique est
/// ici ; les vues ne font qu'afficher et transmettre les gestes.
class AuthFlowViewModel extends BaseViewModel {
  new({
    required this._service,
    required this.onReady,
    this.onBrowse,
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

  /// Découvrir sans compte (spec 093) : quartier et pays choisis, sans
  /// session. Nul : parcours absent (vendeuse, livreur, admin).
  final void Function(String zoneId, String countryCode)? onBrowse;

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
    final country = _config?.country.defaultLocale;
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
  String? _countryCode;
  CountryConfig? _config;
  String? _zoneId;
  bool _locating = false;
  bool _termsAccepted = false;
  ZoneLocation? _location;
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
  String? get countryCode => _countryCode;
  CountryConfig? get config => _config;

  /// Quartiers proposés (toutes les villes actives du pays).
  List<Zone> get zones => _config?.zones ?? const [];
  String? get zoneId => _zoneId;
  Zone? get selectedZone => zones.where((z) => z.id == _zoneId).firstOrNull;

  /// Recherche de la position en cours.
  bool get locating => _locating;

  /// Résultat de la dernière demande de position (rien avant la demande).
  ZoneLocation? get location => _location;

  /// Nom de la ville d'un quartier.
  String? cityNameOf(Zone zone) =>
      _config?.cities.where((c) => c.id == zone.cityId).firstOrNull?.name;

  AuthError? get authError => _error;
  bool get canSubmitProfile =>
      (_browsing || firstNameValid) && _zoneId != null && !isBusy;

  // --- bienvenue

  void chooseEmail() {
    _viaWhatsApp = false;
    _goTo(AuthStep.email);
  }

  /// « Découvrir sans compte » : choix du quartier (position ou liste).
  Future<void> chooseBrowse() async {
    _browsing = true;
    await startProfile();
  }

  /// Quartier choisi : l'app s'ouvre en visiteuse.
  void submitBrowse() {
    final zone = _zoneId;
    final country = _countryCode;
    if (zone == null || country == null) {
      _setError(AuthError.zoneRequired);
      return;
    }
    onBrowse?.call(zone, country);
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
    _goTo(AuthStep.profile);
    await loadZones();
    // Pays et quartier détectés d'emblée depuis la position (aucun pays figé) ;
    // sans position, la personne choisit dans la liste.
    if (_countries.isNotEmpty) await locate();
  }

  Future<void> loadZones() async {
    _clearError();
    final countries = await runBusyFuture(_service.countries());
    switch (countries) {
      case Err(:final failure):
        _setError(_errorFor(failure));
        return;
      case Ok(:final value):
        _countries = value;
    }
    if (_countries.isEmpty) {
      _setError(AuthError.generic);
      return;
    }
    await selectCountry(_countryCode ?? _countries.first.code);
  }

  Future<void> selectCountry(String code) async {
    _countryCode = code;
    _zoneId = null;
    notifyListeners();
    final result = await runBusyFuture(_service.countryConfig(code));
    switch (result) {
      case Ok(:final value):
        _config = value;
        notifyListeners();
      case Err(:final failure):
        _setError(_errorFor(failure));
    }
  }

  void setFirstName(String value) {
    _firstName = value;
    _clearError(notify: false);
    notifyListeners();
  }

  /// Quartier le plus proche de la position ; le pays suit le quartier
  /// trouvé.
  Future<void> locate() async {
    if (_locating) return;
    _locating = true;
    _location = null;
    _clearError(notify: false);
    notifyListeners();
    final result = await _service.locateZone();
    _locating = false;
    switch (result) {
      // Hors zone (spec 065) : ni pays ni quartier imposés ; la personne
      // peut choisir un quartier desservi (commander pour un proche).
      case Ok(value: final match?) when !match.covered:
        _location = ZoneLocation.outside;
      case Ok(value: final match?):
        if (match.countryCode != _countryCode &&
            _countries.any((c) => c.code == match.countryCode)) {
          await selectCountry(match.countryCode);
        }
        if (zones.any((z) => z.id == match.zoneId)) {
          _location = ZoneLocation.found;
          _zoneId = match.zoneId;
        } else {
          _location = ZoneLocation.outside;
        }
      case Ok() || Err():
        _location = ZoneLocation.unavailable;
    }
    notifyListeners();
  }

  void selectZone(String zoneId) {
    _zoneId = zoneId;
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
    final zone = _zoneId;
    if (zone == null) {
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
        zoneId: zone,
        locale: profileLocale,
      ),
    );
    switch (result) {
      case Ok(:final value):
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
    ValidationFailure() when _step == AuthStep.email => AuthError.emailInvalid,
    _ => AuthError.generic,
  };

  @override
  void dispose() {
    _resendTimer?.cancel();
    super.dispose();
  }
}
