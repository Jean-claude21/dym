import 'dart:async';

import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_client/features/spaces/space_sheets.dart';
import 'package:dym_client/features/spaces/spaces_service.dart';
import 'package:dym_client/features/spaces/spaces_viewmodels.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// « Mes espaces » (spec 031).
class SpacesView extends StackedView<SpacesViewModel> {
  const new({
    required this.service,
    required this.onBack,
    required this.onOpen,
    super.key,
  });

  final SpacesService service;
  final VoidCallback onBack;

  /// Ouvre un espace ; au retour, la liste est rechargée.
  final Future<void> Function(String spaceId) onOpen;

  @override
  SpacesViewModel viewModelBuilder(BuildContext context) =>
      SpacesViewModel(service: service);

  @override
  void onViewModelReady(SpacesViewModel viewModel) =>
      unawaited(viewModel.load());

  Future<void> _open(SpacesViewModel vm, String id) async {
    await onOpen(id);
    await vm.load();
  }

  @override
  Widget builder(BuildContext context, SpacesViewModel vm, Widget? child) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final Widget body;
    if (!vm.ready) {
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
              if (vm.problem case final p?)
                CartIssue(label: spaceErrorLabel(l10n, p)),
              if (vm.spaces.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Text(
                    l10n.spacesIntro,
                    style: t.body.copyWith(color: c.textSecondary),
                  ),
                ),
              for (final (i, s) in vm.spaces.indexed) ...[
                if (i > 0) Divider(height: 1, color: c.hairline),
                _SpaceRow(space: s, onTap: () => _open(vm, s.id)),
              ],
              if (vm.spaces.isNotEmpty) const SizedBox(height: 20),
              DymButton(
                label: l10n.spaceCreate,
                icon: Icons.add_rounded,
                // Sans espace, c'est la chose à faire.
                variant: vm.spaces.isEmpty
                    ? DymButtonVariant.primary
                    : DymButtonVariant.secondary,
                onPressed: vm.acting
                    ? null
                    : () async {
                        final values = await askNewSpace(context);
                        if (values == null) return;
                        final space = await vm.create(values.$1, values.$2);
                        if (space != null) await _open(vm, space.id);
                      },
              ),
              const SizedBox(height: 8),
              DymButton(
                label: l10n.spaceJoinWithCode,
                variant: DymButtonVariant.secondary,
                onPressed: vm.acting
                    ? null
                    : () async {
                        final code = await askSpaceCode(context);
                        if (code == null) return;
                        final space = await vm.join(code);
                        if (space != null) await _open(vm, space.id);
                      },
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
            CartHeader(title: l10n.spacesTitle, onBack: onBack),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

/// Un espace : son nom, qui est dedans, ce qui attend dans le panier.
class _SpaceRow extends StatelessWidget {
  const new({required this.space, required this.onTap});

  final SpaceSummary space;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final s = space;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: c.muted,
                child: Text(
                  s.name.isEmpty ? '' : s.name.characters.first.toUpperCase(),
                  style: t.title,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.name,
                      style: t.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      [
                        l10n.shoppingItemsCount(s.itemsCount),
                        l10n.spaceMembersCount(s.membersCount),
                        spaceRoleLabel(l10n, s.myRole),
                      ].join(' · '),
                      style: t.label.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: c.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
