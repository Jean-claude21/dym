import 'package:dym_client/features/shopping/shopping_viewmodels.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:flutter/material.dart';

String shoppingErrorLabel(DymLocalizations l10n, ShoppingError error) =>
    switch (error) {
      ShoppingError.name => l10n.shoppingErrorName,
      ShoppingError.items => l10n.shoppingErrorItems,
      ShoppingError.tooMany => l10n.shoppingErrorTooMany,
      ShoppingError.offline => l10n.errorOffline,
      ShoppingError.generic => l10n.errorGeneric,
    };

String shoppingPeriodLabel(DymLocalizations l10n, ShoppingPeriod? period) =>
    switch (period) {
      null => l10n.shoppingNoRepeat,
      ShoppingPeriod.weekly => l10n.shoppingEvery7,
      ShoppingPeriod.biweekly => l10n.shoppingEvery14,
      ShoppingPeriod.monthly => l10n.shoppingEvery30,
    };

String shoppingDate(BuildContext context, DateTime d) =>
    MaterialLocalizations.of(context).formatMediumDate(d);
