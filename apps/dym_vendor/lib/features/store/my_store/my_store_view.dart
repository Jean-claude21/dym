import 'dart:async';

import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:dym_vendor/features/store/my_store/my_store_viewmodel.dart';
import 'package:dym_vendor/features/store/my_store/store_profile_view.dart';
import 'package:dym_vendor/features/store/onboarding/store_onboarding_viewmodel.dart';
import 'package:dym_vendor/features/store/staff/staff_view.dart';
import 'package:dym_vendor/features/store/store_service.dart';
import 'package:dym_vendor/features/store/store_summary.dart';
import 'package:dym_vendor/features/store/widgets/store_widgets.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// Écran 23 : « Boutique » : argent, avis, fiche, faire connaître, offres et
/// équipe. L'ouverture est sur Aujourd'hui (`StoreOpenTile`).
class MyStoreView extends StackedView<MyStoreViewModel> {
  const new({
    required this.service,
    required this.onEdit,
    super.key,
    this.onReviews,
    this.onMoney,
    this.onShare,
    this.onWholesale,
    this.onGroupOffers,
    this.onMembership,
    this.onContents,
    this.onBroadcast,
    this.onAccount,
    this.onStaff,
    this.onCouriers,
    this.onStoreSwitched,
    this.uploadPortrait,
    this.photo,
  });

  /// « Mon compte » (aide, langue, déconnexion) ; nul : masqué.
  /// Équipe de la boutique (propriétaire, spec 087).
  final VoidCallback? onStaff;

  /// Mes livreurs (spec 096).
  final VoidCallback? onCouriers;

  /// Boutique active changée : l'app recharge tout.
  final VoidCallback? onStoreSwitched;

  final VoidCallback? onAccount;

  /// Relancer mes clientes (spec 021) ; nul : non affiché.
  final VoidCallback? onBroadcast;

  /// Mes contenus (spec 020) ; nul : non affiché.
  final VoidCallback? onContents;

  final StoreService service;
  final Future<void> Function(StoreStep step) onEdit;

  /// Portrait de la vendeuse (spec 113) : photo envoyée, clé renvoyée ;
  /// nul : pas de portrait proposé.
  final Future<Result<String?>> Function(PhotoSource source)? uploadPortrait;

  /// Image d'une clé de photo (portrait affiché).
  final ImageProvider Function(String objectKey)? photo;

  /// Mes avis (écran 65) ; nul : non affiché.
  final VoidCallback? onReviews;

  /// « Mon argent » : caisse, ardoise, cash des livreurs ; nul : masqué.
  final void Function({bool till, bool courierCash})? onMoney;

  /// Partage du lien de la boutique (spec 048) ; nul : masqué.
  final VoidCallback? onShare;

  /// Achat de gros (spec 049) ; absent : masqué.
  final VoidCallback? onWholesale;

  /// Offres groupées (spec 051) ; absent : masqué.
  final VoidCallback? onGroupOffers;

  /// Pro et visibilité (spec 052) ; absent : masqué.
  final VoidCallback? onMembership;

  @override
  MyStoreViewModel viewModelBuilder(BuildContext context) => MyStoreViewModel(
    service: service,
    onEdit: onEdit,
    uploadPortrait: uploadPortrait,
  );

