part of 'feed_view.dart';

/// Profil public d'une créatrice ou d'une boutique (spec 101).
Future<void> openContentProfile(
  BuildContext context,
  ContentService service,
  String kind,
  String id,
) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) => ContentProfileView(service: service, kind: kind, id: id),
  ),
);

class ContentProfileView extends StatefulWidget {
  const new({
    required this.service,
    required this.kind,
    required this.id,
    super.key,
  });

  final ContentService service;
  final String kind;
  final String id;

  @override
  State<ContentProfileView> createState() => _ContentProfileViewState();
}

class _ContentProfileViewState extends State<ContentProfileView> {
  ContentProfile? _profile;
  Failure? _failure;
  bool _following = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    switch (await widget.service.profile(widget.kind, widget.id)) {
      case Ok(:final value):
        if (mounted) {
          setState(() {
            _profile = value;
            _following = value?.following ?? false;
          });
        }
      case Err(:final failure):
        if (mounted) setState(() => _failure = failure);
    }
  }

  Future<void> _toggleFollow() async {
    final p = _profile;
    final first = p?.contents.firstOrNull;
    if (p == null || first == null) return;
    final on = !_following;
    setState(() => _following = on);
    await widget.service.follow(first, on: on);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final t = context.dym.text;
    final c = context.dym.colors;
    final p = _profile;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            CartHeader(
              title: p?.name ?? '',
              subtitle: p == null ? null : l10n.profileFollowers(p.followers),
              onBack: () => Navigator.maybePop(context),
            ),
            Expanded(
              child: p == null
                  ? (_failure == null
                        ? const Center(child: CircularProgressIndicator())
                        : DymStateView(
                            kind: DymStateKind.error,
                            title: l10n.errorLoadMessage,
                            message: '',
                            actionLabel: l10n.retry,
                            onAction: _load,
                          ))
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                      children: [
                        if (p.bio case final bio? when bio.isNotEmpty) ...[
                          Text(bio, style: t.body),
                          const SizedBox(height: 16),
                        ],
                        if (p.contents.isNotEmpty) ...[
                          DymButton(
                            label: _following
                                ? l10n.feedFollowingOne
                                : l10n.feedFollow,
                            variant: _following
                                ? DymButtonVariant.secondary
                                : DymButtonVariant.primary,
                            onPressed: _toggleFollow,
                          ),
                          const SizedBox(height: 20),
                        ],
                        ContentGrid(service: widget.service, items: p.contents),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Grille de vignettes (profil, « Mes recettes »).
class ContentGrid extends StatelessWidget {
  const new({required this.service, required this.items, super.key});

  final ContentService service;
  final List<ContentItem> items;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    if (items.isEmpty) {
      return DymStateView(
        kind: DymStateKind.empty,
        title: l10n.profileNoContent,
        message: '',
      );
    }
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 4,
      crossAxisSpacing: 4,
      childAspectRatio: 9 / 16,
      children: [
        for (final item in items)
          ClipRRect(
            borderRadius: BorderRadius.circular(DymTokenRadius.tile),
            child: Stack(
              fit: StackFit.expand,
              children: [
                ContentThumb(item: item, service: service),
                // Voile : la légende se lit aussi sur une photo claire.
                if (item.caption case final caption?)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Color(0xE6000000),
                            Color(0x99000000),
                            Color(0x00000000),
                          ],
                          stops: [0, 0.65, 1],
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 28, 8, 8),
                        child: Text(
                          caption,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// « Mes recettes » : contenus enregistrés (spec 101).
class SavedRecipesView extends StatefulWidget {
  const new({
    required this.service,
    super.key,
    this.embedded = false,
    this.onSeeVideos,
  });

  final ContentService service;

  /// Vide : le geste qui mène aux vidéos.
  final VoidCallback? onSeeVideos;

  /// Dans l'onglet Cuisine (« Recettes ») : sans barre de titre.
  final bool embedded;

  @override
  State<SavedRecipesView> createState() => _SavedRecipesViewState();
}

class _SavedRecipesViewState extends State<SavedRecipesView> {
  List<ContentItem>? _items;

  @override
  void initState() {
    super.initState();
    unawaited(
      widget.service.saved().then((r) {
        if (mounted) setState(() => _items = r.valueOrNull ?? const []);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final items = _items;
    final body = items == null
        ? const Center(child: CircularProgressIndicator())
        : items.isEmpty
        ? DymStateView(
            kind: DymStateKind.empty,
            icon: Icons.bookmarks_outlined,
            title: l10n.savedRecipesTitle,
            message: l10n.savedRecipesEmpty,
            actionLabel: widget.onSeeVideos == null
                ? null
                : l10n.savedRecipesSeeVideos,
            onAction: widget.onSeeVideos,
          )
        : ListView(
            padding: const EdgeInsets.all(DymTokenSpace.s3),
            children: [ContentGrid(service: widget.service, items: items)],
          );
    if (widget.embedded) return body;
    return Scaffold(
      backgroundColor: context.dym.colors.background,
      body: SafeArea(
        child: Column(
          children: [
            CartHeader(
              title: l10n.savedRecipesTitle,
              onBack: () => Navigator.of(context).pop(),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

/// Images d'un contenu, de la préférée à la dernière : photo publiée ; pour
/// une vidéo, miniature choisie ou par défaut, puis photo d'un produit tagué.
List<ImageProvider> contentPosters(ContentItem item, ContentService service) =>
    item.isVideo
    ? [
        if (item.posterUrl case final url?) NetworkImage(url),
        if (item.products.map((p) => p.photoKey).nonNulls.firstOrNull
            case final key?)
          service.photo(key),
      ]
    : [if (item.mediaKey case final key?) service.photo(key)];

/// Première image lisible de [images] ; sinon [fallback].
class PosterImage extends StatelessWidget {
  const new({
    required this.images,
    super.key,
    this.fallback = const SizedBox.shrink(),
  });

  final List<ImageProvider> images;
  final Widget fallback;

  @override
  Widget build(BuildContext context) => images.isEmpty
      ? fallback
      : Image(
          image: images.first,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) =>
              PosterImage(images: images.sublist(1), fallback: fallback),
        );
}

/// Vignette d'un contenu dans une grille (spec 103) : miniature ; pour une
/// vidéo convertie, aperçu animé tant qu'on appuie longuement (pas en
/// économie de données).
class ContentThumb extends StatefulWidget {
  const new({required this.item, required this.service, super.key});

  final ContentItem item;
  final ContentService service;

  @override
  State<ContentThumb> createState() => _ContentThumbState();
}

class _ContentThumbState extends State<ContentThumb> {
  bool _preview = false;

  void _set(bool on) {
    if (_preview != on) setState(() => _preview = on);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final item = widget.item;
    final preview = item.previewUrl;
    final canPreview = preview != null && !dataSaverOn();
    return GestureDetector(
      onLongPressStart: canPreview ? (_) => _set(true) : null,
      onLongPressEnd: canPreview ? (_) => _set(false) : null,
      onLongPressCancel: canPreview ? () => _set(false) : null,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_preview && canPreview)
            Image.network(
              preview,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => ColoredBox(color: c.brandDeep),
            )
          else
            PosterImage(
              images: contentPosters(item, widget.service),
              fallback: ColoredBox(color: c.brandDeep),
            ),
          if (item.isVideo && !_preview)
            const Center(
              child: Icon(
                Icons.play_circle_rounded,
                color: Colors.white,
                size: 40,
                shadows: [Shadow(blurRadius: 6)],
              ),
            ),
        ],
      ),
    );
  }
}
