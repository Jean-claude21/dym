part of 'store_steps.dart';

// ---------------------------------------------------------- 7. horaires

class _HoursStep extends StatelessWidget {
  const new({required this.vm});

  final StoreOnboardingViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final invalid = vm.hours.any((h) => !h.isValid);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...[
          for (final day in vm.hours) ...[
            if (day.weekday > 1)
              Divider(
                height: DymTokenSpace.s3,
                color: c.textSecondary.withValues(alpha: 0.12),
              ),
            _DayRow(vm: vm, day: day),
          ],
        ],
        if (invalid) ...[
          const SizedBox(height: DymTokenSpace.s3),
          Semantics(
            liveRegion: true,
            child: Row(
              children: [
                Icon(Icons.error_rounded, color: c.pimentStrong),
                const SizedBox(width: DymTokenSpace.s2),
                Expanded(
                  child: Text(
                    l10n.storeHoursInvalid,
                    style: context.dym.text.label.copyWith(
                      color: c.pimentStrong,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: DymTokenSpace.s2),
        Center(
          child: TextButton(
            onPressed: vm.applyFirstDayToAll,
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            child: Text(
              l10n.storeHoursSameEveryDay,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ],
    );
  }
}

class _DayRow extends StatelessWidget {
  const new({required this.vm, required this.day});

  final StoreOnboardingViewModel vm;
  final DayHours day;

  Future<void> _pick(BuildContext context, {required bool opens}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: parseTime(opens ? day.opensAt : day.closesAt),
    );
    if (picked == null) return;
    final value = formatTime(picked);
    opens
        ? vm.setOpensAt(day.weekday, value)
        : vm.setClosesAt(day.weekday, value);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final name = weekdayName(l10n, day.weekday);
    final times = day.open
        ? Wrap(
            spacing: DymTokenSpace.s2,
            runSpacing: DymTokenSpace.s2,
            children: [
              _TimeButton(
                label: l10n.storeHoursOpens,
                value: displayTime(context, day.opensAt),
                error: !day.isValid,
                onTap: () => _pick(context, opens: true),
              ),
              _TimeButton(
                label: l10n.storeHoursCloses,
                value: displayTime(context, day.closesAt),
                error: !day.isValid,
                onTap: () => _pick(context, opens: false),
              ),
            ],
          )
        // Même largeur que les heures : les interrupteurs restent alignés.
        : ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 2 * 88 + 8),
            child: Text(
              l10n.storeHoursClosed,
              style: t.body.copyWith(color: c.textSecondary),
            ),
          );
    final toggle = Semantics(
      label: name,
      child: Switch(
        value: day.open,
        activeTrackColor: c.brand,
        onChanged: (open) => vm.setDayOpen(day.weekday, open: open),
      ),
    );
    final title = Text(
      name,
      style: t.body.copyWith(fontWeight: FontWeight.w600),
    );
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        // Ligne unique si la place suffit, sinon heures sous le jour.
        // Jour (~90) + interrupteur (60) + heures (2 × 88 + 8) + marges.
        if (box.maxWidth / scale >= 344) {
          return Row(
            children: [
              Expanded(child: title),
              toggle,
              const SizedBox(width: DymTokenSpace.s3),
              times,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: title),
                toggle,
              ],
            ),
            times,
          ],
        );
      },
    );
  }
}

class _TimeButton extends StatelessWidget {
  const new({
    required this.label,
    required this.value,
    required this.error,
    required this.onTap,
  });

  final String label;
  final String value;
  final bool error;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return Semantics(
      button: true,
      label: '$label $value',
      excludeSemantics: true,
      child: Material(
        color: error ? c.tintPimentClair : c.muted,
        borderRadius: BorderRadius.circular(DymTokenRadius.button),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(DymTokenRadius.button),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 88),
            child: Center(
              widthFactor: 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: DymTokenSpace.s3,
                ),
                child: Text(
                  value,
                  style: context.dym.text.body.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: error ? c.pimentStrong : c.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
