import 'dart:async';

import 'package:dym_account/src/account_viewmodel.dart';
import 'package:dym_auth/dym_auth.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// Écran « Moi » (modèle « Réglages », décision 0025) : profil, commande en
/// cours, groupes titrés (Mes courses, Argent, Ensemble, Créer, Réglages),
/// déconnexion et suppression du compte avec confirmation. Une entrée sans
/// destination (app qui ne la propose pas) n'est pas affichée.
class AccountView extends StackedView<AccountViewModel> {
  const new({
    required this.service,
    required this.onSignedOut,
    super.key,
    this.onAddresses,
    this.onNotifications,
    this.onMessages,
    this.onHelp,
    this.onWallet,
    this.onFavorites,
    this.onBaskets,
    this.onSpaces,
    this.onCreator,
    this.onGroupBuys,
    this.onMembership,
    this.onOrders,
    this.onDataSaver,
    this.legalBase,
    this.banner,
    this.ordersValue,
    this.walletValue,
    this.basketsValue,
    this.spacesValue,
    this.membershipValue,
  });

  final AuthService service;
  final void Function() onSignedOut;

  /// Mes adresses (app cliente) ; nul : non affiché.
  final VoidCallback? onAddresses;

  /// Réglages des notifications ; nul : non affiché.
  final VoidCallback? onNotifications;

  /// Mes messages (app cliente, spec 015) ; nul : non affiché.
  final VoidCallback? onMessages;

  /// Aide (spec 016) ; nul : non affiché.
  final VoidCallback? onHelp;

  /// Wallet et poches (spec 025) ; absent : ligne masquée.
  final VoidCallback? onWallet;

  /// Favoris et paniers enregistrés (spec 030) ; absents : lignes masquées.
  final VoidCallback? onFavorites;
  final VoidCallback? onBaskets;

  /// Espaces partagés (spec 031) ; absent : ligne masquée.
  final VoidCallback? onSpaces;

  /// Achats groupés entre voisins (spec 051) ; absent : ligne masquée.
  final VoidCallback? onGroupBuys;

  /// Économie de données (spec 103) ; null : pas de réglage.
  final VoidCallback? onDataSaver;

  /// DYM+ (spec 052) ; absent : ligne masquée.
  final VoidCallback? onMembership;

  /// Studio créatrice (spec 036) ; absent : ligne masquée.
  final VoidCallback? onCreator;

  /// Mes commandes (app cliente, design « Épuré ») ; absent : ligne masquée.
  final VoidCallback? onOrders;

  /// Pages légales (Functions) ; nulle : ligne masquée.
  final Uri? legalBase;

  /// Bandeau en tête ; nul : rien.
  final Widget? banner;

  /// Valeurs à droite des lignes (maquette m5) : « 1 en cours », solde du
  /// wallet. Nulles : rien d'affiché.
  final String? ordersValue;
  final String? walletValue;

  /// « 3 paniers », nom de l'espace, « Actif jusqu'au 12 janv. ».
  final String? basketsValue;
  final String? spacesValue;
  final String? membershipValue;

  @override
  AccountViewModel viewModelBuilder(BuildContext context) =>
      AccountViewModel(service: service, onSignedOut: onSignedOut);

  @override
  Widget builder(
    BuildContext context,
    AccountViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);

    DymSettingsRow? row(
      IconData icon,
      String label,
      VoidCallback? tap, {
      String? value,
    }) => tap == null
        ? null
        : DymSettingsRow(icon: icon, label: label, value: value, onTap: tap);
    // Groupes titrés (décision 0025) ; un groupe sans ligne disparaît.
    final groups = [
      DymSettingsGroup(
        title: l10n.accountGroupShopping,
        rows: [
          row(
            Icons.receipt_long_outlined,
            l10n.ordersMineTitle,
            onOrders,
            value: ordersValue,
          ),
          row(
            // « Mes courses » : listes et paniers gardés (maquette m5).
            Icons.checklist_rounded,
            l10n.accountBaskets,
            onBaskets,
            value: basketsValue,
          ),
          row(
            Icons.favorite_border_rounded,
            l10n.accountFavorites,
            onFavorites,
          ),
          row(Icons.place_outlined, l10n.accountAddresses, onAddresses),
        ],
      ),
      DymSettingsGroup(
        title: l10n.accountGroupMoney,
        rows: [
          row(
            Icons.account_balance_wallet_outlined,
            l10n.accountWallet,
            onWallet,
            value: walletValue,
          ),
          row(
            Icons.workspace_premium_outlined,
            l10n.accountMembership,
            onMembership,
            value: membershipValue,
          ),
        ],
      ),
      DymSettingsGroup(
        title: l10n.accountGroupTogether,
        rows: [
          row(
            Icons.groups_outlined,
            l10n.accountSpaces,
            onSpaces,
            value: spacesValue,
          ),
          row(Icons.diversity_3_outlined, l10n.accountGroupBuys, onGroupBuys),
          row(
            Icons.chat_bubble_outline_rounded,
            l10n.chatMyMessages,
            onMessages,
          ),
        ],
      ),
      DymSettingsGroup(
        title: l10n.accountGroupCreate,
        rows: [row(Icons.videocam_outlined, l10n.accountCreator, onCreator)],
      ),
      DymSettingsGroup(
        title: l10n.accountGroupSettings,
        rows: [
          row(
            Icons.notifications_none_rounded,
            l10n.accountNotifications,
            onNotifications,
          ),
          row(
            Icons.language_rounded,
            l10n.accountLanguageRow,
            viewModel.isBusy ? null : () => _chooseLanguage(context, viewModel),
            value: l10n.languageName,
          ),
          row(Icons.data_saver_on_outlined, l10n.accountDataSaver, onDataSaver),
          row(Icons.help_outline_rounded, l10n.accountHelp, onHelp),
          row(
            Icons.description_outlined,
            l10n.accountLegal,
            switch (legalBase) {
              final base? => () => unawaited(
                openLegalPage(context, base, LegalPage.terms),
              ),
              null => null,
            },
          ),
        ],
      ),
    ];

