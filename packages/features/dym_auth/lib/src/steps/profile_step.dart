import 'package:dym_auth/src/auth_flow_viewmodel.dart';
import 'package:dym_auth/src/legal_links.dart';
import 'package:dym_auth/src/place/place_views.dart';
import 'package:dym_auth/src/widgets/step_scaffold.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Prénom, lieu et accord sur les conditions. En visite sans compte, le lieu
/// seul : l'app s'ouvre dès qu'il est choisi (spec 117).
class ProfileStep extends StatefulWidget {
  const new({
    required this.viewModel,
    super.key,
    this.legalBase,
    this.delivers = true,
  });

  final AuthFlowViewModel viewModel;
  final Uri? legalBase;

  /// Cliente : on demande où livrer ; vendeuse et livreur : où l'on est.
  final bool delivers;

  @override
  State<ProfileStep> createState() => _ProfileStepState();
}

class _ProfileStepState extends State<ProfileStep> {
  late final TextEditingController _name = TextEditingController(
    text: widget.viewModel.firstName,
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    if (vm.browsing) return _BrowseStep(viewModel: vm);
    final question = widget.delivers ? l10n.placeQuestion : l10n.placeWhereYou;
    return StepScaffold(
      title: l10n.authProfileTitle,
      subtitle: Text(l10n.authProfileSubtitle),
      action: DymButton(
        label: l10n.authStart,
        loading: vm.isBusy,
        onPressed: vm.canSubmitProfile ? vm.submitProfile : null,
      ),
      children: [
        DymTextField(
          label: l10n.authFirstNameLabel,
          controller: _name,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.givenName],
          onChanged: vm.setFirstName,
          status: vm.authError == AuthError.firstNameInvalid
              ? DymFieldStatus.error
              : DymFieldStatus.none,
          message: l10n.authFirstNameInvalid,
        ),
        const SizedBox(height: DymTokenSpace.s5),
        Text(question, style: t.title),
        const SizedBox(height: DymTokenSpace.s2),
        if (vm.place case final place?)
          _ChosenPlace(
            place: place,
            onChange: () async {
              final next = await showPlaceMap(
                context,
                finder: vm.places,
                initial: place.point,
                confirmLabel: widget.delivers ? null : l10n.placeHere,
                showStores: widget.delivers,
              );
              if (next != null) vm.choosePlace(next);
            },
          )
        else
          PlaceChoice(
            finder: vm.places,
            onChosen: vm.choosePlace,
            confirmLabel: widget.delivers ? null : l10n.placeHere,
            showStores: widget.delivers,
          ),
        const SizedBox(height: DymTokenSpace.s4),
        Divider(height: 1, color: c.hairline),
        CheckboxListTile(
          value: vm.termsAccepted,
          onChanged: (v) => vm.setTermsAccepted(accepted: v ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          activeColor: c.brand,
          isError: vm.authError == AuthError.termsRequired,
          title: Text(l10n.authTermsAccept, style: t.body),
        ),
        if (widget.legalBase case final base?)
          LegalLinks(base: base, alignment: WrapAlignment.start),
        if (vm.authError != AuthError.firstNameInvalid)
          AuthErrorBanner(error: vm.authError),
        if (vm.authError == AuthError.offline ||
            vm.authError == AuthError.generic) ...[
          const SizedBox(height: DymTokenSpace.s2),
          DymButton(
            label: l10n.retry,
            variant: DymButtonVariant.secondary,
            compact: true,
            onPressed: vm.countries.isEmpty
                ? vm.loadCountries
                : vm.submitProfile,
          ),
        ],
      ],
    );
  }
}

/// Lieu retenu : son nom, et « Changer de lieu ».
class _ChosenPlace extends StatelessWidget {
  const new({required this.place, required this.onChange});

  final DeliveryPlace place;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return Row(
      children: [
        Icon(Icons.place_outlined, color: c.brand),
        const SizedBox(width: DymTokenSpace.s2),
        Expanded(
          child: Text(
            placeLabel(l10n, place),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.body.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        TextButton(
          onPressed: onChange,
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            foregroundColor: c.brandDeep,
          ),
          child: Text(l10n.placeChange),
        ),
      ],
    );
  }
}

/// Visite sans compte : une question, deux gestes sous le pouce.
class _BrowseStep extends StatelessWidget {
  const new({required this.viewModel});

  final AuthFlowViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return StepScaffold(
      title: l10n.placeQuestion,
      subtitle: Text(l10n.placeLead),
      onBack: viewModel.back,
      action: PlaceChoice(
        finder: viewModel.places,
        onChosen: viewModel.choosePlace,
      ),
      children: [
        const SizedBox(height: DymTokenSpace.s4),
        Image.asset(
          'assets/welcome_character.webp',
          package: 'dym_auth',
          height: 280,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ],
    );
  }
}
