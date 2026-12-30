import 'dart:math' as math;

import 'package:dym_admin/features/ops/admin_widgets.dart';
import 'package:dym_admin/features/ops_center/ops_center_view.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Montant en unités principales, sans symbole (champ de saisie).
String _major(int minor, Currency? currency) => currency == null
    ? '$minor'
    : (minor / math.pow(10, currency.minorUnits)).toStringAsFixed(
        currency.minorUnits,
      );

/// Réglages du pays : délais, fil des contenus, formules, périmètres.
class OpsSettingsPanel extends StatefulWidget {
  const new({required this.vm, super.key});

  final OpsCenterViewModel vm;

  @override
  State<OpsSettingsPanel> createState() => _OpsSettingsPanelState();
}

class _OpsSettingsPanelState extends State<OpsSettingsPanel> {
  final _thresholds = <String, TextEditingController>{};
  final _weights = <String, TextEditingController>{};
  final _prices = <String, TextEditingController>{};
  final _email = TextEditingController();

  TextEditingController _field(
    Map<String, TextEditingController> map,
    String key,
    String text,
  ) => map.putIfAbsent(key, () => TextEditingController(text: text));

  @override
  void dispose() {
    for (final c in [
      ..._thresholds.values,
      ..._weights.values,
      ..._prices.values,
      _email,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final vm = widget.vm;
    final s = vm.settings;
    if (s == null) return AdminEmpty(l10n.errorGeneric);
    Widget numbers(
      Map<String, TextEditingController> map,
      Map<String, int> values,
      List<String> keys,
      String Function(String) label,
    ) => Wrap(
      spacing: DymTokenSpace.s3,
      runSpacing: DymTokenSpace.s2,
      children: [
        for (final k in keys)
          SizedBox(
            width: 300,
            child: DymTextField(
              label: label(k),
              controller: _field(map, k, '${values[k] ?? 0}'),
              keyboardType: TextInputType.number,
            ),
          ),
      ],
    );
    final currency = vm.currencies[s.currencyCode];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminCard(
          title: l10n.opsThresholds,
          trailing: FilledButton(
            onPressed: () => vm.setThresholds({
              for (final e in _thresholds.entries) e.key: e.value.text,
            }),
            child: Text(l10n.opsSave),
          ),
          // Mêmes réglages du pays : un seul enregistrement (spec 066).
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              numbers(
                _thresholds,
                s.thresholds,
                const ['pending', 'ready', 'transit'],
                (k) => switch (k) {
                  'pending' => l10n.opsThresholdPending,
                  'ready' => l10n.opsThresholdReady,
                  _ => l10n.opsThresholdTransit,
                },
              ),
              const SizedBox(height: DymTokenSpace.s4),
              Text(l10n.opsAutoDispatch, style: context.dym.text.title),
              const SizedBox(height: DymTokenSpace.s2),
              numbers(
                _thresholds,
                s.thresholds,
                const ['auto_refuse', 'relaunch', 'relaunch_max'],
                (k) => switch (k) {
                  'auto_refuse' => l10n.opsAutoRefuse,
                  'relaunch' => l10n.opsRelaunch,
                  _ => l10n.opsRelaunchMax,
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: DymTokenSpace.s3),
        AdminCard(
          title: l10n.opsFeedWeights,
          trailing: FilledButton(
            onPressed: () => vm.setFeedWeights({
              for (final e in _weights.entries) e.key: e.value.text,
            }),
            child: Text(l10n.opsSave),
          ),
          child: numbers(
            _weights,
            s.feedWeights,
            opsFeedWeightKeys,
            (k) => switch (k) {
              'weight_recency' => l10n.opsWeightRecency,
              'weight_engagement' => l10n.opsWeightEngagement,
              'weight_followed' => l10n.opsWeightFollowed,
              'weight_local' => l10n.opsWeightLocal,
              'weight_affinity' => l10n.opsWeightAffinity,
              _ => l10n.opsWeightShoppable,
            },
          ),
        ),
        const SizedBox(height: DymTokenSpace.s3),
        AdminCard(
          title: l10n.opsPlans,
          child: s.plans.isEmpty
              ? AdminEmpty(l10n.membershipNone)
              : Column(
                  children: [
                    for (final p in s.plans)
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: DymTokenSpace.s2,
                        ),
                        child: Wrap(
                          spacing: DymTokenSpace.s3,
                          runSpacing: DymTokenSpace.s2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            SizedBox(
                              width: 200,
                              child: Text(
                                '${p.name.resolve(locale)} · '
                                '${l10n.opsPeriod(p.periodDays)}',
                              ),
                            ),
                            SizedBox(
                              width: 160,
                              child: DymTextField(
                                label: l10n.opsPrice,
                                controller: _field(
                                  _prices,
                                  p.id,
                                  _major(p.priceMinor, currency),
                                ),
                                keyboardType: TextInputType.number,
                              ),
                            ),
                            Switch(
                              value: p.isActive,
                              onChanged: (v) => vm.savePlan(p, active: v),
                            ),
                            TextButton(
                              onPressed: () => vm.savePlan(
                                p,
                                priceText: _prices[p.id]?.text,
                              ),
                              child: Text(l10n.opsSave),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        if (s.canManageScopes) ...[
          const SizedBox(height: DymTokenSpace.s3),
          AdminCard(
            title: l10n.opsScopes,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.opsScopesHint),
                for (final sc in s.scopes)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(sc.email),
                    subtitle: Text(sc.countries.join(', ')),
                    trailing: sc.countries.contains(s.countryCode)
                        ? TextButton(
                            onPressed: () =>
                                vm.setScope(sc.email, s.countryCode, on: false),
                            child: Text(l10n.opsScopeRemove(s.countryCode)),
                          )
                        : null,
                  ),
                Row(
                  children: [
                    Expanded(
                      child: DymTextField(
                        label: l10n.opsScopeEmail,
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                      ),
                    ),
                    const SizedBox(width: DymTokenSpace.s2),
                    FilledButton(
                      onPressed: () =>
                          vm.setScope(_email.text, s.countryCode, on: true),
                      child: Text(l10n.opsScopeAdd(s.countryCode)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
