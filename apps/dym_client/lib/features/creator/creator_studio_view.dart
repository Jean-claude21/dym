import 'dart:async';

import 'package:dym_account/dym_account.dart';
import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/content/share_content.dart';
import 'package:dym_client/features/creator/creator_service.dart';
import 'package:dym_client/features/creator/creator_studio_viewmodel.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// « Créer et partager » : devenir créatrice, publier, ses posts.
class CreatorStudioView extends StackedView<CreatorStudioViewModel> {
  const new({
    required this.service,
    required this.onBack,
    required this.onCompose,
    this.onImportTikTok,
    super.key,
  });

  final CreatorService service;
  final VoidCallback onBack;

  /// Import d'une vidéo TikTok (spec 040) ; `true` si un post est publié.
  final Future<bool> Function()? onImportTikTok;

  /// Nouveau post ; `true` s'il est publié.
  final Future<bool> Function() onCompose;

  @override
  CreatorStudioViewModel viewModelBuilder(BuildContext context) =>
      CreatorStudioViewModel(service: service);

  @override
  void onViewModelReady(CreatorStudioViewModel viewModel) =>
      unawaited(viewModel.load());

  @override
  Widget builder(
    BuildContext context,
    CreatorStudioViewModel vm,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final Widget body;
    if (!vm.ready) {
      body = DiscoveryState(
        failure: vm.isBusy ? null : vm.failure,
        onRetry: vm.load,
      );
    } else if (vm.profile == null) {
      body = _Become(vm: vm);
    } else {
      final profile = vm.profile!;
      body = RefreshIndicator(
        onRefresh: vm.load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            for (final block in [
              _Identity(profile: profile),
              if (vm.commissions case final earnings?) ...[
                const SizedBox(height: 24),
                _Earnings(vm: vm, earnings: earnings),
              ],
              const SizedBox(height: 20),
              DymButton(
                label: l10n.creatorNewPost,
                onPressed: () async {
                  if (await onCompose()) await vm.load();
                },
              ),
              if (onImportTikTok case final importTikTok?) ...[
                const SizedBox(height: 8),
                DymButton(
                  label: l10n.tiktokImportTitle,
                  variant: DymButtonVariant.secondary,
                  loading: vm.savingHandle,
                  onPressed: () => _import(context, vm, importTikTok),
                ),
              ],
              if (vm.problem case final p?)
                CartIssue(label: creatorErrorLabel(l10n, p)),
              const SizedBox(height: 28),
              DymSectionHeader(title: l10n.creatorMyPosts),
              if (vm.posts.isEmpty)
                Text(
                  l10n.creatorNoPost,
                  style: t.body.copyWith(color: c.textSecondary),
                ),
              for (final (i, p) in vm.posts.indexed) ...[
                if (i > 0) Divider(height: 1, color: c.hairline),
                _PostRow(vm: vm, post: p),
              ],
              if (vm.commissions?.items case final items?
                  when items.isNotEmpty) ...[
                const SizedBox(height: 28),
                DymSectionHeader(title: l10n.creatorRecentSales),
                for (final (i, item) in items.take(5).indexed) ...[
                  if (i > 0) Divider(height: 1, color: c.hairline),
                  _SaleRow(vm: vm, item: item),
                ],
              ],
            ])
              DymContentWidth.form(child: block),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            CartHeader(title: l10n.creatorTitle, onBack: onBack),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }

  /// Un compte relié est demandé une fois, au premier import.
  Future<void> _import(
    BuildContext context,
    CreatorStudioViewModel vm,
    Future<bool> Function() importTikTok,
  ) async {
    if (vm.profile?.tiktokHandle == null) {
      final l10n = DymLocalizations.of(context);
      final values = await showDymInputSheet(
        context,
        title: l10n.tiktokHandle,
        action: l10n.tiktokSaveHandle,
        fields: [
          DymSheetField(
            label: l10n.tiktokHandle,
            hint: l10n.tiktokHandleHint,
            capitalization: TextCapitalization.none,
          ),
        ],
      );
      if (values == null) return;
      await vm.saveHandle(values.first);
      if (vm.profile?.tiktokHandle == null) return;
    }
    if (await importTikTok()) await vm.load();
  }
}

/// Qui publie : nom, présentation, compte TikTok relié.
class _Identity extends StatelessWidget {
  const new({required this.profile});

  final CreatorProfile profile;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final small = t.label.copyWith(color: c.textSecondary);
    return Row(
      children: [
        CircleAvatar(
          radius: 28,
          backgroundColor: c.muted,
          child: Text(
            profile.displayName.characters.firstOrNull?.toUpperCase() ?? '',
            style: t.title,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(profile.displayName, style: t.title),
              if (profile.bio case final bio?) Text(bio, style: small),
              if (profile.tiktokHandle case final handle?)
                Text('@$handle', style: small),
            ],
          ),
        ),
      ],
    );
  }
}

