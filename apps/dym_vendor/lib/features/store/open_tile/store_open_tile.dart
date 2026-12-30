import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:dym_vendor/features/store/my_store/my_store_viewmodel.dart';
import 'package:dym_vendor/features/store/store_service.dart';
import 'package:dym_vendor/features/store/widgets/store_widgets.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// « Ouverte / Fermée » en un geste, en tête d'Aujourd'hui : c'est la première
/// chose que la vendeuse règle en arrivant. Rien tant que la boutique n'est
/// pas lue.
class StoreOpenTile extends StackedView<MyStoreViewModel> {
  const new({required this.service, super.key});

  final StoreService service;

  @override
  MyStoreViewModel viewModelBuilder(BuildContext context) =>
      MyStoreViewModel(service: service, onEdit: (_) async {});

  @override
  void onViewModelReady(MyStoreViewModel viewModel) => viewModel.load();

  @override
  Widget builder(BuildContext context, MyStoreViewModel vm, Widget? child) {
    final l10n = DymLocalizations.of(context);
    final store = vm.store;
    if (store == null) return const SizedBox.shrink();
    final locked = vm.suspended || vm.inReview || vm.rejected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DymSwitchTile(
          title: vm.closedByHours
              ? l10n.myStoreClosedByHours
              : store.isOpen
              ? l10n.myStoreOpen
              : l10n.myStoreClosed,
          subtitle: vm.closedByHours
              ? l10n.myStoreClosedByHoursHint
              : store.isOpen
              ? l10n.myStoreOpenHint
              : l10n.myStoreClosedHint,
          value: store.isOpen,
          onChanged: locked || vm.toggling || !store.can('orders')
              ? null
              : (open) => vm.setOpen(open: open),
        ),
        if (vm.suspended)
          StorePrivacyNote(text: l10n.myStoreSuspended)
        else if (vm.inReview)
          StorePrivacyNote(text: l10n.myStoreInReview)
        else if (vm.rejected)
          StorePrivacyNote(text: l10n.myStoreRejected)
        else
          StoreErrorBanner(failure: vm.toggleFailure),
      ],
    );
  }
}
