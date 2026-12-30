import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/spaces/space_sheets.dart';
import 'package:dym_client/features/spaces/spaces_viewmodels.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Ce qu'il reste à dépenser ce mois.
class SpaceBudget extends StatelessWidget {
  const new({required this.vm, required this.space, super.key});

  final SpaceViewModel vm;
  final Space space;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final budget = space.monthlyBudgetMinor!;
    final color = space.overBudget ? c.pimentStrong : c.brand;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.spaceBudgetLeft(
            vm.money(space.remainingMinor) ?? '',
            vm.money(budget) ?? '',
          ),
          style: t.body.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        // Jauge déjà dite en texte.
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: (space.spentMonthMinor / budget).clamp(0.0, 1.0),
              minHeight: 4,
              color: color,
              backgroundColor: c.hairline,
            ),
          ),
        ),
        if (space.overBudget)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              l10n.spaceErrorBudgetExceeded,
              style: t.label.copyWith(color: c.pimentStrong),
            ),
          ),
      ],
    );
  }
}

/// Poche commune : ce qu'elle contient, y verser.
class SpacePocketRow extends StatelessWidget {
  const new({required this.vm, required this.space, super.key});

  final SpaceViewModel vm;
  final Space space;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.spacePocket,
                  style: t.label.copyWith(color: c.textSecondary),
                ),
                Text(vm.money(space.pocketBalanceMinor) ?? '', style: t.title),
              ],
            ),
          ),
          DymButton(
            label: l10n.spaceContribute,
            variant: DymButtonVariant.secondary,
            expanded: false,
            compact: true,
            onPressed: vm.acting
                ? null
                : () async {
                    final values = await showDymInputSheet(
                      context,
                      title: l10n.spaceContributeTitle,
                      action: l10n.spaceContribute,
                      fields: [
                        DymSheetField(
                          label: l10n.walletAmount,
                          hint: l10n.spaceBudgetHint,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                      ],
                    );
                    if (values != null) await vm.contribute(values.first);
                  },
          ),
        ],
      ),
    );
  }
}

/// Code d'invitation, à copier.
class SpaceCodeRow extends StatelessWidget {
  const new({required this.code, super.key});

  final String code;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: c.muted,
            child: Icon(
              Icons.person_add_alt_rounded,
              color: c.textPrimary,
              size: 20,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.spaceInvite, style: t.body),
                SelectableText(
                  code,
                  style: t.label.copyWith(
                    letterSpacing: 2,
                    color: c.brand,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.spaceCopyCode,
            onPressed: () async {
              final messenger = ScaffoldMessenger.maybeOf(context);
              await Clipboard.setData(ClipboardData(text: code));
              messenger?.showSnackBar(
                SnackBar(content: Text(l10n.spaceCodeCopied)),
              );
            },
            icon: Icon(Icons.copy_rounded, color: c.textPrimary),
          ),
        ],
      ),
    );
  }
}

/// Un membre : ce qu'il fait, ce qu'il a versé.
class SpaceMemberRow extends StatelessWidget {
  const new({
    required this.vm,
    required this.space,
    required this.member,
    super.key,
  });

  final SpaceViewModel vm;
  final Space space;
  final SpaceMember member;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final manage = space.isOwner && !member.isOwner;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      minTileHeight: 56,
      leading: CircleAvatar(
        backgroundColor: c.muted,
        child: Text(
          member.firstName.characters.first.toUpperCase(),
          style: t.title,
        ),
      ),
      title: Text(
        member.isMe ? l10n.spaceMe(member.firstName) : member.firstName,
        style: t.body,
      ),
      subtitle: Text(
        [
          if (member.isOwner)
            l10n.spaceOwner
          else
            spaceRoleLabel(l10n, member.role),
          if (member.contributedMonthMinor > 0)
            l10n.spaceContributedMonth(
              vm.money(member.contributedMonthMinor) ?? '',
            ),
        ].join(' · '),
        style: t.label.copyWith(color: c.textSecondary),
      ),
      trailing: manage
          ? PopupMenuButton<String>(
              tooltip: l10n.spaceManage(member.firstName),
              onSelected: (action) async {
                switch (action) {
                  case 'payer':
                    await vm.setRole(member, SpaceRole.payer);
                  case 'member':
                    await vm.setRole(member, SpaceRole.member);
                  case 'remove':
                    await vm.remove(member);
                }
              },
              itemBuilder: (_) => [
                if (member.role == SpaceRole.member)
                  PopupMenuItem(
                    value: 'payer',
                    child: Text(l10n.spaceMakePayer),
                  )
                else
                  PopupMenuItem(
                    value: 'member',
                    child: Text(l10n.spaceMakeMember),
                  ),
                PopupMenuItem(
                  value: 'remove',
                  child: Text(l10n.spaceRemoveMember),
                ),
              ],
            )
          : null,
    );
  }
}

/// Un article du panier commun et qui l'a mis.
class SpaceItemRow extends StatelessWidget {
  const new({required this.vm, required this.item, super.key});

  final SpaceViewModel vm;
  final SpaceItem item;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          ProductThumb(
            image: switch (item.photoKey) {
              final key? => vm.service.photo(key),
              null => null,
            },
            size: 52,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: t.body.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  [
                    ?vm.money(item.unitPriceMinor * item.quantity),
                    if (item.addedBy case final who?) l10n.spaceAddedBy(who),
                    if (!item.available) l10n.spaceUnavailable,
                  ].join(' · '),
                  style: t.label.copyWith(
                    color: item.available ? c.textSecondary : c.pimentStrong,
                  ),
                ),
              ],
            ),
          ),
          DymQuantityStepper(
            quantity: item.quantity,
            dense: true,
            decreaseLabel: l10n.shoppingLess(item.name),
            increaseLabel: l10n.shoppingMoreQty(item.name),
            onChanged: vm.acting ? (_) {} : (q) => vm.setQuantity(item, q),
          ),
        ],
      ),
    );
  }
}
