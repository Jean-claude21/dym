import 'package:dym_client/features/wallet/wallet_viewmodel.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Une poche : son nom, ce qu'elle contient, son objectif.
class PocketRow extends StatelessWidget {
  const new({
    required this.pocket,
    required this.vm,
    required this.onArchive,
    super.key,
  });

  final WalletPocket pocket;
  final WalletViewModel vm;
  final VoidCallback? onArchive;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final progress = pocket.progress;
    final goal = vm.money(pocket.goalMinor)?.format();
    final balance = vm.money(pocket.balanceMinor)?.format() ?? '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s2),
      child: Row(
        children: [
          Icon(Icons.savings_outlined, size: 22, color: c.textSecondary),
          const SizedBox(width: DymTokenSpace.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pocket.name,
                  style: t.body.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  goal == null ? balance : '$balance / $goal',
                  style: t.label.copyWith(color: c.textSecondary),
                ),
                if (progress != null) ...[
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: // Jauge déjà dite en texte.
                    ExcludeSemantics(
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        color: c.brand,
                        backgroundColor: c.muted,
                      ),
                    ),
                  ),
                ],
                if (pocket.roundUpMinor != null)
                  Text(
                    l10n.walletPocketRoundUp(
                      vm.money(pocket.roundUpMinor)?.format() ?? '',
                    ),
                    style: t.label.copyWith(
                      color: c.textSecondary,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
              ],
            ),
          ),
          PopupMenuButton<void>(
            tooltip: l10n.walletPocketArchive,
            icon: Icon(Icons.more_vert_rounded, color: c.textSecondary),
            itemBuilder: (_) => [
              PopupMenuItem<void>(
                onTap: onArchive,
                child: Text(l10n.walletPocketArchive),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Un mouvement du wallet.
class MovementRow extends StatelessWidget {
  const new({required this.movement, required this.vm, super.key});

  final WalletMovement movement;
  final WalletViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final pocketName = vm.wallet?.pockets
        .where((p) => p.id == movement.pocketId)
        .firstOrNull
        ?.name;
    final (icon, label) = switch (movement.kind) {
      WalletMovementKind.walletTopup => (
        Icons.add_card_rounded,
        l10n.walletKindTopup,
      ),
      WalletMovementKind.walletTransfer => (
        Icons.swap_horiz_rounded,
        switch (pocketName) {
          final name? when movement.amountMinor < 0 => l10n.walletToPocket(
            name,
          ),
          final name? => l10n.walletFromPocket(name),
          null => l10n.walletKindTransfer,
        },
      ),
      WalletMovementKind.paymentReceived => (
        Icons.shopping_basket_rounded,
        l10n.walletKindPayment,
      ),
      WalletMovementKind.refundPaid => (
        Icons.undo_rounded,
        l10n.walletKindRefund,
      ),
      WalletMovementKind.cashback => (
        Icons.redeem_rounded,
        l10n.walletKindCashback,
      ),
      WalletMovementKind.spaceContribution => (
        Icons.groups_rounded,
        l10n.walletKindSpaceContribution,
      ),
      WalletMovementKind.spacePayout => (
        Icons.groups_rounded,
        l10n.walletKindSpacePayout,
      ),
      WalletMovementKind.affiliateCommission => (
        Icons.volunteer_activism_rounded,
        l10n.walletKindAffiliate,
      ),
      WalletMovementKind.courierFee => (
        Icons.two_wheeler_rounded,
        l10n.walletKindCourierFee,
      ),
      WalletMovementKind.cashTopup => (
        Icons.payments_rounded,
        l10n.walletKindCashTopup,
      ),
      WalletMovementKind.walletWithdrawal => (
        Icons.account_balance_rounded,
        l10n.walletKindWithdrawal,
      ),
      WalletMovementKind.membership => (
        Icons.workspace_premium_rounded,
        l10n.walletKindMembership,
      ),
      WalletMovementKind.memberBenefit => (
        Icons.workspace_premium_rounded,
        l10n.walletKindMemberBenefit,
      ),
      WalletMovementKind.qrPayment => (
        Icons.qr_code_2_rounded,
        l10n.walletKindQrPayment,
      ),
      WalletMovementKind.p2pSent => (
        Icons.north_east_rounded,
        switch (movement.counterpart) {
          final name? when name.isNotEmpty => l10n.walletKindP2pSent(name),
          _ => l10n.walletKindP2pAnonymous,
        },
      ),
      WalletMovementKind.p2pReceived => (
        Icons.south_west_rounded,
        switch (movement.counterpart) {
          final name? when name.isNotEmpty => l10n.walletKindP2pReceived(name),
          _ => l10n.walletKindP2pAnonymous,
        },
      ),
      WalletMovementKind.unknown => (
        Icons.sync_alt_rounded,
        l10n.walletKindOther,
      ),
    };
    final positive = movement.amountMinor > 0;
    final amount = vm.money(movement.amountMinor.abs())?.format() ?? '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s2),
      child: Row(
        children: [
          Icon(icon, size: 22, color: c.textSecondary),
          const SizedBox(width: DymTokenSpace.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: t.body),
                Text(
                  MaterialLocalizations.of(context)
                      .formatShortDate(movement.occurredAt.toLocal()),
                  style: t.label.copyWith(
                    color: c.textSecondary,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${positive ? '+' : '−'} $amount',
            style: t.body.copyWith(
              fontWeight: FontWeight.w600,
              color: positive ? c.brand : c.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
