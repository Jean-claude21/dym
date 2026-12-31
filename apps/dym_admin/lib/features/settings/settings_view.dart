import 'dart:async';

import 'package:dym_admin/features/ops/admin_service.dart';
import 'package:dym_admin/features/ops/admin_texts.dart';
import 'package:dym_admin/features/ops/admin_widgets.dart';
import 'package:dym_admin/features/settings/settings_viewmodel.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stacked/stacked.dart';

part 'setting_dialog.dart';
part 'settings_access.dart';
part 'settings_market.dart';
part 'settings_pricing.dart';

/// Écran 56 : pays, villes et quartiers, paiement, commission, frais,
/// catégories.
class AdminSettingsView extends StackedView<AdminSettingsViewModel> {
  const new({required this.service, super.key, this.access, this.mcpEndpoint});

  final AdminService service;

  /// Rôle de l'admin (spec 085) : sections filtrées.
  final AdminAccess? access;

  /// Adresse du serveur MCP (spec 086).
  final String? mcpEndpoint;

  @override
  AdminSettingsViewModel viewModelBuilder(BuildContext context) =>
      AdminSettingsViewModel(
        service: service,
        access: access,
        mcpEndpoint: mcpEndpoint,
      );

  @override
  void onViewModelReady(AdminSettingsViewModel viewModel) {
    if (viewModel.tabs.isNotEmpty) unawaited(viewModel.load());
  }

  @override
  Widget builder(
    BuildContext context,
    AdminSettingsViewModel viewModel,
    Widget? child,
  ) {
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final locale = Localizations.localeOf(context).languageCode;
    final scoped =
        vm.tab != SettingsTab.countries &&
        vm.tab != SettingsTab.categories &&
        vm.tab != SettingsTab.flags;
    return AdminPage(
      title: l10n.adminNavConfig,
      actions: [
        if (scoped && vm.countries.isNotEmpty)
          SizedBox(
            width: 220,
            child: DropdownButtonFormField<String>(
              initialValue: vm.country,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.adminEntityCountry),
              items: [
                for (final c in vm.countries)
                  DropdownMenuItem(
                    value: c.code,
                    child: Text(c.name.resolve(locale)),
                  ),
              ],
              onChanged: vm.selectCountry,
            ),
          ),
      ],
      child: LayoutBuilder(
        builder: (context, box) {
          String label(SettingsTab t) => switch (t) {
            SettingsTab.countries => l10n.adminTabCountries,
            SettingsTab.geography => l10n.adminTabGeography,
            SettingsTab.payments => l10n.adminColPayment,
            SettingsTab.commission => l10n.adminTabCommission,
            SettingsTab.fees => l10n.adminTabFees,
            SettingsTab.categories => l10n.adminTabCategories,
            SettingsTab.flags => l10n.adminTabFlags,
            SettingsTab.search => l10n.adminTabSearch,
            SettingsTab.admins => l10n.adminTabAdmins,
            SettingsTab.mcp => l10n.adminTabMcp,
          };
          final content = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (vm.actionFailure case final failure?)
                AdminAlert(adminFailureLabel(l10n, failure)),
              if (vm.tabs.isEmpty)
                AdminEmpty(l10n.adminSettingsNoneForRole)
              else if (!vm.ready || vm.isBusy)
                AdminState(
                  failure: vm.isBusy ? null : vm.failure,
                  onRetry: vm.load,
                )
              else
                switch (vm.tab) {
                  SettingsTab.countries => _Countries(vm: vm),
                  SettingsTab.geography => _Geography(vm: vm),
                  SettingsTab.payments => _Payments(vm: vm),
                  SettingsTab.commission => _Commission(vm: vm),
                  SettingsTab.fees => _Fees(vm: vm),
                  SettingsTab.categories => _Categories(vm: vm),
                  SettingsTab.flags => _Flags(vm: vm),
                  SettingsTab.search => _Search(vm: vm),
                  SettingsTab.admins => _Admins(vm: vm),
                  SettingsTab.mcp => _McpKeys(vm: vm),
                },
            ],
          );
          // Grand écran : sommaire rangé par sujet, à gauche du contenu.
          if (box.maxWidth >= 900 && vm.tabs.isNotEmpty) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 220,
                  child: _Menu(vm: vm, label: label),
                ),
                const SizedBox(width: DymTokenSpace.s5),
                Expanded(child: content),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: DymTokenSpace.s2,
                runSpacing: DymTokenSpace.s2,
                children: [
                  for (final t in vm.tabs)
                    DymFilterChip(
                      label: label(t),
                      selected: vm.tab == t,
                      onTap: () => vm.selectTab(t),
                    ),
                ],
              ),
              const SizedBox(height: DymTokenSpace.s3),
              content,
            ],
          );
        },
      ),
    );
  }
}

/// Sommaire des réglages : marché, argent, équipe et système.
class _Menu extends StatelessWidget {
  const new({required this.vm, required this.label});

  final AdminSettingsViewModel vm;
  final String Function(SettingsTab tab) label;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final groups = [
      (
        l10n.adminSettingsMarket,
        const [
          SettingsTab.countries,
          SettingsTab.geography,
          SettingsTab.categories,
          SettingsTab.search,
        ],
      ),
      (
        l10n.adminSettingsMoney,
        const [SettingsTab.payments, SettingsTab.commission, SettingsTab.fees],
      ),
      (
        l10n.adminSettingsTeam,
        const [SettingsTab.admins, SettingsTab.mcp, SettingsTab.flags],
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (title, tabs) in groups)
          if (tabs.any(vm.tabs.contains)) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Text(
                title,
                style: t.label.copyWith(
                  color: c.textSecondary,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
            for (final tab in tabs)
              if (vm.tabs.contains(tab))
                Semantics(
                  button: true,
                  selected: vm.tab == tab,
                  child: Material(
                    color: vm.tab == tab
                        ? c.tintVertTendre
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(DymTokenRadius.chip),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(DymTokenRadius.chip),
                      onTap: () => vm.selectTab(tab),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          label(tab),
                          style: t.body.copyWith(
                            fontWeight: vm.tab == tab
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
          ],
      ],
    );
  }
}
