import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_client/features/orders/order_texts.dart';
import 'package:dym_client/features/orders/orders_service.dart';
import 'package:dym_client/features/orders/orders_viewmodels.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

part 'dispute_thread.dart';

String disputeReasonLabel(DymLocalizations l10n, DisputeReason r) =>
    switch (r) {
      DisputeReason.missingItem => l10n.disputeReasonMissingItem,
      DisputeReason.wrongItem => l10n.disputeReasonWrongItem,
      DisputeReason.damaged => l10n.disputeReasonDamaged,
      DisputeReason.quality => l10n.disputeReasonQuality,
      DisputeReason.notDelivered => l10n.disputeReasonNotDelivered,
      _ => l10n.disputeReasonOther,
    };

IconData _reasonIcon(DisputeReason r) => switch (r) {
  DisputeReason.missingItem => Icons.shopping_bag_rounded,
  DisputeReason.wrongItem => Icons.inventory_2_rounded,
  DisputeReason.damaged => Icons.broken_image_rounded,
  DisputeReason.quality => Icons.sentiment_dissatisfied_rounded,
  DisputeReason.notDelivered => Icons.local_shipping_rounded,
  _ => Icons.more_horiz_rounded,
};

// ------------------------------------------------------------------ 49

/// Écran 49 : signaler un problème sur une commande.
class ReportProblemView extends StackedView<ReportProblemViewModel> {
  const new({
    required this.service,
    required this.orderId,
    required this.storeName,
    required this.onBack,
    required this.onSent,
    super.key,
  });

  final OrdersService service;
  final String orderId;
  final String storeName;
  final VoidCallback onBack;
  final void Function(Dispute dispute) onSent;

  @override
  ReportProblemViewModel viewModelBuilder(BuildContext context) =>
      ReportProblemViewModel(
        service: service,
        orderId: orderId,
        onSent: onSent,
      );

  @override
  Widget builder(
    BuildContext context,
    ReportProblemViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final error = switch (vm.failure) {
      ValidationFailure(message: 'dispute_already_open') =>
        l10n.disputeAlreadyOpen,
      ValidationFailure(message: 'dispute_not_allowed') =>
        l10n.disputeNotAllowed,
      NetworkFailure() => l10n.errorOffline,
      null => null,
      _ => l10n.errorGeneric,
    };
    final children = <Widget>[
      Text(l10n.disputeWhatHappened, style: t.title.copyWith(fontSize: 20)),
      const SizedBox(height: DymTokenSpace.s2),
      RadioGroup<DisputeReason>(
        groupValue: vm.reason,
        onChanged: (r) => vm.selectReason(r ?? vm.reason),
        child: Column(
          children: [
            for (final r in const [
              DisputeReason.missingItem,
              DisputeReason.wrongItem,
              DisputeReason.damaged,
              DisputeReason.quality,
              DisputeReason.notDelivered,
              DisputeReason.other,
            ])
              RadioListTile<DisputeReason>(
                value: r,
                activeColor: c.brand,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.trailing,
                secondary: Icon(_reasonIcon(r), color: c.textPrimary),
                title: Text(
                  disputeReasonLabel(l10n, r),
                  style: t.body.copyWith(
                    fontWeight: vm.reason == r ? FontWeight.w600 : null,
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: DymTokenSpace.s3),
      DymTextField(
        label: l10n.disputeTellUs,
        minLines: 3,
        maxLines: 6,
        maxLength: 500,
        textCapitalization: TextCapitalization.sentences,
        onChanged: vm.setDescription,
        status: vm.showErrors && !vm.descriptionValid
            ? DymFieldStatus.error
            : DymFieldStatus.none,
        message: vm.showErrors && !vm.descriptionValid
            ? l10n.disputeDescriptionInvalid
            : null,
      ),
      // Preuve en photo (revue O1) : 3 au plus, privées à la commande.
      if (service.canAttachPhotos) ...[
        Text(
          l10n.disputePhotos,
          style: t.body.copyWith(fontWeight: FontWeight.w600),
        ),
        Text(
          l10n.disputePhotosHint,
          style: t.label.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: DymTokenSpace.s2),
        Wrap(
          spacing: DymTokenSpace.s2,
          runSpacing: DymTokenSpace.s2,
          children: [
            for (final p in vm.photos)
              Stack(
                clipBehavior: Clip.none,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(DymTokenRadius.tile),
                    child: Image.memory(
                      p.bytes,
                      width: 88,
                      height: 88,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => ColoredBox(
                        color: c.muted,
                        child: const SizedBox.square(dimension: 88),
                      ),
                    ),
                  ),
                  Positioned(
                    top: -10,
                    right: -10,
                    child: IconButton.filledTonal(
                      tooltip: l10n.disputePhotoRemove,
                      onPressed: () => vm.removePhoto(p),
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                  ),
                ],
              ),
            if (vm.canAttach || vm.attaching)
              Material(
                color: c.card,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(DymTokenRadius.tile),
                  side: BorderSide(color: c.hairline),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(DymTokenRadius.tile),
                  onTap: vm.attaching
                      ? null
                      : () async {
                          final source = await _pickSource(context);
                          if (source != null) await vm.attach(source);
                        },
                  child: SizedBox.square(
                    dimension: 88,
                    child: vm.attaching
                        ? const Center(
                            child: SizedBox.square(
                              dimension: 24,
                              child: CircularProgressIndicator(strokeWidth: 3),
                            ),
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_a_photo_outlined,
                                color: c.brandDeep,
                              ),
                              const SizedBox(height: 4),
                              Text(l10n.disputePhotoAdd, style: t.label),
                            ],
                          ),
                  ),
                ),
              ),
          ],
        ),
        if (vm.photoFailure != null)
          CartIssue(
            label: vm.photoFailure is NetworkFailure
                ? l10n.errorOffline
                : l10n.errorGeneric,
          ),
        const SizedBox(height: DymTokenSpace.s3),
      ],
      Row(
        children: [
          Icon(Icons.info_rounded, color: c.brand, size: 20),
          const SizedBox(width: DymTokenSpace.s1),
          Expanded(
            child: Text(
              l10n.disputeWhoAnswers,
              style: t.label.copyWith(color: c.textSecondary),
            ),
          ),
        ],
      ),
      if (error != null) CartIssue(label: error),
    ];
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            CartHeader(
              title: l10n.disputeReport,
              subtitle: storeName,
              onBack: onBack,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                children: [
                  for (final w in children) DymContentWidth.form(child: w),
                ],
              ),
            ),
            DymContentWidth.form(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: DymButton(
                  label: l10n.disputeSend,
                  icon: Icons.send_rounded,
                  loading: vm.isBusy,
                  onPressed: vm.isBusy ? null : vm.send,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
