import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:dym_vendor/features/catalog/editor/product_editor_viewmodel.dart';
import 'package:dym_vendor/features/store/widgets/store_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Prix, unité, stock et variantes.
class EditorPrice extends StatelessWidget {
  const new({required this.viewModel, super.key});

  final ProductEditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final vm = viewModel;
    final currency = vm.currency;
    final digits = currency?.minorUnits ?? 0;
    final amountFormat = FilteringTextInputFormatter.allow(
      RegExp(digits == 0 ? r'[\d\s]' : r'[\d\s.,]'),
    );
    final showPriceError = vm.priceText.isNotEmpty && !vm.priceValid;
    final units = vm.config?.units ?? const <MarketUnit>[];
    final several = vm.variants.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StoreSection(
          divided: false,
          children: [
            _AmountField(
              label: l10n.productPriceLabel,
              initialValue: vm.priceText,
              suffix: currency?.symbol,
              formatter: amountFormat,
              decimal: digits > 0,
              onChanged: vm.setPrice,
              error: showPriceError ? l10n.productPriceInvalid : null,
            ),
            if (units.isNotEmpty) ...[
              const SizedBox(height: DymTokenSpace.s3),
              Wrap(
                runSpacing: DymTokenSpace.s2,
                spacing: DymTokenSpace.s2,
                children: [
                  for (final unit in units)
                    DymFilterChip(
                      label: unit.label.resolve(locale),
                      selected: vm.unitId == unit.id,
                      onTap: () => vm.selectUnit(unit.id),
                    ),
                ],
              ),
            ],
          ],
        ),
        StoreSection(
          title: several ? l10n.productVariantsTitle : null,
          children: [
            DymSwitchTile(
              title: l10n.productTrackStock,
              subtitle: vm.trackStock ? null : l10n.productTrackStockHint,
              value: vm.trackStock,
              onChanged: (value) => vm.setTrackStock(value: value),
            ),
            for (final variant in vm.variants) ...[
              const SizedBox(height: DymTokenSpace.s3),
              _VariantRow(
                key: ValueKey(variant.id),
                viewModel: vm,
                variant: variant,
                editable: several || variant.label.isNotEmpty,
                amountFormat: amountFormat,
                decimal: digits > 0,
                suffix: currency?.symbol,
              ),
            ],
            if (several && !vm.variantLabelsValid) ...[
              const SizedBox(height: DymTokenSpace.s2),
              Text(
                l10n.productVariantLabelsRequired,
                style: t.label.copyWith(color: c.pimentStrong, fontSize: 14),
              ),
            ],
            if (vm.variants.length < ProductEditorViewModel.maxVariants)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: vm.addVariant,
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(l10n.productVariantAdd),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _AmountField extends StatelessWidget {
  const new({
    required this.label,
    required this.initialValue,
    required this.onChanged,
    required this.formatter,
    required this.decimal,
    this.suffix,
    this.error,
  });

  final String label;
  final String initialValue;
  final ValueChanged<String> onChanged;
  final TextInputFormatter formatter;
  final bool decimal;
  final String? suffix;
  final String? error;

  @override
  Widget build(BuildContext context) => _ControlledField(
    initialValue: initialValue,
    builder: (controller) => DymTextField(
      label: label,
      hint: label,
      controller: controller,
      onChanged: onChanged,
      suffixText: suffix,
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      inputFormatters: [formatter],
      status: error == null ? DymFieldStatus.none : DymFieldStatus.error,
      message: error,
    ),
  );
}

class _VariantRow extends StatelessWidget {
  const new({
    required this.viewModel,
    required this.variant,
    required this.editable,
    required this.amountFormat,
    required this.decimal,
    super.key,
    this.suffix,
  });

  final ProductEditorViewModel viewModel;
  final VariantDraft variant;
  final bool editable;
  final TextInputFormatter amountFormat;
  final bool decimal;
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final stepper = vm.trackStock
        ? Row(
            children: [
              Expanded(
                child: Text(
                  l10n.productStockLabel,
                  style: t.title.copyWith(fontSize: 17),
                ),
              ),
              DymQuantityStepper(
                quantity: variant.stock,
                max: ProductEditorViewModel.maxStock,
                decreaseLabel: l10n.productStockDecrease,
                increaseLabel: l10n.productStockIncrease,
                onChanged: (value) => vm.setStock(variant.id, value),
              ),
            ],
          )
        : null;
    if (!editable) return stepper ?? const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(DymTokenSpace.s3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(DymTokenRadius.tile),
        border: Border.all(color: c.textSecondary.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: StoreTextField(
                  label: l10n.productVariantLabel,
                  initialValue: variant.label,
                  onChanged: (value) => vm.setVariantLabel(variant.id, value),
                  maxLength: 30,
                ),
              ),
              if (vm.variants.length > 1)
                IconButton(
                  tooltip: l10n.productVariantRemove,
                  onPressed: () => vm.removeVariant(variant.id),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: c.pimentStrong,
                  ),
                ),
            ],
          ),
          const SizedBox(height: DymTokenSpace.s2),
          _AmountField(
            label: l10n.productVariantPrice,
            initialValue: variant.priceText,
            suffix: suffix,
            formatter: amountFormat,
            decimal: decimal,
            onChanged: (value) => vm.setVariantPrice(variant.id, value),
          ),
          if (stepper != null) ...[
            const SizedBox(height: DymTokenSpace.s2),
            stepper,
          ],
        ],
      ),
    );
  }
}

/// Garde un contrôleur de texte créé à partir d'une valeur initiale.
class _ControlledField extends StatefulWidget {
  const new({required this.initialValue, required this.builder});

  final String initialValue;
  final Widget Function(TextEditingController controller) builder;

  @override
  State<_ControlledField> createState() => _ControlledFieldState();
}

class _ControlledFieldState extends State<_ControlledField> {
  late final _controller = TextEditingController(text: widget.initialValue);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_controller);
}
