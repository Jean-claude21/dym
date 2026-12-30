import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/discovery/copilot/copilot_viewmodel.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Message du Composer (recherche en cours, rien trouvé, hors ligne).
class CopilotNote extends StatelessWidget {
  const new({
    required this.icon,
    required this.text,
    this.busy = false,
    super.key,
  });

  final IconData icon;
  final String text;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          if (busy)
            const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 3),
            )
          else
            Icon(icon, color: c.textSecondary),
          const SizedBox(width: DymTokenSpace.s2),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(text, style: t.body),
            ),
          ),
        ],
      ),
    );
  }
}

/// Proposition (maquette « Composer ») : l'intention et son décompte, une
/// ligne par produit avec sa boutique, le total des produits.
class CopilotProposalLines extends StatelessWidget {
  const new({
    required this.vm,
    required this.proposal,
    required this.askedTitle,
    super.key,
  });

  final CopilotViewModel vm;
  final CopilotProposal proposal;

  /// La demande sert de titre (Cuisine › Composer, maquette m6).
  final bool askedTitle;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final p = proposal;
    if (p.isEmpty) {
      return CopilotNote(
        icon: Icons.search_off_rounded,
        text: [
          l10n.copilotNothing,
          if (p.missing.isNotEmpty) l10n.copilotMissing(p.missing.join(', ')),
        ].join(' '),
      );
    }
    final lines = [
      for (final store in p.stores)
        for (final line in store.lines) (store.name, line),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          (askedTitle ? vm.asked : null) ?? l10n.copilotProposal,
          style: t.display.copyWith(fontSize: 22),
        ),
        const SizedBox(height: 2),
        Text(
          l10n.copilotSummary(lines.length, p.stores.length),
          style: t.label.copyWith(color: c.textSecondary),
        ),
        if (p.servings case final servings? when p.baseServings != null) ...[
          const SizedBox(height: 8),
          SizedBox(
            child: Row(
              children: [
                Expanded(
                  child: Text(l10n.recipeServings(servings), style: t.body),
                ),
                if (vm.quoting)
                  const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                DymQuantityStepper(
                  quantity: servings,
                  min: 1,
                  max: 20,
                  dense: true,
                  decreaseLabel: l10n.recipeServingsLess,
                  increaseLabel: l10n.recipeServingsMore,
                  onChanged: vm.quoting ? (_) {} : vm.setServings,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: DymTokenSpace.s2),
        for (final (store, line) in lines)
          _Line(vm: vm, line: line, store: store),
        if (p.missing.isNotEmpty) ...[
          const SizedBox(height: DymTokenSpace.s2),
          CopilotNote(
            icon: Icons.info_rounded,
            text: l10n.copilotMissing(p.missing.join(', ')),
          ),
        ],
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const new({required this.vm, required this.line, required this.store});

  final CopilotViewModel vm;
  final CopilotLine line;
  final String store;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final price = moneyOf(vm.config, line.lineMinor);
    final locale = Localizations.localeOf(context).languageCode;
    final unit = line.variantLabel ?? line.unitLabel?.resolve(locale);
    // Le nombre est dans le compteur : ici l'unité de vente et la boutique.
    final meta = [?unit, store].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProductThumb(
            image: switch (line.photoKey) {
              final key? => vm.service.photo(key),
              null => null,
            },
          ),
          const SizedBox(width: DymTokenSpace.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.name,
                  style: t.body.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.label.copyWith(
                    color: c.textSecondary,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                if (line.reason case final reason?)
                  Text(
                    copilotReasonLabel(l10n, reason),
                    style: t.label.copyWith(color: c.textSecondary),
                  ),
                if (price != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: MoneyText(price, size: 15, color: c.textPrimary),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // « − » à 1 retire le produit : un seul geste à apprendre.
          DymQuantityStepper(
            quantity: line.quantity,
            max: 10,
            dense: true,
            decreaseLabel: line.quantity > 1
                ? l10n.copilotLineLess(line.name)
                : l10n.copilotRemove(line.name),
            increaseLabel: l10n.copilotLineMore(line.name),
            onChanged: vm.quoting || vm.removing != null
                ? (_) {}
                : (q) => q < 1 ? vm.remove(line) : vm.setQuantity(line, q),
          ),
        ],
      ),
    );
  }
}

/// Total et « Tout ajouter », toujours visibles sous la proposition.
class CopilotAddBar extends StatelessWidget {
  const new({
    required this.vm,
    required this.proposal,
    required this.onAdded,
    super.key,
  });

  final CopilotViewModel vm;
  final CopilotProposal proposal;
  final VoidCallback onAdded;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final total = moneyOf(vm.config, proposal.totalMinor);
    return DymBottomAction(
      label: l10n.copilotAddAll,
      loading: vm.adding,
      onPressed: vm.adding
          ? null
          : () async {
              if (await vm.addAll()) onAdded();
            },
      leading: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                text: l10n.copilotTotalProducts,
                style: t.body,
                children: [
                  TextSpan(
                    text: ' ${l10n.copilotPlusDelivery}',
                    style: t.label.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
          ),
          if (total != null) MoneyText(total, size: 18, color: c.textPrimary),
        ],
      ),
    );
  }
}

/// Raison du choix, en clair (spec 028).
String copilotReasonLabel(DymLocalizations l10n, CopilotReason reason) =>
    switch (reason) {
      CopilotReason.sameStore => l10n.copilotReasonSameStore,
      CopilotReason.openNow => l10n.copilotReasonOpenNow,
      CopilotReason.topRated => l10n.copilotReasonTopRated,
      CopilotReason.bestPrice => l10n.copilotReasonBestPrice,
      CopilotReason.nearby => l10n.copilotReasonNearby,
      CopilotReason.bestMatch => l10n.copilotReasonBestMatch,
    };
