import 'dart:async';

import 'package:dym_client/features/discovery/copilot/copilot_input.dart';
import 'package:dym_client/features/discovery/copilot/copilot_proposal_view.dart';
import 'package:dym_client/features/discovery/copilot/copilot_service.dart';
import 'package:dym_client/features/discovery/copilot/copilot_viewmodel.dart';
import 'package:dym_client/features/discovery/search_ai_service.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

export 'copilot_proposal_view.dart' show copilotReasonLabel;
export 'copilot_viewmodel.dart';

/// Écran 73. Avec [title] (liste de courses, spec 029) : proposition lancée
/// à l'ouverture, sans zone de saisie.
class CopilotView extends StackedView<CopilotViewModel> {
  const new({
    required this.service,
    required this.onBack,
    required this.onAdded,
    super.key,
    this.onSearchMyself,
    this.ai,
    this.initialText,
    this.title,
    this.embedded = false,
    this.proposalShown,
  });

  /// Suit l'affichage d'une proposition (voir [CopilotViewModel]).
  final ValueNotifier<bool>? proposalShown;

  /// Dans l'onglet Cuisine (« Composer », maquette de la galerie) : ni
  /// retour ni titre, la saisie en haut.
  final bool embedded;

  final CopilotService service;
  final SearchAiService? ai;
  final VoidCallback onBack;

  /// Recherche classique avec le texte de l'intention ; absente : masquée.
  final ValueChanged<String>? onSearchMyself;

  /// Tout est au panier : ouvrir le panier.
  final VoidCallback onAdded;
  final String? initialText;

  /// Titre fixe (liste de courses) : ni bulle d'intention ni saisie.
  final String? title;

  @override
  CopilotViewModel viewModelBuilder(BuildContext context) => CopilotViewModel(
    service: service,
    ai: ai,
    proposalShown: proposalShown,
    remember: title == null,
  );

  @override
  void onViewModelReady(CopilotViewModel viewModel) =>
      unawaited(viewModel.init(initialText: initialText));

  @override
  Widget builder(
    BuildContext context,
    CopilotViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final p = vm.proposal;
    final gutter = DymLayout.gutter(context);
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: DymContentWidth(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(gutter, 4, gutter, gutter),
                  children: [
                    if (embedded) ...[
                      CopilotInput(vm: vm, top: true),
                      const SizedBox(height: DymTokenSpace.s2),
                    ] else
                      Row(
                        children: [
                          IconButton(
                            tooltip: l10n.authBack,
                            onPressed: onBack,
                            icon: Icon(
                              Icons.arrow_back_rounded,
                              color: c.textPrimary,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              title ?? l10n.copilotTitle,
                              style: t.display.copyWith(fontSize: 26),
                            ),
                          ),
                        ],
                      ),
                    if (title != null || embedded)
                      const SizedBox.shrink()
                    else if (vm.asked case final asked?)
                      Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          margin: const EdgeInsets.only(
                            top: DymTokenSpace.s2,
                            left: DymTokenSpace.s5,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: DymTokenSpace.s3,
                            vertical: DymTokenSpace.s2,
                          ),
                          decoration: BoxDecoration(
                            color: c.brand,
                            borderRadius: BorderRadius.circular(
                              DymTokenRadius.tile,
                            ),
                          ),
                          child: Text(
                            asked,
                            style: t.body.copyWith(color: c.card),
                          ),
                        ),
                      )
                    else
                      const SizedBox.shrink(),
                    // Rien demandé : des exemples à toucher (revue C2).
                    if (title == null && vm.asked == null && !vm.thinking)
                      CopilotExamples(
                        onAsk: vm.ask,
                        recent: vm.recent,
                        onForget: vm.forgetRecent,
                      ),
                    const SizedBox(height: DymTokenSpace.s3),
                    if (vm.thinking)
                      CopilotNote(
                        icon: Icons.auto_awesome_rounded,
                        text: l10n.copilotThinking,
                        busy: true,
                      )
                    else if (vm.failure case final f?) ...[
                      CopilotNote(
                        icon: Icons.info_rounded,
                        text: f.message == 'photo_unrecognized'
                            ? l10n.photoSearchNothing
                            : (f is NetworkFailure
                                  ? l10n.errorOffline
                                  : l10n.copilotUnavailable),
                      ),
                      const SizedBox(height: DymTokenSpace.s3),
                      if ((onSearchMyself, vm.asked) case (
                        final search?,
                        final asked?,
                      ))
                        DymButton(
                          label: l10n.copilotSearchMyself,
                          icon: Icons.search_rounded,
                          variant: DymButtonVariant.secondary,
                          onPressed: () => search(asked),
                        ),
                    ] else if (p != null)
                      CopilotProposalLines(
                        vm: vm,
                        proposal: p,
                        // Demande déjà en bulle : titre générique.
                        askedTitle: embedded || title != null,
                      ),
                    if (p != null && !p.isEmpty) ...[
                      if (vm.refused.isNotEmpty)
                        CopilotNote(
                          icon: Icons.warning_amber_rounded,
                          text: l10n.copilotRefused(
                            vm.refused.map((l) => l.name).join(', '),
                          ),
                        ),
                      if (onSearchMyself case final search?)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                            ),
                            onPressed: () => search(vm.asked ?? ''),
                            icon: const Icon(Icons.search_rounded),
                            label: Text(l10n.copilotSearchMyself),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              if (p != null && !p.isEmpty)
                CopilotAddBar(vm: vm, proposal: p, onAdded: onAdded),
              if (title == null && !embedded) CopilotInput(vm: vm),
            ],
          ),
        ),
      ),
    );
  }
}
