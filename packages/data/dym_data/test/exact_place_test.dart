import 'package:dym_data/dym_data.dart';
import 'package:neon_kit/neon_kit.dart';
import 'package:neon_kit/testing.dart';
import 'package:test/test.dart';

void main() {
  late FakeServer server;
  late NeonClient neon;

  setUp(() async {
    server = FakeServer();
    final now = DateTime.utc(2026, 11, 10);
    final store = InMemorySessionStore();
    await store.write(
      NeonSession(
        sessionToken: 's',
        accessToken: fakeJwt(
          sub: 'u1',
          expiresAt: now.add(const Duration(hours: 1)),
        ),
        accessTokenExpiresAt: now.add(const Duration(hours: 1)),
        userId: 'u1',
      ),
    );
    neon = NeonClient(
      config: NeonConfig(
        authUrl: Uri.parse('https://auth.test/auth'),
        dataApiUrl: Uri.parse('https://data.test/rest/v1'),
        functionsUrl: Uri.parse('https://fn.test'),
      ),
      sessionStore: store,
      adapter: server.dioAdapter,
      httpClient: server.httpClient,
      clock: () => now,
    );
    await neon.auth.restore();
  });

  test('le point choisi part dans chaque appel (spec 120)', () async {
    final sent = <String, Map<Object?, Object?>>{};
    void answer(String path, Object? body) => server.on('POST', path, (r) {
      sent[path.split('/').last] = r.body! as Map;
      return FakeResponse(200, body);
    });
    const basket = {
      'item_count': 0,
      'total_minor': 0,
      'currency_code': 'XOF',
      'stores': <Object>[],
      'missing': <Object>[],
    };
    for (final list in [
      'content_feed',
      'content_feed_ranked',
      'content_stories',
      'group_offers_near',
      'search_suggestions',
    ]) {
      answer('/rest/v1/rpc/$list', <Object>[]);
    }
    answer('/rest/v1/rpc/recipe_basket', basket);
    answer('/rest/v1/rpc/shopping_list_proposal', basket);
    answer('/v1/copilot/propose', basket);

    const zone = 'z1';
    const lat = 6.153;
    const lng = 1.219;
    final contents = ContentRepository(
      data: neon.data,
      functions: neon.functions,
      uploads: neon.uploads,
    );
    await contents.feed(zoneId: zone, latitude: lat, longitude: lng);
    await contents.rankedFeed(zoneId: zone, latitude: lat, longitude: lng);
    await contents.stories(zoneId: zone, latitude: lat, longitude: lng);
    await contents.recipeBasket(
      'c1',
      zoneId: zone,
      latitude: lat,
      longitude: lng,
    );
    await GroupBuyRepository(neon.data)
        .near(zoneId: zone, latitude: lat, longitude: lng);
    await SearchAiRepository(
      data: neon.data,
      functions: neon.functions,
    ).suggestions('zog', zoneId: zone, latitude: lat, longitude: lng);
    await ShoppingListRepository(
      data: neon.data,
      functions: neon.functions,
    ).proposal('l1', zoneId: zone, latitude: lat, longitude: lng);
    await CopilotRepository(
      data: neon.data,
      functions: neon.functions,
    ).propose('sauce', zoneId: zone, latitude: lat, longitude: lng);

    expect(sent, hasLength(8));
    for (final MapEntry(:key, :value) in sent.entries) {
      final prefix = key == 'propose' ? '' : 'p_';
      expect(value['${prefix}latitude'], lat, reason: key);
      expect(value['${prefix}longitude'], lng, reason: key);
    }
  });
}
