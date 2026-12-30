import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:dym_vendor/features/credit/credit_service.dart';
import 'package:dym_vendor/features/credit/credit_views.dart';
import 'package:dym_vendor/features/orders/courier_cash_view.dart';
import 'package:dym_vendor/features/till/till_service.dart';
import 'package:dym_vendor/features/till/till_view.dart';
import 'package:flutter/material.dart';

enum _Tab { till, credit, couriers }

/// « Mon argent » : caisse, ardoise et cash des livreurs au même endroit. Un
/// service nul retire son onglet (droits de la personne).
class MoneyView extends StatefulWidget {
  const new({
    required this.onBack,
    super.key,
    this.till,
    this.credit,
    this.couriers,
    this.onQr,
  });

  final VoidCallback onBack;
  final TillService? till;
  final CreditService? credit;
  final CourierCashService? couriers;

  /// Encaisser par QR (spec 046).
  final Future<void> Function()? onQr;

  @override
  State<MoneyView> createState() => _MoneyViewState();
}

class _MoneyViewState extends State<MoneyView> {
  late final List<_Tab> _tabs = [
    if (widget.till != null) _Tab.till,
    if (widget.credit != null) _Tab.credit,
    if (widget.couriers != null) _Tab.couriers,
  ];
  late _Tab? _tab = _tabs.firstOrNull;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final header = _MoneyHeader(
      title: l10n.moneyTitle,
      backLabel: l10n.authBack,
      onBack: widget.onBack,
      tabs: _tabs.length < 2
          ? const []
          : [
              for (final tab in _tabs)
                DymFilterChip(
                  label: switch (tab) {
                    _Tab.till => l10n.moneyTabTill,
                    _Tab.credit => l10n.moneyTabCredit,
                    _Tab.couriers => l10n.moneyTabCouriers,
                  },
                  selected: tab == _tab,
                  onTap: () => setState(() => _tab = tab),
                ),
            ],
    );
    return switch ((_tab, widget.till, widget.credit, widget.couriers)) {
      (_Tab.till, final till?, _, _) => TillView(
        service: till,
        onBack: widget.onBack,
        onQr: widget.onQr,
        header: header,
      ),
      (_Tab.credit, _, final credit?, _) => CreditView(
        service: credit,
        onBack: widget.onBack,
        header: header,
      ),
      (_Tab.couriers, _, _, final couriers?) => CourierCashView(
        service: couriers,
        onBack: widget.onBack,
        header: header,
      ),
      _ => Scaffold(appBar: header),
    };
  }
}

class _MoneyHeader extends StatelessWidget implements PreferredSizeWidget {
  const new({
    required this.title,
    required this.backLabel,
    required this.onBack,
    required this.tabs,
  });

  final String title;
  final String backLabel;
  final VoidCallback onBack;
  final List<Widget> tabs;

  @override
  Size get preferredSize => Size.fromHeight(tabs.isEmpty ? 100 : 156);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: DymPageAppBar(
          title: title,
          backLabel: backLabel,
          onBack: onBack,
        ),
      ),
      if (tabs.isNotEmpty)
        ColoredBox(
          color: context.dym.colors.background,
          child: SizedBox(
            height: 56,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: DymPageMetrics.gutter,
              ),
              child: Row(spacing: DymTokenSpace.s2, children: tabs),
            ),
          ),
        ),
    ],
  );
}