    final profile = Semantics(
      button: true,
      label: l10n.accountEditName,
      child: InkWell(
        borderRadius: BorderRadius.circular(DymTokenRadius.card),
        onTap: viewModel.isBusy ? null : () => _rename(context, viewModel),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: c.muted,
                child: Text(
                  viewModel.initial,
                  style: t.title.copyWith(color: c.textPrimary),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(viewModel.firstName, style: t.title),
                    if (viewModel.email != null)
                      Text(
                        viewModel.email!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.label.copyWith(color: c.textSecondary),
                      ),
                  ],
                ),
              ),
              // « Modifier » en toutes lettres (maquette m5).
              Text(
                l10n.accountEdit,
                style: t.body.copyWith(
                  color: c.brand,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: c.card,
      body: DymSettingsPage(
        title: l10n.accountTitle,
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            profile,
            if (banner case final b?) ...[const SizedBox(height: 16), b],
          ],
        ),
        groups: groups,
        footer: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DymSettingsRow(
              icon: Icons.logout_rounded,
              label: l10n.accountSignOut,
              onTap: viewModel.isBusy ? null : viewModel.signOut,
            ),
            DymSettingsRow(
              icon: Icons.delete_outline_rounded,
              label: l10n.accountDelete,
              destructive: true,
              onTap: viewModel.isBusy
                  ? null
                  : () => _confirmDelete(context, viewModel),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: DymPageMetrics.gutter,
              ),
              child: AuthErrorBanner(error: viewModel.authError),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _rename(BuildContext context, AccountViewModel viewModel) async {
    final name = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.dym.colors.card,
      constraints: const BoxConstraints(maxWidth: DymTokenLayout.formMax),
      builder: (_) => _NameSheet(initial: viewModel.firstName),
    );
    if (name != null && name.trim().isNotEmpty) await viewModel.rename(name);
  }

  Future<void> _chooseLanguage(
    BuildContext context,
    AccountViewModel viewModel,
  ) async {
    final current = Localizations.localeOf(context).languageCode;
    final codes = await viewModel.languages([
      for (final l in DymLocalizations.supportedLocales) l.languageCode,
    ]);
    if (!context.mounted || codes.isEmpty) return;
    final code = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: context.dym.colors.card,
      constraints: const BoxConstraints(maxWidth: DymTokenLayout.formMax),
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final code in codes)
                ListTile(
                  minTileHeight: 56,
                  leading: Icon(
                    code == current
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                  ),
                  // Chaque langue s'écrit dans sa propre langue.
                  title: Text(
                    lookupDymLocalizations(Locale(code)).languageName,
                  ),
                  onTap: () => Navigator.of(sheet).pop(code),
                ),
            ],
          ),
        ),
      ),
    );
    if (code != null && code != current) await viewModel.setLanguage(code);
  }

  Future<void> _confirmDelete(
    BuildContext context,
    AccountViewModel viewModel,
  ) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.dym.colors.card,
      constraints: const BoxConstraints(maxWidth: DymTokenLayout.formMax),
      builder: (context) => const _DeleteSheet(),
    );
    if (confirmed ?? false) await viewModel.deleteAccount();
  }
}

class _DeleteSheet extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          DymLayout.gutter(context),
          0,
          DymLayout.gutter(context),
          DymTokenSpace.s4,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: c.tintPimentClair,
              child: Icon(
                Icons.delete_rounded,
                color: c.pimentStrong,
                size: 36,
              ),
            ),
            const SizedBox(height: DymTokenSpace.s4),
            Text(
              l10n.accountDeleteTitle,
              textAlign: TextAlign.center,
              style: t.display.copyWith(fontSize: 26),
            ),
            const SizedBox(height: DymTokenSpace.s2),
            Text(
              l10n.accountDeleteBody,
              textAlign: TextAlign.center,
              style: t.body.copyWith(fontSize: 16, color: c.textSecondary),
            ),
            const SizedBox(height: DymTokenSpace.s5),
            DymButton(
              label: l10n.accountDeleteConfirm,
              variant: DymButtonVariant.destructive,
              onPressed: () => Navigator.of(context).pop(true),
            ),
            const SizedBox(height: DymTokenSpace.s3),
            DymButton(
              label: l10n.cancel,
              variant: DymButtonVariant.secondary,
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
      ),
    );
  }
}

/// Saisie du prénom (40 caractères au plus).
class _NameSheet extends StatefulWidget {
  const new({required this.initial});

  final String initial;

  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  late final _name = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    void save() => Navigator.of(context).pop(_name.text);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          DymLayout.gutter(context),
          0,
          DymLayout.gutter(context),
          MediaQuery.viewInsetsOf(context).bottom + DymTokenSpace.s4,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.accountEditName,
              style: context.dym.text.display.copyWith(fontSize: 24),
            ),
            const SizedBox(height: DymTokenSpace.s3),
            DymTextField(
              label: l10n.authFirstNameLabel,
              controller: _name,
              maxLength: 40,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.givenName],
              onSubmitted: (_) => save(),
            ),
            const SizedBox(height: DymTokenSpace.s4),
            ListenableBuilder(
              listenable: _name,
              builder: (context, _) => DymButton(
                label: l10n.accountSave,
                onPressed: _name.text.trim().isEmpty ? null : save,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
