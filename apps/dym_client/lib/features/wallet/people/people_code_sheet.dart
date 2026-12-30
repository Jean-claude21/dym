import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Code de la personne : tapé, ou lu sur son QR ; nul : fermé.
Future<String?> askPersonCode(BuildContext context) async {
  final result = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: DymTokenLayout.formMax),
    builder: (_) => const _CodeSheet(),
  );
  return result == null || result.isEmpty ? null : result;
}

class _CodeSheet extends StatefulWidget {
  const new();

  @override
  State<_CodeSheet> createState() => _CodeSheetState();
}

class _CodeSheetState extends State<_CodeSheet> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final l10n = DymLocalizations.of(context);
    final scanned = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (route) => Scaffold(
          appBar: AppBar(title: Text(l10n.peopleScan)),
          body: QrScanView(
            onCode: (raw) => Navigator.of(route).pop(raw),
            fallback: Center(child: Text(l10n.peopleCodeLabel)),
          ),
        ),
      ),
    );
    if (scanned != null && mounted) Navigator.pop(context, scanned);
  }

  void _done() {
    final code = _code.text.trim();
    if (code.isNotEmpty) Navigator.pop(context, code);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.peopleCodeTitle, style: context.dym.text.title),
            const SizedBox(height: 16),
            DymButton(
              label: l10n.peopleScan,
              icon: Icons.qr_code_scanner_rounded,
              variant: DymButtonVariant.secondary,
              onPressed: _scan,
            ),
            const SizedBox(height: 16),
            DymTextField(
              label: l10n.peopleCodeLabel,
              controller: _code,
              textCapitalization: TextCapitalization.characters,
              onSubmitted: (_) => _done(),
            ),
            const SizedBox(height: 16),
            DymButton(label: l10n.peopleContinue, onPressed: _done),
          ],
        ),
      ),
    );
  }
}
