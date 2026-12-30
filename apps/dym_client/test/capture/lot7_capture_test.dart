// Fakes repris des tests d'écran : certaines aides n'y servent pas.
@Tags(['golden'])
library;

import 'package:dym_account/dym_account.dart';
import 'package:dym_client/features/content/content_service.dart';
import 'package:dym_client/features/content/feed_view.dart';
import 'package:dym_client/features/creator/creator_service.dart';
import 'package:dym_client/features/creator/creator_views.dart';
import 'package:dym_client/features/creator/tiktok_views.dart';
import 'package:dym_client/features/discovery/testing.dart';
import 'package:dym_client/features/reviews/review_views.dart';
import 'package:dym_client/features/wallet/people/people_wallet.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_data/dym_data.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/discovery_fixtures.dart';
import 'capture.dart';

/// Lot 7 « Raffiné » : studio, publication, profil de créatrice, import
/// TikTok, avis, argent entre proches et aide, avec des données réalistes.
const _recettes = ContentCategory(
  id: 'cat-r',
  slug: 'recettes',
  label: LocalizedText({'fr': 'Recettes', 'en': 'Recipes'}),
);
const _autre = ContentCategory(
  id: 'cat-a',
  slug: 'autre',
  label: LocalizedText({'fr': 'Autre', 'en': 'Other'}),
);

ContentItem _post(
  String id,
  String caption, {
  String key = 'gombo',
  bool video = false,
  int views = 0,
  int clicks = 0,
  int likes = 0,
}) => ContentItem(
  id: id,
  kind: ContentKind.post,
  mediaKey: 'creators/u/contents/$key.jpg',
  isVideo: video,
  caption: caption,
  viewCount: views,
  clickCount: clicks,
  likeCount: likes,
  createdAt: DateTime(2026, 12, 20),
  author: const ContentAuthor(id: 'u', displayName: 'Awa cuisine'),
);

final List<ContentItem> _posts = [
  _post('a', 'Sauce gombo du dimanche', views: 1240, clicks: 86, likes: 132),
  _post(
    'b',
    'Bien choisir ses tomates',
    key: 'tomate',
    views: 640,
    clicks: 31,
    likes: 58,
  ),
  _post('c', 'Bissap glacé, sans trop de sucre', key: 'bissap', views: 310),
];

class _Creator implements CreatorService {
  @override
  Future<Result<ContentItem>> setCover(String contentId, int? frame) async =>
      const Err(NotFoundFailure('contenu'));

  CreatorProfile? current;
  String? suggestion = 'recettes';
  ({
    String? categoryId,
    String source,
    List<String> products,
    List<ShoppingItem> ingredients,
  })?
  published;

  @override
  Future<Result<CreatorProfile?>> profile() async => Ok(current);

  @override
  Future<Result<CreatorProfile>> become(String name, {String? bio}) async {
    if (name.trim().length < 2) {
      return const Err(ValidationFailure('invalid_name'));
    }
    return Ok(current = CreatorProfile(displayName: name.trim(), bio: bio));
  }

  @override
  Future<Result<List<ContentCategory>>> categories() async =>
      const Ok([_recettes, _autre]);

  @override
  Future<Result<CreatorMedia?>> pick({
    required bool video,
    required PhotoSource source,
  }) async => Ok((
    bytes: Uint8List(4),
    contentType: video ? 'video/mp4' : 'image/jpeg',
    isVideo: video,
  ));

  @override
  Future<String?> suggestCategory(String caption) async => suggestion;

  @override
  Future<List<ShoppingItem>> suggestIngredients(String caption) async => const [
    ShoppingItem(label: 'Gombo', query: 'gombo', quantity: 2),
    ShoppingItem(label: 'Tomates', query: 'tomate'),
  ];

  @override
  Future<Result<List<CatalogItem>>> searchProducts(String text) async =>
      const Ok([]);

  @override
  Future<Result<ContentItem>> publish({
    required CreatorMedia media,
    String? caption,
    String? categoryId,
    String categorySource = 'chosen',
    List<String> productIds = const [],
    List<ShoppingItem> ingredients = const [],
  }) async {
    published = (
      categoryId: categoryId,
      source: categorySource,
      products: productIds,
      ingredients: ingredients,
    );
    return Ok(
      ContentItem(
        id: 'p1',
        kind: ContentKind.post,
        mediaKey: 'creators/u/contents/p1.jpg',
        isVideo: false,
        createdAt: DateTime(2026, 11, 10),
      ),
    );
  }

  List<ContentItem> posts = const [];

  @override
  Future<Result<List<ContentItem>>> mine() async => Ok(posts);

  @override
  Future<Result<void>> archive(String contentId) async => const Ok(null);

  CreatorCommissions earnings = const CreatorCommissions();

