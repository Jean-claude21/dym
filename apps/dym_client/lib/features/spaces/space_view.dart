import 'dart:async';

import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_client/features/spaces/space_parts.dart';
import 'package:dym_client/features/spaces/space_sheets.dart';
import 'package:dym_client/features/spaces/spaces_service.dart';
import 'package:dym_client/features/spaces/spaces_viewmodels.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// Un espace (principes : la réponse d'abord) : ce qu'il reste à dépenser,
/// le panier commun et sa validation, puis l'argent, les membres et le code.
class SpaceView extends StackedView<SpaceViewModel> {
  const new({
    required this.service,
    required this.spaceId,
    required this.onBack,
    required this.onValidated,
    super.key,
  });

  final SpacesService service;
  final String spaceId;
  final VoidCallback onBack;

  /// Articles passés au panier : ouvrir le panier.
  final VoidCallback onValidated;

  @override
  SpaceViewModel viewModelBuilder(BuildContext context) =>
      SpaceViewModel(service: service, spaceId: spaceId);

  @override
  void onViewModelReady(SpaceViewModel viewModel) =>
      unawaited(viewModel.load());

  @override
  Widget builder(BuildContext context, SpaceViewModel vm, Widget? child) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final space = vm.space;
    final Widget body;
    if (space == null) {
      body = DiscoveryState(
        failure: vm.isBusy ? null : vm.failure,
        onRetry: vm.load,
      );
    } else {
      body = RefreshIndicator(
        onRefresh: vm.load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            for (final block in [
              if (space.monthlyBudgetMinor != null)
                SpaceBudget(vm: vm, space: space),
              if (vm.problem case final p?)
                CartIssue(label: spaceErrorLabel(l10n, p)),
              if (vm.skipped.isNotEmpty)
                CartIssue(
                  label: l10n.basketSkipped(vm.skipped.join(', ')),
                  blocking: false,
                ),
              const SizedBox(height: 16),
              DymSectionHeader(
                title: l10n.spaceBasket,
                actionLabel: l10n.spaceSendCart,
                onAction: vm.acting ? null : vm.sendCart,
              ),
              if (space.items.isEmpty)
                Text(
                  l10n.spaceBasketEmpty,
                  style: t.body.copyWith(color: c.textSecondary),
                ),
              for (final item in space.items) SpaceItemRow(vm: vm, item: item),
              const SizedBox(height: 16),
              Divider(height: 1, color: c.hairline),
              SpacePocketRow(vm: vm, space: space),
              if (space.items.isNotEmpty &&
                  space.canValidate &&
                  space.pocketBalanceMinor > 0)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: vm.usePocket,
                  onChanged: vm.acting
                      ? null
                      : (v) => vm.setUsePocket(value: v),
                  title: Text(l10n.spaceUsePocket, style: t.body),
                  subtitle: Text(
                    l10n.spaceUsePocketHint,
                    style: t.label.copyWith(color: c.textSecondary),
                  ),
                ),
              Divider(height: 1, color: c.hairline),
              const SizedBox(height: 24),
              DymSectionHeader(title: l10n.spaceMembers),
              for (final m in space.members)
                SpaceMemberRow(vm: vm, space: space, member: m),
              SpaceCodeRow(code: space.joinCode),
              const SizedBox(height: 24),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    foregroundColor: c.pimentStrong,
                  ),
                  onPressed: () => _leaveOrDelete(context, vm, space),
                  icon: Icon(
                    space.isOwner
                        ? Icons.delete_outline_rounded
                        : Icons.logout_rounded,
                  ),
                  label: Text(
                    space.isOwner ? l10n.spaceDelete : l10n.spaceLeave,
                  ),
                ),
              ),
            ])
              DymContentWidth.form(child: block),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            CartHeader(title: space?.name ?? l10n.spacesTitle, onBack: onBack),
            Expanded(child: body),
            // Barre fixe : « ma famille remplit, je valide » reste à portée.
            if (space != null && space.items.isNotEmpty)
              _ValidateBar(vm: vm, space: space, onValidated: onValidated),
          ],
        ),
      ),
    );
  }

  Future<void> _leaveOrDelete(
    BuildContext context,
    SpaceViewModel vm,
    Space space,
  ) async {
    final l10n = DymLocalizations.of(context);
    final ok = await showDymConfirmSheet(
      context,
      title: space.isOwner
          ? l10n.spaceDeleteConfirm(space.name)
          : l10n.spaceLeaveConfirm(space.name),
      action: space.isOwner ? l10n.spaceDelete : l10n.spaceLeave,
      cancel: l10n.cancel,
    );
    if (!ok) return;
    final me = space.members.where((m) => m.isMe).firstOrNull;
    final done = space.isOwner
        ? await vm.delete()
        : me != null && await vm.remove(me);
    if (done) onBack();
  }
}

class _ValidateBar extends StatelessWidget {
  const new({required this.vm, required this.space, required this.onValidated});

  final SpaceViewModel vm;
  final Space space;
  final VoidCallback onValidated;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.card,
        border: Border(top: BorderSide(color: c.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: DymContentWidth.form(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.spaceTotal(vm.money(space.totalMinor) ?? ''),
                style: t.title,
              ),
              const SizedBox(height: DymTokenSpace.s2),
              if (space.canValidate)
                DymButton(
                  label: l10n.spaceValidate,
                  loading: vm.acting,
                  onPressed: vm.acting
                      ? null
                      : () async {
                          if (await vm.validate() && vm.skipped.isEmpty) {
                            onValidated();
                          }
                        },
                )
              else
                Text(
                  l10n.spaceWaitPayer,
                  style: t.body.copyWith(color: c.textSecondary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