/// Ce que les posts ont rapporté : versé en grand, le reste en attente.
class _Earnings extends StatelessWidget {
  const new({required this.vm, required this.earnings});

  final CreatorStudioViewModel vm;
  final CreatorCommissions earnings;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final small = t.label.copyWith(color: c.textSecondary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.creatorEarnings, style: small),
        Text(
          vm.money(earnings.paidMinor),
          style: t.display.copyWith(fontSize: 32),
        ),
        if (earnings.pendingMinor > 0)
          Text(
            l10n.creatorPendingAmount(vm.money(earnings.pendingMinor)),
            style: t.label.copyWith(color: c.brand),
          ),
        if (earnings.items.isEmpty)
          Text(l10n.creatorEarningsEmpty, style: small),
      ],
    );
  }
}

/// Un post : son image, ce qu'il a donné, le partager.
class _PostRow extends StatelessWidget {
  const new({required this.vm, required this.post});

  final CreatorStudioViewModel vm;
  final ContentItem post;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final p = post;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          if (p.isVideo && p.posterUrl == null)
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: c.muted,
                borderRadius: BorderRadius.circular(DymTokenRadius.image),
              ),
              child: Icon(Icons.play_arrow_rounded, color: c.textSecondary),
            )
          else
            ProductThumb(
              size: 64,
              image: switch ((p.isVideo, p.posterUrl, p.mediaKey)) {
                (true, final url?, _) => NetworkImage(url),
                (false, _, final key?) => vm.service.photo(key),
                _ => null,
              },
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (p.caption case final caption?)
                  Text(
                    caption,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.body.copyWith(fontWeight: FontWeight.w600),
                  ),
                Text(
                  l10n.creatorPostStats(
                    p.viewCount,
                    p.clickCount,
                    p.products.length,
                  ),
                  style: t.label.copyWith(color: c.textSecondary),
                ),
                ContentStatsLine(item: p, money: vm.money),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.shareAction,
            onPressed: () => shareContent(context, vm.share, p),
            icon: Icon(Icons.share_outlined, color: c.textPrimary),
          ),
          PopupMenuButton<VoidCallback>(
            icon: Icon(Icons.more_vert_rounded, color: c.textSecondary),
            onSelected: (run) => run(),
            itemBuilder: (_) => [
              if (p.isVideo)
                PopupMenuItem(
                  value: () async {
                    final frame = await showCoverPicker(context, p);
                    if (frame != null) await vm.chooseCover(p, frame);
                  },
                  child: Text(l10n.contentCoverChoose),
                ),
              PopupMenuItem(
                value: () => unawaited(vm.archive(p)),
                child: Text(l10n.creatorArchive),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Une vente venue d'un post, et où en est la commission.
class _SaleRow extends StatelessWidget {
  const new({required this.vm, required this.item});

  final CreatorStudioViewModel vm;
  final CreatorCommission item;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.productName ?? '', style: t.body),
                Text(switch (item.status) {
                  CommissionStatus.paid => l10n.creatorCommissionPaid,
                  CommissionStatus.cancelled => l10n.creatorCommissionCancelled,
                  CommissionStatus.pending => l10n.creatorCommissionPending,
                }, style: t.label.copyWith(color: c.textSecondary)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            vm.money(item.amountMinor),
            style: t.body.copyWith(
              fontWeight: FontWeight.w600,
              color: item.status == CommissionStatus.cancelled
                  ? c.textSecondary
                  : c.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _Become extends StatefulWidget {
  const new({required this.vm});

  final CreatorStudioViewModel vm;

  @override
  State<_Become> createState() => _BecomeState();
}

class _BecomeState extends State<_Become> {
  final _name = TextEditingController();
  final _bio = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final t = context.dym.text;
    final vm = widget.vm;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            children: [
              for (final block in [
                Text(l10n.creatorIntro, style: t.body),
                const SizedBox(height: 20),
                DymTextField(
                  label: l10n.creatorName,
                  hint: l10n.creatorNameHint,
                  controller: _name,
                  maxLength: 40,
                ),
                const SizedBox(height: 16),
                DymTextField(
                  label: l10n.creatorBio,
                  controller: _bio,
                  maxLength: 200,
                  maxLines: 3,
                ),
                if (vm.problem case final p?)
                  CartIssue(label: creatorErrorLabel(l10n, p)),
              ])
                DymContentWidth.form(child: block),
            ],
          ),
        ),
        DymBottomAction(
          label: l10n.creatorBecome,
          loading: vm.acting,
          onPressed: vm.acting ? null : () => vm.become(_name.text, _bio.text),
        ),
      ],
    );
  }
}