  @override
  Future<Result<CreatorCommissions>> commissions() async => Ok(earnings);

  @override
  Future<Result<CountryConfig>> countryConfig() async => Ok(togoConfig());

  @override
  Future<Result<CreatorProfile>> setTikTokHandle(String handle) async => Ok(
    current = CreatorProfile(
      displayName: current?.displayName ?? 'Awa',
      tiktokHandle: handle.replaceFirst('@', '').toLowerCase(),
    ),
  );

  @override
  Future<Result<TikTokImport>> importTikTok(String url) async =>
      url.contains('@autre')
      ? const Err(ValidationFailure('not_owner'))
      : Ok((
          upload: url.contains('nocover')
              ? null
              : (contentId: 'c1', objectKey: 'creators/u/contents/c1.jpg'),
          caption: 'Sauce gombo',
          sourceUrl: url,
          verified: false,
        ));

  ({
    TikTokImport video,
    String? caption,
    List<ShoppingItem> ingredients,
    CreatorMedia? cover,
  })?
  importedPost;

  @override
  Future<Result<ContentItem>> publishImport(
    TikTokImport video, {
    String? caption,
    List<ShoppingItem> ingredients = const [],
    CreatorMedia? cover,
  }) async {
    importedPost = (
      video: video,
      caption: caption,
      ingredients: ingredients,
      cover: cover,
    );
    return Ok(
      ContentItem(
        id: video.upload?.contentId ?? 'c2',
        kind: ContentKind.post,
        mediaKey: video.upload?.objectKey,
        isVideo: false,
        createdAt: DateTime(2026, 11, 10),
        sourceUrl: video.sourceUrl,
      ),
    );
  }

  final shared = <String>[];

  @override
  Future<Result<Uri>> shareLink(ContentItem post) async {
    shared.add(post.id);
    return Ok(Uri.parse('https://fn.test/s/ab12cd34'));
  }

  @override
  ImageProvider photo(String objectKey) => capturePhoto(objectKey);

  @override
  ImageProvider preview(CreatorMedia media) => capturePhoto('gombo');
}

class _People implements PeopleWalletService {
  final done = <String>[];

  @override
  Future<Result<CountryConfig>> countryConfig() async => Ok(togoConfig());

  @override
  Future<Result<PeopleWallet>> overview() async => const Ok(
    PeopleWallet(
      handle: 'AWA12345',
      requests: [
        PeopleRequest(
          id: 'r1',
          amountMinor: 500,
          currencyCode: 'XOF',
          toPay: true,
          otherName: 'Mia',
        ),
      ],
    ),
  );

  @override
  Future<Result<String?>> recipient(String handle) async =>
      Ok(handle == 'MIA12345' ? 'Mia' : null);

  @override
  Future<Result<void>> send(String h, int a, {String? note}) async {
    done.add('send:$h:$a');
    return a > 10000
        ? const Err(ValidationFailure('wallet_insufficient'))
        : const Ok(null);
  }

  @override
  Future<Result<void>> request(String h, int a, {String? note}) async {
    done.add('request:$h:$a');
    return const Ok(null);
  }

  @override
  Future<Result<void>> answer(String id, {required bool pay}) async {
    done.add('answer:$id:$pay');
    return const Ok(null);
  }

  @override
  Future<Result<void>> topupFor(String h, int a) async {
    done.add('topup:$h:$a');
    return const Ok(null);
  }

  @override
  Future<Result<Family>> family() async => const Ok(_family);

  @override
  Future<Result<Family>> invite(String h) async => const Ok(Family());

  @override
  Future<Result<Family>> accept(String p) async => const Ok(Family());

  @override
  Future<Result<Family>> setRules(
    String c, {
    int? allowanceMinor,
    int everyDays = 7,
    int? dailyLimitMinor,
  }) async {
    done.add('rules:$c:$allowanceMinor:$dailyLimitMinor');
    return const Ok(Family());
  }

  @override
  Future<Result<Family>> setCategories(String c, List<String> ids) async {
    done.add('categories:$c:${ids.join(',')}');
    return const Ok(Family());
  }
}

const _family = Family(
  children: [
    FamilyMember(
      userId: 'k',
      firstName: 'Kossi',
      active: true,
      balanceMinor: 1500,
      spentTodayMinor: 400,
      dailyLimitMinor: 1000,
      allowanceMinor: 2000,
    ),
    FamilyMember(userId: 'm', firstName: 'Mia', active: false),
  ],
);

