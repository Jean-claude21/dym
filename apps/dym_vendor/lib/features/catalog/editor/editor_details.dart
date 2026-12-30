import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:dym_vendor/features/catalog/editor/product_editor_viewmodel.dart';
import 'package:dym_vendor/features/store/widgets/store_widgets.dart';
import 'package:flutter/material.dart';

/// Nom du produit.
class EditorName extends StatelessWidget {
  const new({required this.viewModel, super.key});

  final ProductEditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final invalid = vm.name.isNotEmpty && !vm.nameValid;
    return StoreTextField(
      label: l10n.productNameLabel,
      hint: l10n.productNameHint,
      initialValue: vm.name,
      onChanged: vm.setName,
      maxLength: ProductEditorViewModel.nameMax,
      status: invalid ? DymFieldStatus.error : DymFieldStatus.none,
      message: invalid ? l10n.productNameInvalid : null,
    );
  }
}

/// Description facultative.
class EditorDescription extends StatelessWidget {
  const new({required this.viewModel, super.key});

  final ProductEditorViewModel viewModel;

  @override
  Widget build(BuildContext context) => StoreTextField(
    label: DymLocalizations.of(context).productDescriptionLabel,
    initialValue: viewModel.description,
    onChanged: viewModel.setDescription,
    maxLength: ProductEditorViewModel.descriptionMax,
    minLines: 2,
    maxLines: 5,
  );
}

/// Rayon du marché : la valeur choisie, les choix dans une feuille.
class EditorAisle extends StatelessWidget {
  const new({required this.viewModel, super.key});

  final ProductEditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final vm = viewModel;
    final names = [
      for (final c in vm.topCategories)
        if (c.id == vm.topCategoryId) c.label.resolve(locale),
      for (final c in vm.subCategories)
        if (c.id == vm.categoryId) c.label.resolve(locale),
    ];
    return _ChoiceRow(
      label: l10n.productAisleLabel,
      value: names.isEmpty ? null : names.join(', '),
      onTap: () => _openChoices(
        context,
        viewModel: vm,
        title: l10n.productAisleLabel,
        builder: (context) => [
          for (final category in vm.topCategories)
            DymFilterChip(
              label: category.label.resolve(locale),
              selected: vm.topCategoryId == category.id,
              onTap: () => vm.selectCategory(category.id),
            ),
        ],
        more: (context) => [
          for (final sub in vm.subCategories)
            DymFilterChip(
              label: sub.label.resolve(locale),
              multiple: true,
              selected: vm.categoryId == sub.id,
              onTap: () => vm.selectCategory(sub.id),
            ),
        ],
      ),
    );
  }
}

/// Catégories propres à la boutique (plusieurs possibles).
class EditorStoreCategories extends StatelessWidget {
  const new({required this.viewModel, super.key});

  final ProductEditorViewModel viewModel;

  Future<void> _create(BuildContext context) async {
    final l10n = DymLocalizations.of(context);
    final texts = await showDymInputSheet(
      context,
      title: l10n.categoriesNewHint,
      action: l10n.categoriesAdd,
      fields: [DymSheetField(label: l10n.categoriesNewHint, maxLength: 40)],
    );
    if (texts != null) await viewModel.createStoreCategory(texts.first);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final names = [
      for (final c in vm.storeCategories)
        if (vm.storeCategoryIds.contains(c.id)) c.name,
    ];
    return _ChoiceRow(
      label: l10n.productStoreCategoryTitle,
      value: names.isEmpty ? null : names.join(', '),
      onTap: () => _openChoices(
        context,
        viewModel: vm,
        title: l10n.productStoreCategoryTitle,
        builder: (context) => [
          for (final category in vm.storeCategories)
            DymFilterChip(
              label: category.name,
              multiple: true,
              selected: vm.storeCategoryIds.contains(category.id),
              onTap: () => vm.toggleStoreCategory(category.id),
            ),
          DymFilterChip(
            label: '+ ${l10n.productStoreCategoryNew}',
            selected: false,
            onTap: () => _create(context),
          ),
        ],
      ),
    );
  }
}

Future<void> _openChoices(
  BuildContext context, {
  required ProductEditorViewModel viewModel,
  required String title,
  required List<Widget> Function(BuildContext context) builder,
  List<Widget> Function(BuildContext context)? more,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  constraints: const BoxConstraints(maxWidth: DymTokenLayout.formMax),
  builder: (sheet) => SafeArea(
    child: ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final extra = more?.call(context) ?? const <Widget>[];
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: context.dym.text.title),
              const SizedBox(height: DymTokenSpace.s4),
              Wrap(
                spacing: DymTokenSpace.s2,
                runSpacing: DymTokenSpace.s2,
                children: builder(context),
              ),
              if (extra.isNotEmpty) ...[
                const Divider(height: DymTokenSpace.s6),
                Wrap(
                  spacing: DymTokenSpace.s2,
                  runSpacing: DymTokenSpace.s2,
                  children: extra,
                ),
              ],
              const SizedBox(height: DymTokenSpace.s5),
              DymButton(
                label: DymLocalizations.of(context).productChoiceDone,
                onPressed: () => Navigator.pop(sheet),
              ),
            ],
          ),
        );
      },
    ),
  ),
);

/// « Rayon … Légumes › » : la réponse se lit, les choix s'ouvrent.
class _ChoiceRow extends StatelessWidget {
  const new({required this.label, required this.value, required this.onTap});

  final String label;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final shown = value ?? DymLocalizations.of(context).productChoose;
    return Semantics(
      button: true,
      label: '$label, $shown',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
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
                      label,
                      style: t.label.copyWith(
                        color: c.textSecondary,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    Text(
                      shown,
                      style: t.body.copyWith(
                        fontWeight: FontWeight.w600,
                        color: value == null ? c.brandDeep : c.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: c.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
