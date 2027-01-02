import 'dart:async';

import 'package:dym_auth/src/auth_flow_viewmodel.dart';
import 'package:dym_auth/src/auth_service.dart';
import 'package:dym_auth/src/legal_links.dart';
import 'package:dym_auth/src/widgets/step_scaffold.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

ImageProvider _asset(String name) =>
    AssetImage('assets/$name', package: 'dym_auth');

/// Bienvenue de l'app cliente (maquette « Raffiné ») : le personnage DYM, une
/// phrase, Google d'abord, l'email ensuite, et la visite sans compte.
class WelcomeStep extends StatelessWidget {
  const new({
    required this.viewModel,
    super.key,
    this.legalBase,
    this.localePreference,
  });

  final AuthFlowViewModel viewModel;
  final Uri? legalBase;
  final LocalePreference? localePreference;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);

    final header = Row(
      children: [
        const DymLogo(height: 24),
        const Spacer(),
        if (localePreference case final preference?)
          LanguageButton(preference: preference),
      ],
    );
    final character = Image(
      image: _asset('welcome_character.webp'),
      fit: BoxFit.contain,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    final title = l10n.welcomeTitle;
    final brand = title.indexOf('DYM');
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: title.substring(0, brand)),
              TextSpan(
                text: 'DYM',
                style: TextStyle(color: c.brand),
              ),
              TextSpan(text: title.substring(brand + 3)),
            ],
          ),
          textAlign: TextAlign.center,
          style: t.display,
        ),
        const SizedBox(height: 8),
        Text(
          l10n.welcomeLead,
          textAlign: TextAlign.center,
          style: t.body.copyWith(color: c.textSecondary),
        ),
      ],
    );
    final actions = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuthErrorBanner(error: vm.authError),
        const SizedBox(height: 16),
        _Methods(viewModel: vm),
        if (vm.canBrowse)
          TextButton(
            onPressed: vm.isBusy ? null : vm.chooseBrowse,
            style: TextButton.styleFrom(
              minimumSize: const Size.fromHeight(DymTokenSize.touchMin),
              foregroundColor: c.brandDeep,
            ),
            child: Text(l10n.authBrowse),
          ),
        if (legalBase case final base?) LegalLinks(base: base),
      ],
    );

    return Scaffold(
      backgroundColor: c.card,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            if (box.maxWidth > box.maxHeight) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
                child: Row(
                  children: [
                    Expanded(child: Center(child: character)),
                    const SizedBox(width: 32),
                    Expanded(
                      child: Column(
                        children: [
                          header,
                          Expanded(
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: DymTokenLayout.formMax,
                                ),
                                child: SingleChildScrollView(
                                  child: Column(children: [text, actions]),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }
            final inset = DymLayout.sideInset(
              box.maxWidth,
              gutter: 24,
              maxWidth: DymTokenLayout.formMax,
            );
            return Padding(
              padding: EdgeInsets.fromLTRB(inset, 12, inset, 12),
              child: Column(
                children: [
                  header,
                  // Le personnage prend la place que le texte lui laisse.
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: character),
                    ),
                  ),
                  text,
                  const SizedBox(height: 16),
                  actions,
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// « FR ▾ » : langue de l'app, changée tout de suite et gardée.
class LanguageButton extends StatelessWidget {
  const new({required this.preference, super.key});

  final LocalePreference preference;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final current = Localizations.localeOf(context).languageCode;
    return PopupMenuButton<String>(
      tooltip: DymLocalizations.of(context).accountLanguageRow,
      initialValue: current,
      color: c.card,
      onSelected: (code) => unawaited(preference.choose(code)),
      itemBuilder: (_) => [
        for (final locale in DymLocalizations.supportedLocales)
          PopupMenuItem(
            value: locale.languageCode,
            // Chaque langue s'écrit dans sa propre langue.
            child: Text(lookupDymLocalizations(locale).languageName),
          ),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border.all(color: c.hairline),
          borderRadius: BorderRadius.circular(DymTokenRadius.field),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(current.toUpperCase(), style: t.label),
            const SizedBox(width: 4),
            Icon(Icons.expand_more_rounded, size: 18, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// Google d'abord (choix du porteur, 2026-11-13), puis email et WhatsApp.
class _Methods extends StatelessWidget {
  const new({required this.viewModel});

  final AuthFlowViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final l10n = DymLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: DymTokenSpace.s2,
      children: [
        if (vm.googleAvailable)
          DymButton(
            label: l10n.authContinueGoogle,
            variant: DymButtonVariant.surface,
            leading: const DymGoogleLogo(),
            loading: vm.isBusy,
            onPressed: vm.chooseGoogle,
          ),
        DymButton(
          label: l10n.authContinueEmail,
          icon: Icons.mail_outline_rounded,
          variant: vm.googleAvailable
              ? DymButtonVariant.surface
              : DymButtonVariant.primary,
          onPressed: vm.isBusy ? null : vm.chooseEmail,
        ),
        // Connexion WhatsApp (spec 105), quand elle est branchée. Sa place est
        // gardée dès l'affichage : la réponse du serveur ne déplace pas les
        // autres boutons sous le doigt (spec 122).
        if (vm.whatsApp != null)
          Visibility(
            visible: vm.whatsAppAvailable,
            maintainState: true,
            maintainAnimation: true,
            maintainSize: true,
            child: DymButton(
              label: l10n.authContinueWhatsApp,
              leading: const DymWhatsAppLogo(),
              variant: DymButtonVariant.surface,
              onPressed: vm.whatsAppAvailable && !vm.isBusy
                  ? vm.chooseWhatsApp
                  : null,
            ),
          ),
      ],
    );
  }
}

/// Bienvenue des apps vendeuse et livreur (design « Épuré ») : une photo du
/// métier, le nom de l'app, trois promesses, puis email ou Google.
class VendorWelcomeStep extends StatelessWidget {
  const new({
    required this.viewModel,
    super.key,
    this.delivery = false,
    this.legalBase,
    this.localePreference,
  });

  final AuthFlowViewModel viewModel;

  /// Accueil de l'app livreur (mêmes gestes, autre photo et autres textes).
  final bool delivery;
  final Uri? legalBase;
  final LocalePreference? localePreference;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final points = delivery
        ? [
            (Icons.near_me_outlined, l10n.deliveryPoint1),
            (Icons.phone_in_talk_outlined, l10n.deliveryPoint2),
            (Icons.verified_user_outlined, l10n.deliveryPoint3),
          ]
        : [
            (Icons.add_a_photo_outlined, l10n.vendorPoint1),
            (Icons.receipt_long_outlined, l10n.vendorPoint2),
            (Icons.payments_outlined, l10n.vendorPoint3),
          ];
    final photo = Image(
      image: _asset(delivery ? 'courier_hero.webp' : 'vendor_hero.webp'),
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      errorBuilder: (_, _, _) => ColoredBox(color: c.tintVertTendre),
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                delivery ? l10n.appNameDelivery : l10n.appNameVendor,
                style: t.display.copyWith(fontSize: 30),
              ),
            ),
            if (localePreference case final preference?)
              LanguageButton(preference: preference),
          ],
        ),
        const SizedBox(height: DymTokenSpace.s2),
        Text(
          delivery ? l10n.deliveryWelcomeBody : l10n.vendorWelcomeBody,
          style: t.body.copyWith(fontSize: 16, color: c.textSecondary),
        ),
        const SizedBox(height: DymTokenSpace.s4),
        for (final (icon, text) in points)
          Padding(
            padding: const EdgeInsets.only(bottom: DymTokenSpace.s3),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: c.tintVertTendre,
                    borderRadius: BorderRadius.circular(DymTokenRadius.field),
                  ),
                  child: Icon(icon, color: c.brandDeep, size: 20),
                ),
                const SizedBox(width: DymTokenSpace.s3),
                Expanded(child: Text(text, style: t.body)),
              ],
            ),
          ),
        const SizedBox(height: DymTokenSpace.s2),
        AuthErrorBanner(error: vm.authError),
        _Methods(viewModel: vm),
        if (legalBase case final base?) LegalLinks(base: base),
      ],
    );
    return Scaffold(
      backgroundColor: c.background,
      body: LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth > box.maxHeight) {
            return Row(
              children: [
                Expanded(child: SizedBox.expand(child: photo)),
                Expanded(
                  child: SafeArea(
                    left: false,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(32, 24, 32, 16),
                      child: content,
                    ),
                  ),
                ),
              ],
            );
          }
          final inset = DymLayout.sideInset(
            box.maxWidth,
            gutter: DymLayout.gutter(context),
            maxWidth: DymTokenLayout.formMax,
          );
          // Petit écran : la photo garde un tiers de la hauteur, le reste
          // défile sans jamais masquer les boutons.
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: box.maxHeight * 0.42, child: photo),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(inset, 24, inset, 12),
                    child: content,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
