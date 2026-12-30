import 'dart:async';

import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:dym_vendor/features/broadcast/broadcast_view.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// Alerte de stock bas (spec 021), ouverte depuis le Catalogue.
Future<void> showLowStockSheet(
  BuildContext context,
  VendorBroadcastService service,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => LowStockSheet(service: service),
);

class LowStockSheet extends StackedView<BroadcastViewModel> {
  const new({required this.service, super.key});

  final VendorBroadcastService service;

  @override
  BroadcastViewModel viewModelBuilder(BuildContext context) =>
      BroadcastViewModel(service: service);

  @override
  void onViewModelReady(BroadcastViewModel viewModel) =>
      unawaited(viewModel.load());

  @override
  Widget builder(BuildContext context, BroadcastViewModel vm, Widget? child) {
    final l10n = DymLocalizations.of(context);
    final audience = vm.audience;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          DymLayout.gutter(context),
          0,
          DymLayout.gutter(context),
          DymTokenSpace.s5,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.lowStockTitle, style: context.dym.text.title),
            const SizedBox(height: DymTokenSpace.s2),
            if (audience == null)
              Center(
                child: vm.failure == null
                    ? const CircularProgressIndicator()
                    : TextButton(onPressed: vm.load, child: Text(l10n.retry)),
              )
            else ...[
              DymSwitchTile(
                title: l10n.lowStockEnabled,
                value: audience.lowStockThreshold != null,
                onChanged: (on) => vm.setThreshold(on ? 5 : null),
              ),
              if (audience.lowStockThreshold case final current?) ...[
                const SizedBox(height: DymTokenSpace.s2),
                Wrap(
                  spacing: DymTokenSpace.s2,
                  runSpacing: DymTokenSpace.s2,
                  children: [
                    for (final n in {...BroadcastViewModel.thresholds, current})
                      DymFilterChip(
                        label: l10n.productStockCount(n),
                        selected: n == current,
                        onTap: () => vm.setThreshold(n),
                      ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
