import 'package:dym_admin/features/ops/admin_metric.dart';
import 'package:dym_admin/features/ops/admin_service.dart';
import 'package:dym_admin/features/ops/admin_texts.dart';
import 'package:dym_admin/features/ops/admin_widgets.dart';
import 'package:dym_admin/features/stores/stores_viewmodel.dart';
import 'package:dym_admin/ui/admin_theme.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

part 'store_edit_dialog.dart';
part 'store_profile.dart';

/// Écran 55 : boutiques en tableau, fiche à droite (spec 091).
class AdminStoresView extends StackedView<AdminStoresViewModel> {
  const new({required this.service, super.key});

  final AdminService service;

  @override
  AdminStoresViewModel viewModelBuilder(BuildContext context) =>
      AdminStoresViewModel(service: service);

  @override
  void onViewModelReady(AdminStoresViewModel viewModel) => viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    AdminStoresViewModel viewModel,
    Widget? child,
  ) {
    final l10n = DymLocalizations.of(context);
    final t = context.dym.text;
    final vm = viewModel;
    final page = vm.page;
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    int count(AdminStoreStatus s) => page?.count(s) ?? 0;
    final total =
        count(AdminStoreStatus.active) +
        count(AdminStoreStatus.draft) +
        count(AdminStoreStatus.suspended);
    final search = SizedBox(
      width: wide ? 300 : double.infinity,
      child: TextField(
        textInputAction: TextInputAction.search,
        onSubmitted: vm.search,
        style: t.body,
        decoration: InputDecoration(
          isDense: true,
          hintText: l10n.adminStoreSearch,
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(DymTokenRadius.field),
            borderSide: const BorderSide(color: AdminPalette.lineStrong),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(DymTokenRadius.field),
            borderSide: const BorderSide(color: AdminPalette.lineStrong),
          ),
        ),
      ),
    );
    final tabs = AdminSegmented(
      options: [
        for (final s in const [
          AdminStoreStatus.active,
          AdminStoreStatus.draft,
          AdminStoreStatus.suspended,
        ])
          (
            s,
            switch (s) {
              AdminStoreStatus.active => l10n.adminStoresActive,
              AdminStoreStatus.draft => l10n.adminStoresDraft,
              _ => l10n.adminStoresSuspended,
            }(count(s)),
          ),
      ],
      selected: vm.status,
      onSelect: vm.selectStatus,
    );
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(alignment: Alignment.centerLeft, child: tabs),
        const SizedBox(height: 14),
        if (wide) const _HeaderRow(),
        Expanded(
          child: !vm.ready || page == null
              ? AdminState(
                  failure: vm.isBusy ? null : vm.failure,
                  onRetry: vm.load,
                )
              : ListView(
                  children: [
                    if (page.stores.isEmpty) AdminEmpty(l10n.adminNoStores),
                    for (final s in page.stores)
                      _StoreRow(
                        row: s,
                        wide: wide,
                        selected: s.id == vm.selectedId,
                        onTap: () => vm.select(s.id),
                      ),
                  ],
                ),
        ),
      ],
    );
    final selected = vm.selectedId;
    final detail = selected == null
        ? null
        : (vm.store == null
              ? AdminState(
                  failure: vm.loadingStore ? null : vm.actionFailure,
                  onRetry: () => vm.select(selected),
                )
              : _Profile(vm: vm));
    return AdminPage(
      title: l10n.navStores,
      subtitle: page == null
          ? null
          : l10n.adminStoresSubtitle(
              total,
              '${count(AdminStoreStatus.active)}',
              '${count(AdminStoreStatus.draft)}',
            ),
      actions: [search],
      scrollable: false,
      child: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: list),
                if (detail != null) ...[
                  const SizedBox(width: 20),
                  SizedBox(
                    width: 380,
                    child: Container(
                      decoration: const BoxDecoration(
                        border: Border(
                          left: BorderSide(color: AdminPalette.line),
                        ),
                      ),
                      padding: const EdgeInsets.only(left: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerRight,
                            child: IconButton(
                              tooltip: l10n.adminClose,
                              onPressed: vm.close,
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 20,
                                color: AdminPalette.ink3,
                              ),
                            ),
                          ),
                          Expanded(child: detail),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            )
          : AdminSplit(list: list, detail: detail, onCloseDetail: vm.close),
    );
  }
}

class _Avatar extends StatelessWidget {
  const new({required this.name, this.size = 32});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    const hue = AdminPalette.green;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: hue.$2,
        borderRadius: BorderRadius.circular(size * 0.27),
      ),
      child: Text(
        name.characters.first.toUpperCase(),
        style: context.dym.text.title.copyWith(
          color: hue.$1,
          fontSize: size * 0.42,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final style = context.dym.text.label.copyWith(
      fontSize: 12,
      color: AdminPalette.ink3,
      fontWeight: FontWeight.w500,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Row(
        children: [
          Expanded(flex: 5, child: Text(l10n.adminColStore, style: style)),
          Expanded(flex: 2, child: Text(l10n.adminColType, style: style)),
          Expanded(flex: 2, child: Text(l10n.adminColStatus, style: style)),
          Expanded(flex: 2, child: Text(l10n.adminActorVendor, style: style)),
          const SizedBox(width: 24),
        ],
      ),
    );
  }
}

class _StoreRow extends StatelessWidget {
  const new({
    required this.row,
    required this.wide,
    required this.selected,
    required this.onTap,
  });

  final AdminStoreRow row;
  final bool wide;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final origin =
        row.originLabel?.resolve(
          Localizations.localeOf(context).languageCode,
        ) ??
        '';
    final place = [?row.zoneName, ?row.cityName].join(' · ');
    final status = AdminPill(
      _statusLabel(l10n, row.status),
      tone: _statusTone(row.status),
    );
    final name = Row(
      children: [
        _Avatar(name: row.name),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                row.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.label.copyWith(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
              if (place.isNotEmpty || !wide)
                Text(
                  wide
                      ? place
                      : [
                          if (origin.isNotEmpty) origin,
                          ?row.ownerFirstName,
                        ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.label.copyWith(
                    fontSize: 12,
                    color: AdminPalette.ink3,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
    return Material(
      color: selected ? const Color(0xFFF3F8F5) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AdminPalette.line)),
          ),
          child: Row(
            children: [
              if (wide) ...[
                Expanded(flex: 5, child: name),
                Expanded(
                  flex: 2,
                  child: Text(
                    origin,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.label,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Align(alignment: Alignment.centerLeft, child: status),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    row.ownerFirstName ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.label,
                  ),
                ),
              ] else ...[
                Expanded(child: name),
                status,
              ],
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AdminPalette.ink3,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _statusLabel(DymLocalizations l10n, AdminStoreStatus status) =>
    switch (status) {
      AdminStoreStatus.active => l10n.adminStoreActive,
      AdminStoreStatus.draft => l10n.adminStoreDraft,
      _ => l10n.adminStoreSuspended,
    };

AdminTone _statusTone(AdminStoreStatus status) => switch (status) {
  AdminStoreStatus.active => AdminTone.success,
  AdminStoreStatus.suspended => AdminTone.danger,
  _ => AdminTone.warning,
};
