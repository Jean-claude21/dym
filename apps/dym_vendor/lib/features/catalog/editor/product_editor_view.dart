import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:dym_vendor/features/catalog/catalog_service.dart';
import 'package:dym_vendor/features/catalog/editor/editor_details.dart';
import 'package:dym_vendor/features/catalog/editor/editor_photos.dart';
import 'package:dym_vendor/features/catalog/editor/editor_price.dart';
import 'package:dym_vendor/features/catalog/editor/product_editor_viewmodel.dart';
import 'package:dym_vendor/features/store/widgets/store_widgets.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// Écrans 25 et 26 : nouveau produit en deux étapes (photo, puis prix et
/// stock) ; un produit existant se modifie sur une seule page.
class ProductEditorView extends StackedView<ProductEditorViewModel> {
  const new({
    required this.service,
    required this.onDone,
    required this.onCancel,
    super.key,
    this.product,
    this.initialSource,
  });

  final CatalogService service;
  final void Function(Product product) onDone;
  final VoidCallback onCancel;
  final Product? product;

  /// Nouveau produit : source de la première photo, ouverte d'emblée.
  final PhotoSource? initialSource;

  @override
  ProductEditorViewModel viewModelBuilder(BuildContext context) =>
      ProductEditorViewModel(
        service: service,
        onDone: onDone,
        product: product,
        initialSource: initialSource,
        onClosed: onCancel,
      );

  @override
  void onViewModelReady(ProductEditorViewModel viewModel) => viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    ProductEditorViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    if (!viewModel.ready) {
      return Scaffold(
        backgroundColor: c.background,
        body: SafeArea(
          child: viewModel.loadFailure == null
              ? Center(
                  child: Semantics(
                    label: l10n.startupPreparing,
                    child: CircularProgressIndicator(color: c.brand),
                  ),
                )
              : DymStateView(
                  kind: viewModel.offline
                      ? DymStateKind.offline
                      : DymStateKind.error,
                  title: viewModel.offline
                      ? l10n.errorOffline
                      : l10n.errorGeneric,
                  message: l10n.errorLoadMessage,
                  actionLabel: l10n.retry,
                  onAction: viewModel.load,
                ),
        ),
      );
    }
    final vm = viewModel;
    final created = vm.isNew;
    final first = vm.step == 1;
    final published = vm.product?.isPublished ?? false;
    final publish = DymButton(
      label: published ? l10n.storeSave : l10n.productPublish,
      icon: published ? null : Icons.storefront_rounded,
      loading: vm.isBusy,
      onPressed: vm.canPublish ? vm.publish : null,
    );
    return DymFormScaffold(
      // Une étape = un écran : le défilement repart du haut.
      key: ValueKey('editor-step-${created ? vm.step : 0}'),
      title: !created
          ? l10n.productEditTitle
          : first
          ? l10n.productNewTitle
          : l10n.productPriceTitle,
      subtitle: created && first ? Text(l10n.productPhotoSubtitle) : null,
      backLabel: l10n.authBack,
      onBack: created && vm.canGoBack ? vm.back : onCancel,
      progress: created
          ? DymStepProgress(
              current: vm.step,
              total: 2,
              label: l10n.storeStepLabel(vm.step, 2),
            )
          : null,
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StoreErrorBanner(failure: vm.saveFailure),
          if (created && first)
            DymButton(
              label: l10n.storeContinue,
              loading: vm.isBusy,
              onPressed: vm.canContinue ? vm.next : null,
            )
          else
            publish,
        ],
      ),
      children: [
        if (!created)
          _EditPage(viewModel: vm)
        else if (first)
          _PhotoStep(viewModel: vm)
        else ...[
          EditorPrice(viewModel: vm),
          const SizedBox(height: DymTokenSpace.s4),
          EditorStoreCategories(viewModel: vm),
          if (vm.photoKeys.isEmpty) const _MissingPhoto(),
        ],
      ],
    );
  }
}

/// Nouveau produit, étape 1 : la photo, puis la fiche que DYM propose.
class _PhotoStep extends StatelessWidget {
  const new({required this.viewModel});

  final ProductEditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EditorPhotos(viewModel: vm),
        const SizedBox(height: DymTokenSpace.s5),
        EditorSuggestion(state: vm.suggestion),
        // Recréés quand la proposition arrive : les champs repartent des
        // valeurs du viewmodel (ce qui était saisi est conservé).
        KeyedSubtree(
          key: ValueKey(vm.suggestion),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EditorName(viewModel: vm),
              const SizedBox(height: DymTokenSpace.s2),
              EditorAisle(viewModel: vm),
              const SizedBox(height: DymTokenSpace.s5),
              EditorDescription(viewModel: vm),
            ],
          ),
        ),
        if (vm.suggestion == SuggestionState.received) ...[
          const SizedBox(height: DymTokenSpace.s2),
          Text(
            l10n.productSuggestionCheck,
            style: t.label.copyWith(color: c.textSecondary, fontSize: 14),
          ),
        ],
      ],
    );
  }
}

/// Produit existant : tout sur une page, le prix et le stock d'abord (ce
/// qu'une vendeuse vient changer), le rangement ensuite.
class _EditPage extends StatelessWidget {
  const new({required this.viewModel});

  final ProductEditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final c = context.dym.colors;
    final vm = viewModel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EditorPhotos(viewModel: vm),
        if (vm.photoKeys.isEmpty) const _MissingPhoto(),
        const SizedBox(height: DymTokenSpace.s5),
        EditorName(viewModel: vm),
        const SizedBox(height: DymTokenSpace.s4),
        EditorPrice(viewModel: vm),
        StoreSection(
          children: [
            EditorAisle(viewModel: vm),
            EditorStoreCategories(viewModel: vm),
            const SizedBox(height: DymTokenSpace.s5),
            EditorDescription(viewModel: vm),
          ],
        ),
        const SizedBox(height: DymTokenSpace.s4),
        if (vm.isDraft)
          DymButton(
            label: l10n.productSaveDraft,
            variant: DymButtonVariant.secondary,
            onPressed: vm.isBusy || !vm.canContinue ? null : vm.saveDraft,
          ),
        if (!(vm.product?.isArchived ?? false))
          Center(
            child: TextButton(
              onPressed: vm.isBusy
                  ? null
                  : vm.isDraft
                  ? vm.deleteDraft
                  : vm.archive,
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: c.pimentStrong,
              ),
              child: Text(
                vm.isDraft ? l10n.productDeleteDraft : l10n.productArchive,
              ),
            ),
          ),
      ],
    );
  }
}

class _MissingPhoto extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return Padding(
      padding: const EdgeInsets.only(top: DymTokenSpace.s3),
      child: Row(
        children: [
          Icon(Icons.photo_camera_rounded, color: c.pimentStrong),
          const SizedBox(width: DymTokenSpace.s2),
          Expanded(
            child: Text(
              DymLocalizations.of(context).productMissingPhoto,
              style: context.dym.text.label.copyWith(
                color: c.pimentStrong,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
