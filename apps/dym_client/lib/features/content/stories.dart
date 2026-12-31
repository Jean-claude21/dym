import 'dart:async';

import 'package:dym_client/features/content/content_service.dart';
import 'package:dym_client/features/content/feed_view.dart';
import 'package:dym_client/features/content/share_content.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

part 'story_viewer.dart';

/// Rangée des stories du quartier (C-HOME-07), en tête de l'accueil.
class StoriesRow extends StatefulWidget {
  const new({required this.service, required this.onOpen, super.key});

  final ContentService service;

  /// Groupes et index du groupe touché.
  final void Function(List<StoryGroup> groups, int index) onOpen;

  @override
  State<StoriesRow> createState() => _StoriesRowState();
}

class _StoriesRowState extends State<StoriesRow> {
  List<StoryGroup> _groups = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (!await widget.service.enabled()) return;
    final groups = (await widget.service.stories()).valueOrNull;
    if (mounted && groups != null) setState(() => _groups = groups);
  }

  @override
  Widget build(BuildContext context) {
    if (_groups.isEmpty) return const SizedBox.shrink();
    final l10n = DymLocalizations.of(context);
    // Design « Raffiné » : photo ronde à anneau vert, nom dessous.
    return Semantics(
      container: true,
      label: l10n.storiesTitle,
      child: SizedBox(
        // Cercle, puis un nom sur deux lignes, à la taille de texte choisie.
        height: 84 + MediaQuery.textScalerOf(context).scale(36),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          itemCount: _groups.length,
          separatorBuilder: (_, _) => const SizedBox(width: 4),
          itemBuilder: (context, i) {
            final g = _groups[i];
            final cover = g.stories.firstOrNull;
            // Portrait de la vendeuse (spec 113) ; sinon photo de la story ;
            // sinon photo de la boutique (vidéo, texte).
            final key =
                g.store.portraitKey ??
                (cover != null && !cover.isVideo && !cover.isText
                    ? cover.mediaKey
                    : g.store.coverKey);
            return DymStoryAvatar(
              image: key == null
                  ? storeFallback(g.store.origin)
                  : widget.service.photo(key),
              label: g.store.name,
              onTap: () => widget.onOpen(_groups, i),
            );
          },
        ),
      ),
    );
  }
}

/// Couleur d'un statut texte (#rrggbb), vert DYM par défaut.
Color storyBackground(String? hex) {
  final value = int.tryParse((hex ?? '').replaceFirst('#', ''), radix: 16);
  return value == null ? const Color(0xFF0B5D3B) : Color(0xFF000000 | value);
}

/// Durée d'affichage : photo 6 s ; texte selon sa longueur (5 à 12 s) ;
/// vidéo : sa durée réelle (au plus 60 s), 15 s tant qu'elle est inconnue.
Duration storyDuration(ContentItem story, {Duration? video}) {
  if (story.isVideo) {
    final d = video ?? const Duration(seconds: 15);
    return d > const Duration(seconds: 60) ? const Duration(seconds: 60) : d;
  }
  if (story.isText) {
    final ms = 4000 + 60 * (story.caption?.length ?? 0);
    return Duration(milliseconds: ms.clamp(5000, 12000));
  }
  return const Duration(seconds: 6);
}
