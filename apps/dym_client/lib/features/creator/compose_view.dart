import 'dart:async';

import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/creator/compose_viewmodel.dart';
import 'package:dym_client/features/creator/creator_service.dart';
import 'package:dym_client/features/creator/creator_studio_viewmodel.dart';
import 'package:dym_client/features/creator/ingredient_picker.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// Nouveau post : média, légende, catégorie, produits tagués.
class ComposePostView extends StackedView<ComposeViewModel> {
  const new({
    required this.service,
    required this.onBack,
    required this.onPublished,
    super.key,
  });

  final CreatorService service;
  final VoidCallback onBack;
  final VoidCallback onPublished;

  @override
  ComposeViewModel viewModelBuilder(BuildContext context) =>
      ComposeViewModel(service: service);

  @override
  void onViewModelReady(ComposeViewModel viewModel) =>
      unawaited(viewModel.load());

  @override
  Widget builder(BuildContext context, ComposeViewModel vm, Widget? child) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final media = vm.media;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            CartHeader(title: l10n.creatorNewPost, onBack: onBack),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                children: [
                  for (final block in [
                    if (media == null)
                      _MediaChoice(vm: vm)
                    else
                      _MediaPreview(vm: vm, media: media),
                    const SizedBox(height: 20),
                    DymTextField(
                      label: l10n.creatorCaption,
                      hint: l10n.creatorCaptionHint,
                      maxLength: 200,
                      maxLines: 3,
                      onChanged: (value) => vm.caption = value,
                    ),
                    // Le reste aide à être trouvée : après l'essentiel.
                    if (media != null) ...[
                      const SizedBox(height: 24),
                      Text(
                        l10n.creatorOptional,
                        style: t.label.copyWith(color: c.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      DymSectionHeader(
                        title: l10n.creatorCategory,
                        actionLabel: vm.suggesting
                            ? null
                            : l10n.creatorSuggestCategory,
                        onAction: vm.suggesting ? null : vm.suggest,
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final cat in vm.categories)
                            ChoiceChip(
                              label: Text(cat.label.resolve(locale)),
                              avatar: cat.slug == vm.suggestedSlug
                                  ? const Icon(Icons.auto_awesome_rounded)
                                  : null,
                              selected: vm.categoryId == cat.id,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.padded,
                              onSelected: (on) => vm.choose(on ? cat.id : null),
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      IngredientPicker(
                        items: vm.ingredients,
                        finding: vm.findingIngredients,
                        onFind: vm.findIngredients,
                        onRemove: vm.removeIngredient,
                      ),
                      DymTextField(
                        label: l10n.recipeAddIngredient,
                        textInputAction: TextInputAction.done,
                        onSubmitted: vm.addIngredient,
                      ),
                      const SizedBox(height: 20),
                      DymSectionHeader(
                        title: l10n.creatorTagProducts(
                          vm.tagged.length,
                          ComposeViewModel.maxTags,
                        ),
                      ),
                      DymTextField(
                        label: l10n.creatorSearchProducts,
                        icon: Icons.search_rounded,
                        textInputAction: TextInputAction.search,
                        onSubmitted: vm.search,
                      ),
                      for (final p in [
                        ...vm.tagged,
                        for (final r in vm.results)
                          if (!vm.tagged.any((t) => t.id == r.id)) r,
                      ])
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: vm.tagged.any((t) => t.id == p.id),
                          onChanged: (_) => vm.toggleTag(p),
                          title: Text(p.name),
                          subtitle: Text(p.store.name),
                        ),
                    ],
                    if (vm.problem case final pr?)
                      CartIssue(label: creatorErrorLabel(l10n, pr)),
                  ])
                    DymContentWidth.form(child: block),
                ],
              ),
            ),
            DymBottomAction(
              label: l10n.creatorPublish,
              loading: vm.publishing,
              onPressed: media == null || vm.publishing
                  ? null
                  : () async {
                      if (await vm.publish()) onPublished();
                    },
            ),
          ],
        ),
      ),
    );
  }
}

/// Sans média : les trois façons d'en ajouter un, dans le cadre de l'image.
class _MediaChoice extends StatelessWidget {
  const new({required this.vm});

  final ComposeViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      decoration: BoxDecoration(
        color: c.muted,
        borderRadius: BorderRadius.circular(DymTokenRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.creatorMediaFirst,
            style: t.body.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          for (final (video, source, icon, label) in [
            (
              false,
              PhotoSource.camera,
              Icons.photo_camera_outlined,
              l10n.photoTake,
            ),
            (
              false,
              PhotoSource.gallery,
              Icons.photo_library_outlined,
              l10n.photoFromGallery,
            ),
            (
              true,
              PhotoSource.gallery,
              Icons.videocam_outlined,
              l10n.creatorPickVideo,
            ),
          ])
            Semantics(
              button: true,
              child: InkWell(
                onTap: () => vm.pick(video: video, source: source),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 52),
                  child: Row(
                    children: [
                      Icon(icon, color: c.brand),
                      const SizedBox(width: 14),
                      Expanded(child: Text(label, style: t.body)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Le média choisi, et de quoi en changer.
class _MediaPreview extends StatelessWidget {
  const new({required this.vm, required this.media});

  final ComposeViewModel vm;
  final CreatorMedia media;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 4 / 3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(DymTokenRadius.card),
            child: media.isVideo
                ? ColoredBox(
                    color: c.brandDeep,
                    child: Icon(
                      Icons.play_arrow_rounded,
                      size: 56,
                      color: c.onBrand,
                    ),
                  )
                : Image(image: vm.service.preview(media), fit: BoxFit.cover),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: vm.publishing ? null : vm.clearMedia,
            child: Text(l10n.creatorMediaChange),
          ),
        ),
      ],
    );
  }
}
