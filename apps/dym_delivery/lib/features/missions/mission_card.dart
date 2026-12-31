import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Une course. Proposée : ce qu'elle rapporte, puis d'où à où. En cours : la
/// prochaine étape en grand avec ses gestes, l'autre étape sur une ligne.
/// Livrée : une ligne.
class MissionCard extends StatelessWidget {
  const new({
    required this.mission,
    required this.money,
    this.action,
    this.secondary,
    this.onCall,
    this.onRoute,
    super.key,
    this.proposed = false,
  });

  final Mission mission;
  final String Function(int minor) money;
  final Widget? action;
  final Widget? secondary;

  /// Pas encore acceptée.
  final bool proposed;

  /// Course acceptée : appeler la boutique ou la cliente (spec 078).
  final ValueChanged<String>? onCall;

  /// Course acceptée : itinéraire vers un lieu (latitude, longitude).
  final void Function(double latitude, double longitude)? onRoute;

  /// La commande est avec le livreur : il va chez la cliente.
  bool get _carrying => mission.next.firstOrNull == 'delivered';

  static String _where(MissionPlace p) => [?p.name, ?p.zoneName].join(' · ');

  @override
  Widget build(BuildContext context) => mission.delivered
      ? _done(context)
      : proposed
      ? _offer(context)
      : _current(context);

  Widget _done(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final quiet = t.label.copyWith(
      color: c.textSecondary,
      fontWeight: FontWeight.w400,
    );
    return Container(
      constraints: const BoxConstraints(minHeight: 68),
      padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s3),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.hairline)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    ?mission.store.name,
                    _where(mission.customer),
                  ].where((e) => e.isNotEmpty).join(' → '),
                  style: t.body.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(missionStatusLabel(l10n, mission.status), style: quiet),
              ],
            ),
          ),
          const SizedBox(width: DymTokenSpace.s3),
          Text(
            money(mission.deliveryFeeMinor),
            style: t.body.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _offer(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s4),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            money(mission.deliveryFeeMinor),
            style: t.display.copyWith(fontSize: 28),
          ),
          const SizedBox(height: DymTokenSpace.s2),
          _Fact(
            icon: Icons.storefront_outlined,
            text: _where(mission.store),
            strong: true,
          ),
          _Fact(
            icon: Icons.home_outlined,
            text: _where(mission.customer),
            strong: true,
          ),
          ..._facts(context),
          if (action case final a?) ...[
            const SizedBox(height: DymTokenSpace.s3),
            a,
          ],
        ],
      ),
    );
  }

  Widget _current(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final here = _carrying ? mission.customer : mission.store;
    final other = _carrying ? mission.store : mission.customer;
    return Container(
      margin: const EdgeInsets.only(bottom: DymTokenSpace.s3),
      padding: const EdgeInsets.all(DymTokenSpace.s4),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(DymTokenRadius.card),
        border: Border.all(color: c.lineStrong),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            missionStatusLabel(l10n, mission.status),
            style: t.label.copyWith(color: c.brandDeep),
          ),
          const SizedBox(height: DymTokenSpace.s3),
          Text(
            _carrying ? l10n.missionDropoff : l10n.missionPickup,
            style: t.body.copyWith(color: c.textSecondary),
          ),
          Text(_where(here), style: t.display.copyWith(fontSize: 24)),
          if (here.recipientName case final name?)
            Text(
              l10n.deliveryRecipient(name),
              style: t.body.copyWith(fontWeight: FontWeight.w600),
            ),
          if (here.landmark case final landmark?) Text(landmark, style: t.body),
          if (onCall == null && here.phone != null)
            SelectableText(here.phone!, style: t.body),
          if ((onCall != null && here.phone != null) ||
              (onRoute != null &&
                  here.latitude != null &&
                  here.longitude != null)) ...[
            const SizedBox(height: DymTokenSpace.s3),
            Row(
              spacing: DymTokenSpace.s2,
              children: [
                if ((onRoute, here.latitude, here.longitude) case (
                  final route?,
                  final lat?,
                  final lng?,
                ))
                  Expanded(
                    child: DymButton(
                      label: l10n.missionRoute,
                      icon: Icons.directions_outlined,
                      variant: DymButtonVariant.secondary,
                      onPressed: () => route(lat, lng),
                    ),
                  ),
                if ((onCall, here.phone) case (final call?, final phone?))
                  Expanded(
                    child: DymButton(
                      label: l10n.missionCall,
                      icon: Icons.phone_outlined,
                      variant: DymButtonVariant.secondary,
                      onPressed: () => call(phone),
                    ),
                  ),
              ],
            ),
          ],
          ..._facts(context),
          if (action case final a?) ...[
            const SizedBox(height: DymTokenSpace.s4),
            a,
          ],
          const SizedBox(height: DymTokenSpace.s4),
          Divider(height: 1, color: c.hairline),
          // L'autre étape : sue, sans prendre la place.
          Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: DymTokenSpace.s3,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _carrying ? l10n.missionPickedUpAt : l10n.missionThen,
                        style: t.label.copyWith(
                          color: c.textSecondary,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      Text(_where(other), style: t.body),
                    ],
                  ),
                ),
              ),
              if ((onCall, other.phone) case (final call?, final phone?))
                IconButton(
                  tooltip: '${l10n.missionCall} ${other.name ?? ''}'.trim(),
                  onPressed: () => call(phone),
                  icon: Icon(Icons.phone_outlined, color: c.textPrimary),
                ),
            ],
          ),
          Divider(height: 1, color: c.hairline),
          const SizedBox(height: DymTokenSpace.s3),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.missionFeeLabel,
                  style: t.body.copyWith(color: c.textSecondary),
                ),
              ),
              Text(
                money(mission.deliveryFeeMinor),
                style: t.body.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          ?secondary,
        ],
      ),
    );
  }

  /// Ce qui change la façon de livrer : articles, cash, créneau, consignes.
  List<Widget> _facts(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return [
      const SizedBox(height: DymTokenSpace.s2),
      _Fact(
        icon: Icons.shopping_bag_outlined,
        text: l10n.missionItems(mission.itemCount),
      ),
      if (mission.cashToCollectMinor > 0)
        _Fact(
          icon: Icons.payments_outlined,
          text: l10n.missionCashToCollect(money(mission.cashToCollectMinor)),
          strong: true,
        ),
      if (mission.scheduledStart case final start?)
        _Fact(
          icon: Icons.event_outlined,
          text: l10n.missionSlot(
            missionSlotLabel(context, start, mission.scheduledEnd),
          ),
        ),
      if (mission.runSize > 1)
        _Fact(
          icon: Icons.alt_route_rounded,
          text: l10n.missionRun(mission.runSize),
        ),
      for (final h in mission.storage)
        _Fact(icon: storageIcon(h), text: storageLabel(l10n, h)),
    ];
  }
}