  @override
  void onViewModelReady(MyStoreViewModel viewModel) => viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    MyStoreViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final store = viewModel.store;
    final config = viewModel.config;
    if (store == null || config == null) {
      return SafeArea(
        child: viewModel.loadFailure == null
            ? Center(
                child: Semantics(
                  label: l10n.startupPreparing,
                  child: CircularProgressIndicator(color: c.brand),
                ),
              )
            : DymStateView(
                kind: viewModel.offline
                    ? DymStateKind.offline
                    : DymStateKind.error,
                title: viewModel.offline
                    ? l10n.errorOffline
                    : l10n.errorGeneric,
                message: l10n.errorLoadMessage,
                actionLabel: l10n.retry,
                onAction: viewModel.load,
              ),
      );
    }
    final summary = StoreSummary(
      store,
      config,
      Localizations.localeOf(context).languageCode,
    );
    Widget group(String? title, List<Widget> rows) => rows.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: DymTokenSpace.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: DymTokenSpace.s2),
                    child: Text(
                      title,
                      style: t.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                DymMenuGroup(children: rows),
              ],
            ),
          );
    DymMenuRow row(IconData icon, String label, VoidCallback onTap) =>
        DymMenuRow(icon: icon, label: label, onTap: onTap);
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, box) {
          final inset = DymLayout.sideInset(
            box.maxWidth,
            gutter: DymLayout.gutter(context),
            maxWidth: DymTokenLayout.formMax,
          );
          return ListView(
            padding: EdgeInsets.fromLTRB(inset, 16, inset, 24),
            children: [
              Semantics(
                header: true,
                child: Text(l10n.navStore, style: t.display),
              ),
              const SizedBox(height: DymTokenSpace.s3),
              // La boutique et son ouverture, en un geste.
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: c.tintVertTendre,
                    foregroundImage: switch ((store.portraitKey, photo)) {
                      (final key?, final image?) => image(key),
                      _ => null,
                    },
                    child: Text(
                      summary.initial,
                      style: t.title.copyWith(color: c.brandDeep),
                    ),
                  ),
                  const SizedBox(width: DymTokenSpace.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          store.name,
                          style: t.body.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (summary.originLabel case final origin?)
                          Text(
                            origin,
                            style: t.body.copyWith(color: c.textSecondary),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              // Portrait (spec 113) : la propriétaire montre son visage aux
              // clientes, sur sa boutique et ses stories.
              if (uploadPortrait != null && store.staffRole == 'owner') ...[
                const SizedBox(height: DymTokenSpace.s2),
                Text(
                  l10n.storePortraitHint,
                  style: t.label.copyWith(color: c.textSecondary),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      foregroundColor: c.brand,
                    ),
                    onPressed: viewModel.savingPortrait
                        ? null
                        : () => unawaited(_choosePortrait(context, viewModel)),
                    icon: const Icon(Icons.add_a_photo_outlined),
                    label: Text(
                      store.portraitKey == null
                          ? l10n.storePortraitAdd
                          : l10n.storePortraitChange,
                    ),
                  ),
                ),
                if (viewModel.portraitFailure != null)
                  Text(
                    l10n.errorGeneric,
                    style: t.label.copyWith(color: c.pimentStrong),
                  ),
              ],
              // L'ouverture se règle sur Aujourd'hui ; ici, ce qui la bloque.
              if (viewModel.suspended)
                StorePrivacyNote(text: l10n.myStoreSuspended)
              else if (viewModel.inReview)
                StorePrivacyNote(text: l10n.myStoreInReview)
              else if (viewModel.rejected)
                StorePrivacyNote(text: l10n.myStoreRejected),
              if (!store.isOwner)
                Padding(
                  padding: const EdgeInsets.only(top: DymTokenSpace.s3),
                  child: StorePrivacyNote(
                    text: l10n.staffYouAre(
                      staffRoleLabel(l10n, store.staffRole),
                    ),
                  ),
                ),
              group(null, [
                if (onMoney case final money?
                    when store.can('till') || store.can('orders'))
                  row(
                    Icons.account_balance_wallet_outlined,
                    l10n.moneyTitle,
                    () => money(
                      till: store.can('till'),
                      courierCash: store.can('orders'),
                    ),
                  ),
                if (onReviews case final reviews? when store.can('orders'))
                  row(Icons.star_outline_rounded, l10n.reviewMine, reviews),
                if (store.isOwner)
                  row(
                    Icons.storefront_outlined,
                    l10n.storeProfileTitle,
                    () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => StoreProfileView(viewModel: viewModel),
                      ),
                    ),
                  ),
              ]),
              group(l10n.storeGroupPromote, [
                if (onShare case final share? when store.isOwner)
                  row(Icons.share_outlined, l10n.studioShareTitle, share),
                if (onContents case final contents? when store.isOwner)
                  row(
                    Icons.play_circle_outline_rounded,
                    l10n.contentMine,
                    contents,
                  ),
                if (onBroadcast case final broadcast? when store.isOwner)
                  row(Icons.send_outlined, l10n.broadcastEntry, broadcast),
                if (onMembership case final membership? when store.isOwner)
                  row(
                    Icons.workspace_premium_outlined,
                    l10n.membershipVendorTitle,
                    membership,
                  ),
              ]),
              group(l10n.storeGroupOffers, [
                if (onGroupOffers case final groups? when store.can('offers'))
                  row(Icons.diversity_3_outlined, l10n.groupOfferTitle, groups),
                if (onWholesale case final wholesale? when store.can('offers'))
                  row(Icons.warehouse_outlined, l10n.wholesaleTitle, wholesale),
              ]),
              group(l10n.staffGroupTeam, [
                if (onStaff case final staff? when store.isOwner)
                  row(Icons.groups_2_outlined, l10n.staffTitle, staff),
                if (onCouriers case final couriers?)
                  row(
                    Icons.two_wheeler_rounded,
                    l10n.storeCouriersTitle,
                    couriers,
                  ),
                if (viewModel.stores.length > 1)
                  DymMenuRow(
                    icon: Icons.swap_horiz_rounded,
                    label: l10n.staffSwitchStore,
                    value: store.name,
                    onTap: () => _pickStore(context, viewModel),
                  ),
              ]),
              group(null, [
                if (onAccount case final account?)
                  row(
                    Icons.person_outline_rounded,
                    l10n.storeMyAccount,
                    account,
                  ),
              ]),
            ],
          );
        },
      ),
    );
  }

  /// Liste des boutiques ; choisir recharge l'app sur la nouvelle.
  Future<void> _pickStore(BuildContext context, MyStoreViewModel vm) async {
    final l10n = DymLocalizations.of(context);
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final s in vm.stores)
              ListTile(
                leading: Icon(
                  s.active
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                ),
                title: Text(s.name),
                subtitle: Text(staffRoleLabel(l10n, s.role)),
                onTap: () => Navigator.of(sheet).pop(s.id),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    if (await vm.switchStore(picked)) onStoreSwitched?.call();
  }
}

/// Photo prise ou choisie, comme pour un produit.
Future<void> _choosePortrait(
  BuildContext context,
  MyStoreViewModel viewModel,
) async {
  final l10n = DymLocalizations.of(context);
  final source = await showModalBottomSheet<PhotoSource>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            minTileHeight: 56,
            leading: const Icon(Icons.photo_camera_rounded),
            title: Text(l10n.productTakePhoto),
            onTap: () => Navigator.pop(context, PhotoSource.camera),
          ),
          ListTile(
            minTileHeight: 56,
            leading: const Icon(Icons.photo_library_rounded),
            title: Text(l10n.productChoosePhoto),
            onTap: () => Navigator.pop(context, PhotoSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source != null) await viewModel.changePortrait(source);
}
