import 'package:dym_ui/src/pages/dym_page_frame.dart';
import 'package:dym_ui/src/theme/dym_theme.dart';
import 'package:flutter/material.dart';

/// Modèle « Tunnel » (panier, inscription, publier, signaler) : retour, étape
/// facultative, titre et phrase, un contenu, et l'action principale toujours
/// visible en bas.
class DymFlowPage extends StatelessWidget {
  const new({
    required this.title,
    required this.children,
    required this.action,
    super.key,
    this.subtitle,
    this.onBack,
    this.backLabel,
    this.step,
    this.stepCount,
    this.stepLabel,
    this.actions = const [],
    this.status = const DymPageReady(),
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final String? backLabel;

  /// Étape courante (à partir de 1) et nombre d'étapes : barre segmentée.
  final int? step;
  final int? stepCount;

  /// Libellé lu de l'étape (« Étape 2 sur 3 »).
  final String? stepLabel;
  final List<Widget> actions;
  final List<Widget> children;

  /// Barre du bas, en général [DymBottomAction].
  final Widget action;
  final DymPageStatus status;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Scaffold(
      backgroundColor: c.card,
      bottomNavigationBar: status is DymPageReady ? action : null,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Onglet (ni retour ni étape) : pas de barre, le titre monte.
            if (onBack != null || step != null)
              SizedBox(
                height: 56,
                child: Row(
                  children: [
                    const SizedBox(width: 4),
                    if (onBack != null)
                      IconButton(
                        onPressed: onBack,
                        tooltip: backLabel,
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                    Expanded(
                      child: step != null && stepCount != null
                          ? Semantics(
                              label: stepLabel,
                              child: _Steps(step: step!, count: stepCount!),
                            )
                          : const SizedBox(),
                    ),
                    ...actions,
                    const SizedBox(width: 12),
                  ],
                ),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  DymPageMetrics.gutter,
                  4,
                  DymPageMetrics.gutter,
                  24,
                ),
                children: [
                  if (onBack == null && step == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Text(title, style: t.display),
                            ),
                          ),
                          ...actions,
                        ],
                      ),
                    )
                  else
                    Semantics(
                      header: true,
                      child: Text(title, style: t.display),
                    ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      subtitle!,
                      style: t.body.copyWith(color: c.textSecondary),
                    ),
                  ],
                  const SizedBox(height: 24),
                  DymPageBody(
                    status: status,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: children,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const new({required this.step, required this.count});

  final int step;
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  color: i < step ? c.brand : c.hairline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Groupe d'un tunnel ou d'une fiche : titre de bloc, puis contenu.
class DymFormSection extends StatelessWidget {
  const new({required this.title, required this.child, super.key, this.note});

  final String title;
  final String? note;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(title, style: t.title)),
          if (note != null)
            Text(note!, style: t.label.copyWith(color: c.textSecondary)),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}