/// Une information : icône et texte, sans fond.
class _Fact extends StatelessWidget {
  const new({required this.icon, required this.text, this.strong = false});

  final IconData icon;
  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return Padding(
      padding: const EdgeInsets.only(top: DymTokenSpace.s2),
      child: Row(
        children: [
          Icon(icon, size: 20, color: c.textSecondary),
          const SizedBox(width: DymTokenSpace.s3),
          Expanded(
            child: Text(
              text,
              style: context.dym.text.body.copyWith(
                fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

IconData storageIcon(StorageHint s) => switch (s) {
  StorageHint.ambient => Icons.wb_sunny_rounded,
  StorageHint.cool => Icons.ac_unit_rounded,
  StorageHint.frozen => Icons.severe_cold_rounded,
  StorageHint.fragile => Icons.egg_rounded,
};

String storageLabel(DymLocalizations l10n, StorageHint s) => switch (s) {
  StorageHint.ambient => l10n.storageAmbient,
  StorageHint.cool => l10n.storageCool,
  StorageHint.frozen => l10n.storageFrozen,
  StorageHint.fragile => l10n.storageFragile,
};

String missionStatusLabel(DymLocalizations l10n, String status) =>
    switch (status) {
      'accepted' || 'preparing' => l10n.missionPreparing,
      'ready' => l10n.missionReady,
      'out_for_delivery' => l10n.missionOnTheWay,
      'delivered' => l10n.missionDelivered,
      _ => l10n.missionPreparing,
    };

/// Créneau lisible : « 12 nov., 08:00–10:00 », dans l'heure de l'appareil.
String missionSlotLabel(BuildContext context, DateTime start, DateTime? end) {
  final m = MaterialLocalizations.of(context);
  String time(DateTime at) => m.formatTimeOfDay(
    TimeOfDay.fromDateTime(at.toLocal()),
    alwaysUse24HourFormat: true,
  );
  return [
    m.formatShortMonthDay(start.toLocal()),
    [time(start), if (end != null) time(end)].join('–'),
  ].join(', ');
}