void main() {
  _Creator studio() => _Creator()
    ..current = const CreatorProfile(
      displayName: 'Awa cuisine',
      bio: "La cuisine de tous les jours, avec ce qu'on trouve au marché.",
    )
    ..posts = _posts
    ..earnings = CreatorCommissions(
      pendingMinor: 1250,
      paidMinor: 4800,
      items: [
        for (final (id, name, minor, status) in [
          ('1', 'Gombo frais', 150, CommissionStatus.pending),
          ('2', 'Tomates', 90, CommissionStatus.paid),
          ('3', 'Jus de bissap', 200, CommissionStatus.paid),
        ])
          CreatorCommission(
            id: id,
            status: status,
            amountMinor: minor,
            rateBps: 500,
            createdAt: DateTime(2026, 12, 21),
            productName: name,
          ),
      ],
    );

  for (final (name, scroll) in [('l7_studio', 0.0), ('l7_studio_bas', 900.0)]) {
    testWidgets(name, (t) async {
      await capture(
        t,
        name,
        CreatorStudioView(
          service: studio(),
          onBack: () {},
          onCompose: () async => false,
          onImportTikTok: () async => false,
        ),
        scroll: scroll,
      );
    });
  }
  testWidgets('devenir créatrice', (t) async {
    await capture(
      t,
      'l7_devenir',
      CreatorStudioView(
        service: _Creator(),
        onBack: () {},
        onCompose: () async => false,
      ),
    );
  });
  testWidgets('nouveau post', (t) async {
    await capture(
      t,
      'l7_post',
      ComposePostView(service: studio(), onBack: () {}, onPublished: () {}),
    );
  });
  testWidgets('import TikTok', (t) async {
    await capture(
      t,
      'l7_tiktok',
      TikTokImportView(service: studio(), onBack: () {}, onPublished: () {}),
    );
  });
  testWidgets('profil créatrice', (t) async {
    await capture(
      t,
      'l7_profil',
      ContentProfileView(
        service: MemoryContentService(
          discovery: MemoryDiscoveryService(
            config: togoConfig(),
            photoResolver: capturePhoto,
          ),
          contents: _posts,
        ),
        kind: 'creator',
        id: 'u',
      ),
    );
  });
  testWidgets('avis de la boutique', (t) async {
    final reviews = StoreReviews(
      rating: 4.6,
      reviewCount: 38,
      distribution: const {'5': 27, '4': 8, '3': 2, '2': 1},
      reviews: [
        for (final (id, who, rating, text, reply) in [
          ('1', 'Afi', 5, 'Le bissap est frais, pas trop sucré.', null),
          (
            '2',
            'Komlan',
            4,
            'Bon goût, mais livré un peu tard.',
            'Merci Komlan, je pars plus tôt maintenant.',
          ),
          ('3', 'Ama', 5, 'Je reprends chaque semaine.', null),
        ])
          Review(
            id: id,
            orderId: 'o$id',
            storeId: 'esi',
            rating: rating,
            createdAt: DateTime(2026, 12, 28),
            authorFirstName: who,
            comment: text,
            reply: reply,
          ),
      ],
    );
    final discovery = MemoryDiscoveryService(
      config: togoConfig(),
      reviews: {'esi': reviews},
    );
    await capture(
      t,
      'l7_avis_boutique',
      StoreReviewsView(
        service: discovery,
        storeId: 'esi',
        storeName: "Les jus d'Esi",
        onBack: () {},
        onMessage: () {},
        onReport: (_, _) async {},
        clock: () => DateTime(2026, 12, 30),
      ),
    );
  });
  testWidgets('entre proches', (t) async {
    await capture(t, 'l7_proches', PeopleWalletView(service: _People()));
  });
  testWidgets('famille', (t) async {
    final vm = PeopleWalletViewModel(service: _People());
    await vm.load();
    await capture(t, 'l7_famille', FamilyView(vm: vm));
  });
  testWidgets('aide', (t) async {
    await capture(
      t,
      'l7_aide',
      SupportView(
        service: MemorySupportService(
          orders: const [(id: 'o1', label: "Les jus d'Esi · 4 200 F CFA")],
          tickets: [
            SupportTicket(
              id: 't1',
              app: 'client',
              subject: TicketSubject.payment,
              status: TicketStatus.open,
              createdAt: DateTime(2026, 12, 30, 9),
              lastActivityAt: DateTime(2026, 12, 30, 9, 40),
              messages: [
                TicketMessage(
                  id: 'm1',
                  authorRole: 'user',
                  body: 'Mon paiement est parti deux fois.',
                  createdAt: DateTime(2026, 12, 30, 9),
                ),
                TicketMessage(
                  id: 'm2',
                  authorRole: 'team',
                  body: 'On vérifie avec ta référence.',
                  createdAt: DateTime(2026, 12, 30, 9, 40),
                ),
              ],
            ),
          ],
        ),
        onBack: () {},
        clock: () => DateTime(2026, 12, 30, 10),
      ),
    );
  });
}
