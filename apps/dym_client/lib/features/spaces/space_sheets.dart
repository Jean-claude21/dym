import 'package:dym_client/features/spaces/spaces_service.dart';
import 'package:dym_client/features/spaces/spaces_viewmodels.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

String spaceErrorLabel(DymLocalizations l10n, SpaceError error) =>
    switch (error) {
      SpaceError.name => l10n.spaceErrorName,
      SpaceError.budget => l10n.spaceErrorBudget,
      SpaceError.unknownCode => l10n.spaceErrorUnknownCode,
      SpaceError.otherCountry => l10n.spaceErrorOtherCountry,
      SpaceError.full => l10n.spaceErrorFull,
      SpaceError.tooMany => l10n.spaceErrorTooMany,
      SpaceError.cartEmpty => l10n.spaceErrorCartEmpty,
      SpaceError.budgetExceeded => l10n.spaceErrorBudgetExceeded,
      SpaceError.notPayer => l10n.spaceErrorNotPayer,
      SpaceError.pocketInsufficient => l10n.spaceErrorPocketInsufficient,
      SpaceError.walletInsufficient => l10n.walletErrorInsufficient,
      SpaceError.spaceBalance => l10n.spaceErrorSpaceBalance,
      SpaceError.amount => l10n.walletErrorAmount,
      SpaceError.offline => l10n.errorOffline,
      SpaceError.generic => l10n.errorGeneric,
    };

String spaceRoleLabel(DymLocalizations l10n, SpaceRole role) => switch (role) {
  SpaceRole.payer => l10n.spaceRolePayer,
  SpaceRole.member => l10n.spaceRoleMember,
};

/// Code reçu d'un proche ; nul : fermé.
Future<String?> askSpaceCode(BuildContext context) async {
  final l10n = DymLocalizations.of(context);
  final values = await showDymInputSheet(
    context,
    title: l10n.spaceJoinWithCode,
    action: l10n.spaceJoinAction,
    fields: [
      DymSheetField(
        label: l10n.spaceCodeHint,
        capitalization: TextCapitalization.characters,
      ),
    ],
  );
  return values?.first;
}

/// Nom et budget d'un nouvel espace ; nul : fermé.
Future<(String, String)?> askNewSpace(BuildContext context) async {
  final l10n = DymLocalizations.of(context);
  final values = await showDymInputSheet(
    context,
    title: l10n.spaceCreate,
    action: l10n.spaceCreateAction,
    fields: [
      DymSheetField(
        label: l10n.spaceName,
        hint: l10n.spaceNameHint,
        maxLength: Space.maxNameLength,
      ),
      DymSheetField(
        label: l10n.spaceBudget,
        hint: l10n.spaceBudgetHint,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      ),
    ],
  );
  return values == null ? null : (values[0], values[1]);
}

/// « Envoyer à un espace » depuis le panier : choix de l'espace, puis
/// message ; renvoie l'espace choisi si l'envoi a réussi.
Future<String?> sendCartToSpace(
  BuildContext context,
  SpacesService service,
) async {
  final l10n = DymLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final spaces = (await service.spaces()).valueOrNull ?? const [];
  if (!context.mounted) return null;
  // Choix : un espace existant, ou en créer / rejoindre un sans quitter le
  // panier (le panier y est envoyé ensuite).
  final pick = await showModalBottomSheet<Object>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(l10n.spaceSendCartTitle, style: sheet.dym.text.title),
          ),
          if (spaces.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                l10n.spacesEmpty,
                style: sheet.dym.text.body.copyWith(
                  color: sheet.dym.colors.textSecondary,
                ),
              ),
            ),
          for (final s in spaces)
            ListTile(
              minTileHeight: 56,
              leading: const Icon(Icons.groups_rounded),
              title: Text(s.name),
              onTap: () => Navigator.of(sheet).pop(s),
            ),
          ListTile(
            minTileHeight: 56,
            leading: const Icon(Icons.add_rounded),
            title: Text(l10n.spaceCreate),
            onTap: () => Navigator.of(sheet).pop(_SpacePick.create),
          ),
          ListTile(
            minTileHeight: 56,
            leading: const Icon(Icons.group_add_rounded),
            title: Text(l10n.spaceJoin),
            onTap: () => Navigator.of(sheet).pop(_SpacePick.join),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted || pick == null) return null;
  final ({String id, String name})? chosen;
  switch (pick) {
    case SpaceSummary(:final id, :final name):
      chosen = (id: id, name: name);
    case _SpacePick.create || _SpacePick.join:
      final create = pick == _SpacePick.create;
      final Result<Space> made;
      if (create) {
        final values = await askNewSpace(context);
        if (values == null) return null;
        // Le budget se lit dans la devise du pays, comme sur « Mes espaces ».
        final config = (await service.countryConfig()).valueOrNull;
        final budget = amountFromText(config, values.$2);
        if (values.$2.trim().isNotEmpty && budget == null) {
          messenger?.showSnackBar(
            SnackBar(content: Text(l10n.spaceErrorBudget)),
          );
          return null;
        }
        made = await service.create(
          values.$1.trim(),
          monthlyBudgetMinor: budget,
        );
      } else {
        final code = await askSpaceCode(context);
        if (code == null) return null;
        made = await service.join(code.trim());
      }
      switch (made) {
        case Ok(:final value):
          chosen = (id: value.id, name: value.name);
        case Err(:final failure):
          messenger?.showSnackBar(
            SnackBar(
              content: Text(spaceErrorLabel(l10n, spaceErrorOf(failure))),
            ),
          );
          return null;
      }
    default:
      return null;
  }
  final result = await service.sendCart(chosen.id);
  messenger?.showSnackBar(
    SnackBar(
      content: Text(switch (result) {
        Ok() => l10n.spaceCartSent(chosen.name),
        Err(:final failure) => spaceErrorLabel(l10n, spaceErrorOf(failure)),
      }),
    ),
  );
  return result.isOk ? chosen.id : null;
}

/// Choix du panneau « Envoyer à un espace » autre qu'un espace existant.
enum _SpacePick { create, join }
