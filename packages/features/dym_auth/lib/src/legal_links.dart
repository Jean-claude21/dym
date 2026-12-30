import 'dart:async';

import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Pages légales publiques servies par les Functions (`/legal/...`).
enum LegalPage { terms, privacy, notice }

/// Ouvre une page légale dans la langue affichée.
Future<void> openLegalPage(
  BuildContext context,
  Uri base,
  LegalPage page, {
  ExternalPageOpener opener = const PluginExternalPageOpener(),
}) async {
  final root = base.toString().replaceAll(RegExp(r'/$'), '');
  final lang = Localizations.localeOf(context).languageCode;
  await opener.open(Uri.parse('$root/legal/${page.name}?lang=$lang'));
}

/// « Conditions d'utilisation · Confidentialité », chacune à un geste.
class LegalLinks extends StatelessWidget {
  const new({
    required this.base,
    super.key,
    this.alignment = WrapAlignment.center,
  });

  final Uri base;
  final WrapAlignment alignment;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    Widget link(String label, LegalPage page) => TextButton(
      onPressed: () => unawaited(openLegalPage(context, base, page)),
      style: TextButton.styleFrom(
        minimumSize: const Size(48, DymTokenSize.touchMin),
        padding: EdgeInsets.zero,
        foregroundColor: c.textSecondary,
        textStyle: context.dym.text.label.copyWith(
          fontSize: 13,
          decoration: TextDecoration.underline,
        ),
      ),
      child: Text(label),
    );
    return Wrap(
      alignment: alignment,
      spacing: 20,
      children: [
        link(l10n.legalTerms, LegalPage.terms),
        link(l10n.legalPrivacy, LegalPage.privacy),
      ],
    );
  }
}
