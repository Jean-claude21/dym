import 'package:dym_auth/dym_auth.dart';
import 'package:dym_client/features/cart/cart_service.dart';
import 'package:dym_client/features/cart/cart_viewmodels.dart';
import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// Écran 36 : nouvelle adresse ou modification. Pour moi ou pour
/// un proche, puis le point (position ou carte), le repère et le téléphone.
class AddressFormView extends StackedView<AddressFormViewModel> {
  const new({
    required this.service,
    required this.onDone,
    super.key,
    this.initial,
  });

  final CartService service;
  final CustomerAddress? initial;

  /// Fin de l'écran : `true` si l'adresse est enregistrée.
  final ValueChanged<bool> onDone;

  @override
  AddressFormViewModel viewModelBuilder(BuildContext context) =>
      AddressFormViewModel(service: service, initial: initial);

  @override
  void onViewModelReady(AddressFormViewModel viewModel) => viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    AddressFormViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final header = CartHeader(
      title: vm.editing ? l10n.addressEditTitle : l10n.addressNewTitle,
      onBack: () => onDone(false),
    );
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            header,
            Expanded(
              child: vm.ready
                  ? _Form(vm: vm)
                  : DiscoveryState(
                      failure: vm.isBusy ? null : vm.failure,
                      onRetry: vm.load,
                    ),
            ),
            if (vm.ready)
              DymContentWidth.form(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  child: DymButton(
                    label: l10n.addressSave,
                    icon: Icons.check_rounded,
                    loading: vm.isBusy,
                    onPressed: vm.canSave
                        ? () async {
                            if (await vm.save()) onDone(true);
                          }
                        : null,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Form extends StatefulWidget {
  const new({required this.vm});

  final AddressFormViewModel vm;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  late final _label = TextEditingController(text: widget.vm.label);
  late final _recipient = TextEditingController(text: widget.vm.recipient);
  late final _landmark = TextEditingController(text: widget.vm.landmark);
  late final _phone = TextEditingController(text: widget.vm.phone);

  @override
  void dispose() {
    _label.dispose();
    _recipient.dispose();
    _landmark.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = widget.vm;
    final children = <Widget>[
      // La question d'abord : pour qui ?
      Wrap(
        spacing: DymTokenSpace.s2,
        children: [
          DymFilterChip(
            label: l10n.addressForMe,
            icon: Icons.person_outline_rounded,
            selected: !vm.forSomeone,
            onTap: () => vm.setForSomeone(value: false),
          ),
          DymFilterChip(
            label: l10n.addressForSomeone,
            icon: Icons.favorite_outline_rounded,
            selected: vm.forSomeone,
            onTap: () => vm.setForSomeone(value: true),
          ),
        ],
      ),
      const SizedBox(height: DymTokenSpace.s4),
      if (vm.forSomeone)
        DymTextField(
          label: l10n.addressRecipient,
          controller: _recipient,
          maxLength: 60,
          textCapitalization: TextCapitalization.words,
          autofillHints: const [AutofillHints.name],
          onChanged: vm.setRecipient,
          status: vm.showErrors && !vm.recipientValid
              ? DymFieldStatus.error
              : DymFieldStatus.none,
          message: vm.showErrors && !vm.recipientValid
              ? l10n.addressRecipientInvalid
              : null,
        )
      else
        Wrap(
          spacing: DymTokenSpace.s2,
          runSpacing: DymTokenSpace.s1,
          children: [
            for (final kind in AddressKind.values)
              DymFilterChip(
                label: addressTitle(l10n, kind, null),
                icon: addressIcon(kind),
                selected: vm.kind == kind,
                onTap: () => vm.setKind(kind),
              ),
          ],
        ),
      if (!vm.forSomeone && vm.kind == AddressKind.other) ...[
        const SizedBox(height: DymTokenSpace.s2),
        DymTextField(
          label: l10n.addressLabel,
          controller: _label,
          maxLength: 40,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (v) => vm.label = v,
        ),
      ],
      const SizedBox(height: DymTokenSpace.s4),
      Text(l10n.addressWhere, style: t.title),
      const SizedBox(height: DymTokenSpace.s2),
      if (vm.place case final place?)
        Row(
          children: [
            Icon(Icons.place_outlined, color: c.brand),
            const SizedBox(width: DymTokenSpace.s2),
            Expanded(
              child: Text(
                placeLabel(l10n, place),
                style: t.body.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              onPressed: () async {
                final next = await showPlaceMap(
                  context,
                  finder: vm.service.places,
                  initial: place.point,
                  confirmLabel: l10n.addressPlaceDoorConfirm,
                  showStores: false,
                );
                if (next != null) vm.choosePlace(next);
              },
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: c.brandDeep,
              ),
              child: Text(l10n.placeChange),
            ),
          ],
        )
      else
        PlaceChoice(
          finder: vm.service.places,
          onChosen: vm.choosePlace,
          primary: false,
          confirmLabel: l10n.addressPlaceDoorConfirm,
          showStores: false,
        ),
      if (vm.place != null && !vm.placeValid)
        CartIssue(label: l10n.addressOutside)
      else if (vm.showErrors && vm.place == null)
        CartIssue(label: l10n.addressPlaceRequired),
      // Le libellé du champ suffit : pas de titre qui le répète.
      const SizedBox(height: DymTokenSpace.s4),
      DymTextField(
        label: l10n.addressLandmark,
        hint: l10n.addressLandmarkHint,
        controller: _landmark,
        maxLength: 200,
        minLines: 2,
        maxLines: 4,
        textCapitalization: TextCapitalization.sentences,
        onChanged: vm.setLandmark,
        status: vm.showErrors && !vm.landmarkValid
            ? DymFieldStatus.error
            : DymFieldStatus.none,
        message: vm.showErrors && !vm.landmarkValid
            ? l10n.addressLandmarkInvalid
            : null,
      ),
      const SizedBox(height: DymTokenSpace.s4),
      DymTextField(
        label: vm.forSomeone ? l10n.addressRecipientPhone : l10n.addressPhone,
        controller: _phone,
        icon: Icons.phone_rounded,
        keyboardType: TextInputType.phone,
        autofillHints: const [AutofillHints.telephoneNumber],
        onChanged: vm.setPhone,
        status: vm.showErrors && !vm.phoneValid
            ? DymFieldStatus.error
            : DymFieldStatus.none,
        message: vm.showErrors && !vm.phoneValid
            ? l10n.addressPhoneInvalid
            : null,
      ),
      const SizedBox(height: DymTokenSpace.s4),
      if (!vm.forSomeone)
        DymSwitchTile(
          title: l10n.addressMakeDefault,
          value: vm.isDefault,
          onChanged: (v) => vm.setDefault(value: v),
        ),
      if (vm.saveFailure != null)
        CartIssue(
          label: vm.saveFailure is NetworkFailure
              ? l10n.errorOffline
              : l10n.errorGeneric,
        ),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      children: [for (final w in children) DymContentWidth.form(child: w)],
    );
  }
}
