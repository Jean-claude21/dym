import 'package:dio/dio.dart';
import 'package:dym_core/dym_core.dart';
import 'package:http/http.dart' as http;
import 'package:neon_kit/src/auth/credentials_adapter.dart'
    if (dart.library.js_interop) 'package:neon_kit/src/auth/credentials_adapter_web.dart';
import 'package:neon_kit/src/auth/neon_auth_client.dart';
import 'package:neon_kit/src/config.dart';
import 'package:neon_kit/src/data/neon_data_client.dart';
import 'package:neon_kit/src/data/offline_cache.dart';
import 'package:neon_kit/src/functions/neon_functions_client.dart';
import 'package:neon_kit/src/live/neon_live_client.dart';
import 'package:neon_kit/src/retry.dart';
import 'package:neon_kit/src/session.dart';
import 'package:neon_kit/src/storage/object_uploader.dart';

/// Point d'entrée unique vers Neon : [auth], [data] (Data API), [functions].
class NeonClient {
  /// Crée le client. [adapter], [httpClient], [clock] et [sleep] servent aux
  /// tests ; en production, les valeurs par défaut s'appliquent.
  factory({
    required NeonConfig config,
    required SessionStore sessionStore,
    HttpClientAdapter? adapter,
    http.Client? httpClient,
    DateTime Function()? clock,
    Future<void> Function(Duration)? sleep,
    ResponseCacheStore? offlineCache,
  }) {
    final policy = RetryPolicy(
      maxRetries: config.maxRetries,
      baseDelay: config.retryBaseDelay,
    );

    Dio dioFor(Uri base) {
      final dio = Dio(
        BaseOptions(
          baseUrl: base.toString(),
          connectTimeout: config.connectTimeout,
          receiveTimeout: config.receiveTimeout,
          contentType: Headers.jsonContentType,
        ),
      );
      if (adapter != null) dio.httpClientAdapter = adapter;
      return dio;
    }

    final authDio = dioFor(config.authUrl);
    // Navigateur : cookies de session et origine envoyés par le navigateur.
    final browser = credentialsAdapter();
    if (browser == null) {
      // Téléphone : sans origine, Neon Auth refuse l'inscription et le mot de
      // passe oublié (MISSING_ORIGIN, constaté le 2027-01-02, spec 122).
      authDio.options.headers['origin'] = config.authUrl.origin;
    } else if (adapter == null) {
      authDio.httpClientAdapter = browser;
    }
    authDio.interceptors.add(
      RetryInterceptor(dio: authDio, policy: policy, sleep: sleep),
    );
    final auth = NeonAuthClient(
      dio: authDio,
      config: config,
      store: sessionStore,
      clock: clock,
    );

    final functionsDio = dioFor(config.functionsUrl);
    functionsDio.interceptors.addAll([
      NeonAuthInterceptor(dio: functionsDio, auth: auth),
      RetryInterceptor(dio: functionsDio, policy: policy, sleep: sleep),
    ]);

    // Stockage d'objets : URL absolues présignées, sans jeton.
    final uploadDio = Dio(
      BaseOptions(
        connectTimeout: config.connectTimeout,
        receiveTimeout: config.receiveTimeout,
      ),
    );
    if (adapter != null) uploadDio.httpClientAdapter = adapter;
    uploadDio.interceptors.add(
      RetryInterceptor(dio: uploadDio, policy: policy, sleep: sleep),
    );

    return NeonClient._(
      auth: auth,
      data: NeonDataClient(
        config: config,
        auth: auth,
        httpClient: httpClient,
        offlineCache: offlineCache,
      ),
      functions: NeonFunctionsClient(dio: functionsDio),
      uploads: NeonObjectUploader(dio: uploadDio),
      live: NeonLiveClient(
        functionsUrl: config.functionsUrl,
        token: auth.validAccessToken,
      ),
    );
  }

  new _({
    required this.auth,
    required this.data,
    required this.functions,
    required this.uploads,
    required this.live,
  });

  /// Passerelle temps réel des Functions (spec 067).
  final NeonLiveClient live;

  /// Authentification et session.
  final NeonAuthClient auth;

  /// Data API (lectures et CRUD sous RLS).
  final NeonDataClient data;

  /// Functions (effets externes).
  final NeonFunctionsClient functions;

  /// Envoi d'objets vers des URL présignées.
  final NeonObjectUploader uploads;

  /// Connexion Google (spec 102). Neon Auth ignore le jeton Google envoyé par
  /// l'app : la Function `/v1/auth/google` le vérifie auprès de Google et
  /// rend un code à usage unique, qui ouvre une session Neon Auth standard.
  Future<Result<NeonSession>> signInWithGoogleIdToken(String idToken) async {
    final bridge = await functions.postPublic<({String email, String code})>(
      '/v1/auth/google',
      body: {'idToken': idToken},
      decode: (json) {
        final map = json! as Map;
        return (email: map['email'] as String, code: map['code'] as String);
      },
    );
    return switch (bridge) {
      Err(:final failure) => Err(failure),
      Ok(:final value) => await auth.verifyEmailOtp(value.email, value.code),
    };
  }

  /// Connexion WhatsApp (spec 105) : disponible ; simulée (code rendu).
  Future<Result<({bool available, bool simulated})>> whatsAppStatus() =>
      functions.getPublic(
        '/v1/auth/whatsapp',
        decode: (json) {
          final map = json! as Map;
          return (
            available: map['available'] == true,
            simulated: map['simulated'] == true,
          );
        },
      );

  /// Envoie un code par WhatsApp au numéro international [phone] ; en mode
  /// simulé, le code est rendu (affiché « simulé » par l'app).
  Future<Result<String?>> whatsAppStart(String phone) =>
      functions.postPublic<String?>(
        '/v1/auth/whatsapp/start',
        body: {'phone': phone},
        decode: (json) => (json! as Map)['code'] as String?,
      );

  /// Vérifie le code reçu par WhatsApp puis ouvre une session Neon Auth.
  Future<Result<NeonSession>> signInWithWhatsApp(
    String phone,
    String code,
  ) async {
    final bridge = await functions.postPublic<({String email, String code})>(
      '/v1/auth/whatsapp/verify',
      body: {'phone': phone, 'code': code},
      decode: (json) {
        final map = json! as Map;
        return (email: map['email'] as String, code: map['code'] as String);
      },
    );
    return switch (bridge) {
      Err(:final failure) => Err(failure),
      Ok(:final value) => await auth.verifyEmailOtp(value.email, value.code),
    };
  }
}
