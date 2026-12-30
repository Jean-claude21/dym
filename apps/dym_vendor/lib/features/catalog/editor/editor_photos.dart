import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:dym_vendor/features/catalog/editor/product_editor_viewmodel.dart';
import 'package:flutter/material.dart';

/// Côté d'une vignette.
const _thumb = 104.0;

/// Ce que DYM fait de la première photo.
class EditorSuggestion extends StatelessWidget {
  const new({required this.state, super.key});

  final SuggestionState state;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final (Widget? icon, String? text) = switch (state) {
      SuggestionState.idle => (null, null),
      SuggestionState.loading => (
        SizedBox.square(
          dimension: 22,
          child: CircularProgressIndicator(strokeWidth: 2.5, color: c.brand),
        ),
        l10n.productSuggesting,
      ),
      SuggestionState.received => (
        Icon(Icons.auto_awesome_rounded, color: c.brandDeep),
        l10n.productSuggestedBy,
      ),
      SuggestionState.unavailable => (
        Icon(Icons.edit_note_rounded, color: c.textSecondary),
        l10n.productSuggestionUnavailable,
      ),
    };
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: DymTokenSpace.s3),
      child: Semantics(
        liveRegion: true,
        child: Row(
          children: [
            ?icon,
            const SizedBox(width: DymTokenSpace.s2),
            Expanded(
              child: Text(
                text,
                style: t.title.copyWith(
                  fontSize: 18,
                  color: state == SuggestionState.received
                      ? c.brandDeep
                      : c.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Photos du produit : la première est celle que voit la cliente.
class EditorPhotos extends StatelessWidget {
  const new({required this.viewModel, super.key});

  final ProductEditorViewModel viewModel;

  Future<void> _choose(BuildContext context) async {
    final l10n = DymLocalizations.of(context);
    final source = await showModalBottomSheet<PhotoSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              minTileHeight: 56,
              leading: const Icon(Icons.photo_camera_rounded),
              title: Text(l10n.productTakePhoto),
              onTap: () => Navigator.pop(context, PhotoSource.camera),
            ),
            ListTile(
              minTileHeight: 56,
              leading: const Icon(Icons.photo_library_rounded),
              title: Text(l10n.productChoosePhoto),
              onTap: () => Navigator.pop(context, PhotoSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source != null) await viewModel.addPhoto(source);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final keys = vm.photoKeys;
    final status = <Widget>[
      if (vm.uploading) ...[
        const SizedBox(height: DymTokenSpace.s2),
        Semantics(
          liveRegion: true,
          label: l10n.productPhotoUploading,
          child: LinearProgressIndicator(color: c.brand),
        ),
      ],
      if (vm.uploadFailed) ...[
        const SizedBox(height: DymTokenSpace.s2),
        Semantics(
          liveRegion: true,
          child: Row(
            children: [
              Icon(Icons.error_rounded, color: c.pimentStrong),
              const SizedBox(width: DymTokenSpace.s2),
              Expanded(
                child: Text(
                  l10n.productPhotoFailed,
                  style: t.label.copyWith(color: c.pimentStrong, fontSize: 14),
                ),
              ),
            ],
          ),
        ),
      ],
    ];
    if (keys.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: c.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(DymTokenRadius.card),
              side: BorderSide(color: c.hairline),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(DymTokenRadius.card),
              onTap: vm.uploading
                  ? null
                  : () => vm.addPhoto(PhotoSource.camera),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(DymTokenRadius.card),
                    border: Border.all(color: c.brand, width: 1.5),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.photo_camera_rounded,
                        size: 48,
                        color: c.brandDeep,
                      ),
                      const SizedBox(height: DymTokenSpace.s2),
                      Text(
                        l10n.productTakePhoto,
                        style: t.title.copyWith(color: c.brandDeep),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: DymTokenSpace.s2),
          DymButton(
            label: l10n.productChoosePhoto,
            icon: Icons.photo_library_rounded,
            variant: DymButtonVariant.secondary,
            onPressed: vm.uploading
                ? null
                : () => vm.addPhoto(PhotoSource.gallery),
          ),
          ...status,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: DymTokenSpace.s2,
          runSpacing: DymTokenSpace.s2,
          children: [
            for (final (i, key) in keys.indexed)
              _Thumb(
                image: vm.service.photo(key),
                selected: i == 0,
                removeLabel: l10n.productRemovePhoto,
                onRemove: () => vm.removePhoto(key),
              ),
            if (keys.length < ProductEditorViewModel.maxPhotos)
              Semantics(
                button: true,
                label: l10n.productAddPhoto,
                excludeSemantics: true,
                child: InkWell(
                  onTap: vm.uploading ? null : () => _choose(context),
                  borderRadius: BorderRadius.circular(DymTokenRadius.tile),
                  child: Container(
                    width: _thumb,
                    height: _thumb,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(DymTokenRadius.tile),
                      border: Border.all(color: c.hairline),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_circle_outline_rounded,
                          color: c.brandDeep,
                        ),
                        Text(
                          l10n.productAddPhoto,
                          style: t.label.copyWith(
                            color: c.brandDeep,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: DymTokenSpace.s1),
        Text(
          l10n.productPhotoCount(keys.length, ProductEditorViewModel.maxPhotos),
          style: t.label.copyWith(color: c.textSecondary, fontSize: 13),
        ),
        ...status,
      ],
    );
  }
}

class _Thumb extends StatelessWidget {
  const new({
    required this.image,
    required this.selected,
    required this.removeLabel,
    required this.onRemove,
  });

  final ImageProvider image;
  final bool selected;
  final String removeLabel;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return SizedBox(
      width: _thumb,
      height: _thumb,
      child: Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(DymTokenRadius.tile),
                border: Border.all(
                  color: selected ? c.brand : Colors.transparent,
                  width: 2.5,
                ),
              ),
              padding: const EdgeInsets.all(2),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(DymTokenRadius.tile - 2),
                child: Image(
                  image: image,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      ColoredBox(color: context.dym.colors.tintVertTendre),
                ),
              ),
            ),
          ),
          Positioned(
            top: -6,
            right: -6,
            child: IconButton(
              tooltip: removeLabel,
              onPressed: onRemove,
              icon: CircleAvatar(
                radius: 13,
                backgroundColor: c.card,
                child: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: c.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
