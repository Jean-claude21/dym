import 'package:dym_auth/dym_auth.dart';
import 'package:dym_auth/src/place/place_viewmodels.dart';
import 'package:dym_auth/testing.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_auth_service.dart';

const _be = DeliveryPlace(
  zoneId: 'z-be',
  countryCode: 'TG',
  latitude: 6.137,
  longitude: 1.24,
  name: 'Bè',
  city: 'Lomé',
);

void main() {
  late FakeAuthService service;
  late List<Me> ready;
  late AuthFlowViewModel vm;

  setUp(() {
    service = FakeAuthService();
    ready = [];
    vm = AuthFlowViewModel(service: service, onReady: ready.add);
  });

  tearDown(() => vm.dispose());

  test('email mal formé : aucune requête', () async {
    vm
      ..chooseEmail()
      ..setEmail('awa@');
    expect(vm.emailValid, isFalse);
    await vm.submitEmail();
    expect(service.calls, isEmpty);
    expect(vm.authError, AuthError.emailInvalid);
  });

  test(
    "refus du serveur : l'adresse n'est accusée que si c'est elle",
    () async {
      vm
        ..chooseEmail()
        ..setEmail('awa@example.com')
        ..setPassword('motdepasse')
        ..setPasswordAgain('motdepasse');
      service.signUpResult = const Err(ValidationFailure('Origin is required'));
      await vm.submitSignUp();
      expect(vm.authError, AuthError.generic);
      service.signUpResult = const Err(ValidationFailure('Invalid email'));
      await vm.submitSignUp();
      expect(vm.authError, AuthError.emailInvalid);
    },
  );

  test('parcours email complet : code, profil, prête', () async {
    vm
      ..chooseEmail()
      ..setEmail('  Awa.Mensah@Gmail.com ');
    await vm.submitEmail();
    expect(service.calls.single, 'send:awa.mensah@gmail.com');
    expect(vm.step, AuthStep.code);
    expect(vm.resendSeconds, 60);

    vm.setCode('482913');
    await pumpEventQueue();
    expect(service.calls.last, 'verify:awa.mensah@gmail.com:482913');
    expect(vm.step, AuthStep.profile);
    // La position n'est jamais demandée d'office (spec 117, critère 1).
    expect(service.places.calls, isEmpty);

    vm
      ..setFirstName(' Awa ')
      ..choosePlace(_be)
      ..setTermsAccepted(accepted: true);
    expect(vm.canSubmitProfile, isTrue);
    await vm.submitProfile();
    expect(service.calls.last, 'profile:Awa:z-be:fr');
    expect(ready.single.profile?.firstName, 'Awa');
  });

  test('code faux : message, cases en rouge, on peut corriger', () async {
    service.verifyResult = const Err(ValidationFailure('INVALID_OTP'));
    vm
      ..chooseEmail()
      ..setEmail('awa@example.com');
    await vm.submitEmail();
    vm.setCode('000000');
    await pumpEventQueue();
    expect(vm.authError, AuthError.codeWrong);
    expect(vm.codeRejected, isTrue);
    expect(vm.step, AuthStep.code);
    vm.setCode('1');
    expect(vm.codeRejected, isFalse);
    expect(vm.authError, isNull);
  });

  test(
    "réseau coupé à l'envoi : « Pas de connexion », email conservé",
    () async {
      service.sendResult = const Err(NetworkFailure('hors ligne'));
      vm
        ..chooseEmail()
        ..setEmail('awa@example.com');
      await vm.submitEmail();
      expect(vm.authError, AuthError.offline);
      expect(vm.step, AuthStep.email);
      expect(vm.email, 'awa@example.com');
    },
  );

  test('Google annulé : retour sans message', () async {
    await vm.chooseGoogle();
    expect(service.calls, ['google']);
    expect(vm.authError, isNull);
    expect(vm.step, AuthStep.welcome);
  });

  test('Google : compte existant → prête directement', () async {
    service.googleResult = Ok(
      AuthState(AuthStatus.ready, FakeAuthService.readyMe()),
    );
    await vm.chooseGoogle();
    expect(ready, hasLength(1));
  });

  test('Google non configuré : message dédié', () async {
    service.googleAvailable = false;
    await vm.chooseGoogle();
    expect(vm.authError, AuthError.googleUnavailable);
    expect(service.calls, isEmpty);
  });

  test('Google sans compte sur le téléphone : message dédié', () async {
    service.googleResult = const Err(NotFoundFailure('google_no_account'));
    await vm.chooseGoogle();
    expect(vm.authError, AuthError.googleNoAccount);
  });

  test('inscription : mot de passe court ou différent, rien envoyé', () async {
    vm
      ..chooseEmail()
      ..setEmail('awa@exemple.com')
      ..setPassword('court')
      ..setPasswordAgain('court');
    await vm.submitSignUp();
    expect(vm.authError, AuthError.passwordTooShort);
    vm
      ..setPassword('bissap-glace')
      ..setPasswordAgain('bissap-chaud');
    await vm.submitSignUp();
    expect(vm.authError, AuthError.passwordsDiffer);
    expect(service.calls, isEmpty);
    vm.setPasswordAgain('bissap-glace');
    await vm.submitSignUp();
    expect(service.calls.single, 'signUp:awa@exemple.com');
    expect(vm.step, AuthStep.code);
  });

  test('inscription : email déjà connu, on passe à la connexion', () async {
    service.signUpResult = const Err(ConflictFailure('déjà'));
    vm
      ..chooseEmail()
      ..setEmail('awa@exemple.com')
      ..setPassword('bissap-glace')
      ..setPasswordAgain('bissap-glace');
    await vm.submitSignUp();
    expect(vm.step, AuthStep.email);
    expect(vm.creating, isFalse);
    expect(vm.authError, AuthError.accountExists);
  });

  test('mot de passe oublié : code, nouveau mot de passe, connexion', () async {
    vm
      ..chooseEmail()
      ..setEmail('awa@exemple.com');
    await vm.requestReset();
    expect(vm.step, AuthStep.reset);
    vm
      ..setPassword('bissap-glace')
      ..setPasswordAgain('bissap-glace');
    await vm.submitReset();
    expect(vm.authError, AuthError.codeWrong, reason: 'code manquant');
    vm.setResetCode('482913');
    await vm.submitReset();
    expect(service.calls, contains('reset:awa@exemple.com:482913'));
  });

  test('profil : conditions non acceptées, aucune requête', () async {
    await vm.startProfile();
    vm
      ..setFirstName('Awa')
      ..choosePlace(_be);
    await vm.submitProfile();
    expect(vm.authError, AuthError.termsRequired);
    expect(service.calls.where((c) => c.startsWith('profile:')), isEmpty);
  });

  test('profil : prénom ou quartier manquant refusés sans requête', () async {
    await vm.startProfile();
    await vm.submitProfile();
    expect(vm.authError, AuthError.firstNameInvalid);
    vm.setFirstName('Awa');
    await vm.submitProfile();
    expect(vm.authError, AuthError.zoneRequired);
    expect(service.calls.where((c) => c.startsWith('profile')), isEmpty);
  });

  test("session expirée pendant le profil : retour à l'email", () async {
    service.profileResult = const Err(UnauthenticatedFailure('expirée'));
    await vm.startProfile();
    vm
      ..setFirstName('Awa')
      ..choosePlace(_be)
      ..setTermsAccepted(accepted: true);
    await vm.submitProfile();
    expect(vm.authError, AuthError.sessionExpired);
    expect(vm.step, AuthStep.email);
  });

  test('retour : code → email → bienvenue ; profil sans retour', () async {
    vm
      ..chooseEmail()
      ..setEmail('awa@example.com');
    await vm.submitEmail();
    expect(vm.back(), isTrue);
    expect(vm.step, AuthStep.email);
    expect(vm.back(), isTrue);
    expect(vm.step, AuthStep.welcome);
    expect(vm.back(), isFalse);
    await vm.startProfile();
    expect(vm.back(), isFalse);
  });

  test('position : trois causes, trois réponses (critère 6)', () async {
    final finder = MemoryPlaceFinder();
    final choice = PlaceChoiceViewModel(finder: finder);
    addTearDown(choice.dispose);
    expect((await choice.useMyPosition())?.zoneId, 'tokoin');
    expect(choice.issue, isNull);
    expect(finder.calls.last, 'chosen:position');

    for (final (answer, issue) in <(Result<GeoPoint?>, PlaceIssue)>[
      (const Err(ForbiddenFailure('refusée')), PlaceIssue.refused),
      (const Ok(null), PlaceIssue.off),
      (const Err(UnknownFailure('délai')), PlaceIssue.failed),
    ]) {
      finder.position = answer;
      expect(await choice.useMyPosition(), isNull);
      expect(choice.issue, issue);
    }
  });

  test('carte : nom du point, recherche, validation', () async {
    final finder = MemoryPlaceFinder(
      known: const [
        KnownPlace(
          name: 'Cocody',
          cityName: 'Abidjan',
          latitude: 5.35,
          longitude: -3.98,
        ),
      ],
    );
    final map = PlaceMapViewModel(finder: finder, searchDelay: Duration.zero);
    addTearDown(map.dispose);
    await map.load();
    expect(map.close, isFalse, reason: 'aucun repère : vue large');
    expect(map.place?.name, 'Tokoin');
    map.searchChanged('coc');
    await pumpEventQueue();
    expect(map.results.single.name, 'Cocody');
    finder.known = const [];
    map.searchChanged('zzz');
    await pumpEventQueue();
    expect(map.noResult, isTrue);
    finder.place = null;
    await map.moved(const GeoPoint(5.35, -3.98));
    expect(map.unnamed, isTrue);
    expect(map.confirm(), isNull, reason: 'rien à valider sans nom');
  });

  test('inscription : le lieu de la visite est repris, puis gardé', () async {
    final store = DeliveryPlaceStore(persist: false)..value = _be;
    final service = FakeAuthService();
    final vm = AuthFlowViewModel(
      service: service,
      onReady: (_) {},
      placeStore: store,
    );
    addTearDown(vm.dispose);
    await vm.startProfile();
    expect(vm.place, _be);
    vm
      ..setFirstName('Awa')
      ..setTermsAccepted(accepted: true);
    await vm.submitProfile();
    expect(service.calls.last, 'profile:Awa:z-be:fr');
    expect(store.value?.owner, 'u1');
    expect(store.value?.latitude, _be.latitude);
  });

  test('langue du profil : celle du pays si l’app la parle', () async {
    final service = FakeAuthService();
    final vm = AuthFlowViewModel(
      service: service,
      onReady: (_) {},
      locale: 'en',
      supportedLocales: const ['fr', 'en'],
    );
    await vm.startProfile();
    vm
      ..setFirstName('Awa')
      ..choosePlace(_be)
      ..setTermsAccepted(accepted: true);
    await vm.submitProfile();
    expect(service.calls.last, endsWith(':fr'), reason: 'téléphone en anglais');

    final other = AuthFlowViewModel(
      service: FakeAuthService(),
      onReady: (_) {},
      locale: 'en',
      supportedLocales: const ['en'],
    );
    await other.startProfile();
    other.choosePlace(_be);
    expect(other.profileLocale, 'en', reason: 'langue du pays non traduite');
  });

  test('découvrir sans compte : quartier choisi, sans prénom ni session '
      '(spec 093)', () async {
    final places = <String>[];
    final visitor = AuthFlowViewModel(
      service: service,
      onReady: ready.add,
      onBrowse: (place) => places.add('${place.zoneId}/${place.countryCode}'),
    );
    addTearDown(visitor.dispose);
    expect(visitor.canBrowse, isTrue);
    visitor.chooseBrowse();
    expect(visitor.step, AuthStep.profile);
    expect(visitor.browsing, isTrue);
    expect(service.places.calls, isEmpty, reason: 'rien sans geste');
    visitor.choosePlace(_be);
    expect(places, ['z-be/TG']);
    expect(ready, isEmpty, reason: 'aucune session ouverte');
    expect(visitor.back(), isTrue);
    expect(visitor.step, AuthStep.welcome);
    expect(vm.canBrowse, isFalse, reason: 'absent sans rappel');
  });
}
