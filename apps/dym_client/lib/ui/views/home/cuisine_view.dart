import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/content/content_service.dart';
import 'package:dym_client/features/content/feed_view.dart';
import 'package:dym_client/features/discovery/copilot/copilot_service.dart';
import 'package:dym_client/features/discovery/copilot/copilot_view.dart';
import 'package:dym_client/features/discovery/search_ai_service.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Parties de l'onglet Cuisine (décision 0025).
enum CuisineSection { compose, videos, recipes }

/// Onglet Cuisine (décision 0025, maquette m6) : « Composer » d'abord (le
/// copilote), puis les vidéos et les recettes gardées. Seules les vidéos et
/// les recettes dépendent du réglage des contenus.
class CuisineView extends StatefulWidget {
  const new({
    required this.onAdded,
    super.key,
    this.copilot,
    this.ai,
    this.content,
    this.onOpenStore,
    this.onSearchMyself,
    this.initial,
    this.videoBuilder = networkVideo,
  });

  /// Copilote (flag `intent_copilot`) ; absent : pas de « Composer ».
  final CopilotService? copilot;
  final SearchAiService? ai;

  /// Contenus activés ; absents : ni vidéos ni recettes.
  final ContentService? content;

  /// Tout est au panier : ouvrir le panier.
  final VoidCallback onAdded;
  final ValueChanged<String>? onOpenStore;
  final ValueChanged<String>? onSearchMyself;

  final CuisineSection? initial;

  /// Lecteur vidéo (remplacé dans les captures).
  final VideoBuilder videoBuilder;

  @override
  State<CuisineView> createState() => _CuisineViewState();
}

class _CuisineViewState extends State<CuisineView> {
  late CuisineSection _section = widget.initial ?? _sections.first;

  /// Proposition affichée : le mini-panier se cache (revue C4).
  final ValueNotifier<bool> _proposalShown = ValueNotifier(false);

  @override
  void dispose() {
    _proposalShown.dispose();
    super.dispose();
  }

  List<CuisineSection> get _sections => [
    if (widget.copilot != null) CuisineSection.compose,
    if (widget.content != null) ...[
      CuisineSection.videos,
      CuisineSection.recipes,
    ],
  ];

  void _select(CuisineSection section) {
    if (section == _section) return;
    setState(() => _section = section);
  }

  Widget _tabs({required bool dark}) => _SectionTabs(
    sections: _sections,
    current: _section,
    dark: dark,
    onSelect: _select,
  );

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final content = widget.content;
    final copilot = widget.copilot;
    if (_section == CuisineSection.videos && content != null) {
      // Pas de mini-panier sur la vidéo : il cachait les produits ; la
      // pastille de l'onglet Panier donne le nombre d'articles (m6).
      return FeedView(
        service: content,
        onOpenStore: widget.onOpenStore,
        videoBuilder: widget.videoBuilder,
        sections: _tabs(dark: true),
      );
    }
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                DymLayout.gutter(context) - DymTokenSpace.s2,
                4,
                DymLayout.gutter(context),
                0,
              ),
              child: _tabs(dark: false),
            ),
            if (_section == CuisineSection.compose)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  DymLayout.gutter(context),
                  DymTokenSpace.s1,
                  DymLayout.gutter(context),
                  DymTokenSpace.s3,
                ),
                child: Text(
                  l10n.cuisineSubtitle,
                  style: t.body.copyWith(color: c.textSecondary),
                ),
              ),
            Expanded(
              // La proposition en cours reste quand on passe aux recettes.
              child: IndexedStack(
                index: _section == CuisineSection.recipes ? 1 : 0,
                children: [
                  if (copilot != null)
                    WithMiniCart(
                      hidden: _proposalShown,
                      child: CopilotView(
                        service: copilot,
                        ai: widget.ai,
                        embedded: true,
                        proposalShown: _proposalShown,
                        onBack: () {},
                        onAdded: widget.onAdded,
                        onSearchMyself: widget.onSearchMyself,
                      ),
                    )
                  else
                    const SizedBox.shrink(),
                  if (content != null)
                    SavedRecipesView(
                      service: content,
                      embedded: true,
                      onSeeVideos: () => _select(CuisineSection.videos),
                    )
                  else
                    const SizedBox.shrink(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// « Composer · Vidéos · Recettes » (maquette m6) : texte gras pour la
/// partie ouverte ; blanc sur la vidéo.
class _SectionTabs extends StatelessWidget {
  const new({
    required this.sections,
    required this.current,
    required this.dark,
    required this.onSelect,
  });

  final List<CuisineSection> sections;
  final CuisineSection current;
  final bool dark;
  final ValueChanged<CuisineSection> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    const shadow = [Shadow(blurRadius: 8, color: Colors.black54)];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final s in sections)
            Semantics(
              selected: s == current,
              button: true,
              child: InkWell(
                onTap: () => onSelect(s),
                borderRadius: BorderRadius.circular(DymTokenRadius.button),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: DymTokenSpace.s2,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          switch (s) {
                            CuisineSection.compose => l10n.cuisineCompose,
                            CuisineSection.videos => l10n.cuisineVideos,
                            CuisineSection.recipes => l10n.cuisineRecipes,
                          },
                          style: t.body.copyWith(
                            fontSize: 17,
                            fontWeight: s == current
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: dark
                                ? (s == current ? Colors.white : Colors.white70)
                                : (s == current
                                      ? c.textPrimary
                                      : c.textSecondary),
                            shadows: dark ? shadow : null,
                          ),
                        ),
                        const SizedBox(height: 4),
                        // Trait sous la partie ouverte (maquette m6).
                        Container(
                          width: 24,
                          height: 3,
                          decoration: BoxDecoration(
                            color: s == current
                                ? (dark ? Colors.white : c.brand)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
