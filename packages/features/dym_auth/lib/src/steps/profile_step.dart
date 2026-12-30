import 'package:dym_auth/src/auth_flow_viewmodel.dart';
import 'package:dym_auth/src/legal_links.dart';
import 'package:dym_auth/src/widgets/step_scaffold.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Prénom et adresse (maquette 12) : position ou recherche, sans liste de
/// quartiers imposée, puis l'accord sur les conditions.
class ProfileStep extends StatefulWidget {
  const new({required this.viewModel, super.key, this.legalBase});

  final AuthFlowViewModel viewModel;
  final Uri? legalBase;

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
    final locale = Localizations.localeOf(context).languageCode;
    final browsing = vm.browsing;
    return StepScaffold(
      title: browsing ? l10n.authBrowseTitle : l10n.authProfileTitle,
      subtitle: Text(
        browsing ? l10n.authBrowseSubtitle : l10n.authProfileSubtitle,
      ),
      action: DymButton(
        label: browsing ? l10n.authBrowseAction : l10n.authStart,
        loading: vm.isBusy,
        onPressed: !vm.canSubmitProfile
            ? null
            : (browsing ? vm.submitBrowse : vm.submitProfile),
      ),
      children: [
        if (!browsing) ...[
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
        ],
        Text(l10n.authZoneLabel, style: t.title),
        const SizedBox(height: DymTokenSpace.s2),
        if (vm.countries.length > 1) ...[
          Wrap(
            spacing: DymTokenSpace.s2,
            runSpacing: DymTokenSpace.s2,
            children: [
              for (final country in vm.countries)
                DymFilterChip(
                  label: country.name.resolve(locale),
                  selected: country.code == vm.countryCode,
                  onTap: () => vm.selectCountry(country.code),
                ),
            ],
          ),
          const SizedBox(height: DymTokenSpace.s3),
        ],
        if (vm.zones.isEmpty && vm.isBusy)
          Center(child: CircularProgressIndicator(color: c.brand))
        else
          DymPlacePicker(
            places: [
              for (final zone in vm.zones)
                DymPlace(
                  id: zone.id,
                  name: zone.name,
                  detail: vm.cityNameOf(zone),
                ),
            ],
            selectedId: vm.zoneId,
            onSelected: vm.selectZone,
            searchLabel: l10n.zoneSearchLabel,
            searchHint: l10n.zoneSearchHint,
            noResultLabel: l10n.zoneNoResult,
            onLocate: vm.locate,
            locateLabel: vm.locating ? l10n.zoneLocating : l10n.zoneUseLocation,
            locating: vm.locating,
            message: switch (vm.location) {
              ZoneLocation.unavailable => l10n.zoneLocationUnavailable,
              ZoneLocation.outside => l10n.zoneOutsideArea,
              ZoneLocation.found || null => null,
            },
          ),
        const SizedBox(height: DymTokenSpace.s3),
        Text(
          l10n.authZoneHint,
          style: t.label.copyWith(fontSize: 14, color: c.textSecondary),
        ),
        if (!browsing) ...[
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
        ],
        if (vm.authError != AuthError.firstNameInvalid)
          AuthErrorBanner(error: vm.authError),
        if (vm.authError == AuthError.offline ||
            vm.authError == AuthError.generic) ...[
          const SizedBox(height: DymTokenSpace.s2),
          DymButton(
            label: l10n.retry,
            variant: DymButtonVariant.secondary,
            compact: true,
            onPressed: vm.zones.isEmpty ? vm.loadZones : vm.submitProfile,
          ),
        ],
      ],
    );
  }
}
