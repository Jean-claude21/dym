import 'package:dym_ui/src/theme/dym_theme.dart';
import 'package:flutter/material.dart';

/// Story d'une boutique (décision 0024) : photo ronde de la vendeuse, anneau
/// vert si une nouveauté n'a pas été vue, prénom dessous.
class DymStoryAvatar extends StatelessWidget {
  const new({
    required this.image,
    required this.label,
    required this.onTap,
    super.key,
    this.unseen = true,
    this.size = 64,
  });

  /// Photo de la vendeuse ou de la boutique.
  final ImageProvider image;

  /// Prénom ou nom court.
  final String label;

  /// Ouvre la story.
  final VoidCallback onTap;

  /// Nouveauté non vue : anneau vert ; sinon filet gris.
  final bool unseen;

  /// Diamètre de la photo.
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: size + 12,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: unseen ? c.brand : c.hairline,
                    width: unseen ? 2 : 1,
                  ),
                ),
                child: ClipOval(
                  child: Image(
                    image: image,
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: context.dym.text.label.copyWith(
                  color: unseen ? c.textPrimary : c.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
