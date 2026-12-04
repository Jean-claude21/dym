import 'package:dym_ui/src/components/dym_button.dart';
import 'package:dym_ui/src/components/dym_skeleton.dart';
import 'package:dym_ui/src/components/dym_state_view.dart';
import 'package:dym_ui/src/theme/dym_theme.dart';
import 'package:flutter/material.dart';

/// Mesures communes aux modèles de page (décision 0025) : les mêmes partout.
abstract final class DymPageMetrics {
  /// Marge latérale du contenu.
  static const double gutter = 20;

  /// Écart entre deux blocs d'une page.
  static const double sectionGap = 32;

  /// Écart entre le titre d'un bloc et son contenu.
  static const double titleGap = 8;

  /// Hauteur réservée sous le contenu quand une barre flotte au-dessus.
  static const double floatingClearance = 88;
}

/// État d'une page : prête, chargement, vide ou erreur. Les textes viennent
/// de l'appelant (localisation).
sealed class DymPageStatus {
  const new();
}

/// Contenu prêt.
final class DymPageReady extends DymPageStatus {
  const new();
}

/// Premier chargement : squelette à la forme du contenu.
final class DymPageLoading extends DymPageStatus {
  const new({this.rows = 5, this.label});

  final int rows;

  /// Libellé lu par le lecteur d'écran.
  final String? label;
}

/// Rien à montrer : une icône, une phrase, un bouton qui fait la chose.
final class DymPageEmpty extends DymPageStatus {
  const new({
    required this.title,
    required this.message,
    this.icon,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
}

/// Échec du chargement : ce qui a échoué, et « Réessayer ».
final class DymPageError extends DymPageStatus {
  const new({
    required this.title,
    required this.message,
    required this.retryLabel,
    required this.onRetry,
    this.offline = false,
  });

  final String title;
  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  /// Pas de réseau : icône hors ligne.
  final bool offline;
}

/// Contenu d'une page selon son [status] : le contenu prêt, ou l'état.
class DymPageBody extends StatelessWidget {
  const new({required this.status, required this.child, super.key});

  final DymPageStatus status;
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (status) {
    DymPageReady() => child,
    DymPageLoading(:final rows, :final label) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: DymPageMetrics.gutter),
      child: DymSkeleton(rows: rows, label: label),
    ),
    DymPageEmpty(
      :final title,
      :final message,
      :final icon,
      :final actionLabel,
      :final onAction,
    ) =>
      Center(
        child: DymStateView(
          kind: DymStateKind.empty,
          icon: icon,
          title: title,
          message: message,
          actionLabel: actionLabel,
          onAction: onAction,
        ),
      ),
    DymPageError(
      :final title,
      :final message,
      :final retryLabel,
      :final onRetry,
      :final offline,
    ) =>
      Center(
        child: DymStateView(
          kind: offline ? DymStateKind.offline : DymStateKind.error,
          title: title,
          message: message,
          actionLabel: retryLabel,
          onAction: onRetry,
        ),
      ),
  };
}

/// Bandeau fin « hors ligne » en haut d'une page : le contenu reste lisible,
/// les gestes partent au retour du réseau.
class DymOfflineBanner extends StatelessWidget {
  const new({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        color: c.textPrimary,
        padding: const EdgeInsets.symmetric(
          horizontal: DymPageMetrics.gutter,
          vertical: 8,
        ),
        child: Row(
          children: [
            Icon(Icons.wifi_off_rounded, size: 16, color: c.card),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: context.dym.text.label.copyWith(color: c.card),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Titre d'un bloc : 18/700 à gauche, lien vert à droite, sous-titre gris.
class DymBlockHeader extends StatelessWidget {
  const new({
    required this.title,
    super.key,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Padding(
      padding: const EdgeInsets.only(
        left: DymPageMetrics.gutter,
        right: DymPageMetrics.gutter - 8,
        bottom: DymPageMetrics.titleGap,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(header: true, child: Text(title, style: t.title)),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: t.label.copyWith(color: c.textSecondary),
                  ),
              ],
            ),
          ),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(
                actionLabel!,
                style: t.label.copyWith(
                  color: c.brand,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Barre d'action collée en bas : un filet, une action principale pleine
/// largeur, une secondaire facultative au-dessus (texte court).
class DymBottomAction extends StatelessWidget {
  const new({
    required this.label,
    required this.onPressed,
    super.key,
    this.icon,
    this.loading = false,
    this.leading,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;

  /// Ligne au-dessus du bouton (total, rappel du créneau…).
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.card,
        border: Border(top: BorderSide(color: c.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            DymPageMetrics.gutter,
            12,
            DymPageMetrics.gutter,
            12,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[leading!, const SizedBox(height: 10)],
              DymButton(
                label: label,
                icon: icon,
                loading: loading,
                onPressed: onPressed,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
