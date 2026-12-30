import 'dart:async';

import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:dym_vendor/features/content/content_service.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

class PublishContentViewModel extends BaseViewModel {
  new({required this.service, this.media});

  final VendorContentService service;

  ContentKind kind = ContentKind.story;
  ContentMedia? media;
  List<Product> products = const [];
  final tagged = <String>{};
  String caption = '';
  bool publishing = false;
  Failure? failure;

  /// Statut écrit (story seulement) : texte sur un fond de couleur.
  bool textMode = false;
  String text = '';
  String background = storyColors.first;

  bool get canPublish =>
      !publishing &&
      (textMode
          ? kind == ContentKind.story && text.trim().isNotEmpty
          : media != null &&
                (kind == ContentKind.story || (media?.isVideo ?? false)));

  void setTextMode({required bool value}) {
    textMode = value && kind == ContentKind.story;
    notifyListeners();
  }

  void setText(String value) {
    text = value;
    notifyListeners();
  }

  void setBackground(String value) {
    background = value;
    notifyListeners();
  }

  Future<void> init() async {
    products = (await service.products()).valueOrNull ?? const [];
    notifyListeners();
  }

  void selectKind(ContentKind value) {
    kind = value;
    if (value == ContentKind.video) textMode = false;
    if (value == ContentKind.video && !(media?.isVideo ?? true)) media = null;
    notifyListeners();
  }

  Future<void> pick({required bool video, required PhotoSource source}) async {
    failure = null;
    switch (await service.pick(video: video, source: source)) {
      case Ok(value: final m?):
        media = m;
      case Ok(value: null):
        break;
      case Err(failure: final f):
        failure = f;
    }
    notifyListeners();
  }

  void toggleTag(String productId) {
    if (!tagged.remove(productId) && tagged.length < 5) tagged.add(productId);
    notifyListeners();
  }

  Future<bool> publish() async {
    final m = media;
    if (!canPublish || (!textMode && m == null)) return false;
    publishing = true;
    failure = null;
    notifyListeners();
    final result = textMode
        ? await service.publishText(
            text: text.trim(),
            background: background,
            productIds: tagged.toList(),
          )
        : await service.publish(
            kind: kind,
            media: m!,
            caption: caption.trim().isEmpty ? null : caption.trim(),
            productIds: tagged.toList(),
          );
    publishing = false;
    failure = result.failureOrNull;
    notifyListeners();
    return result.isOk;
  }
}

/// Fonds proposés pour un statut écrit.
const storyColors = [
  '#0b5d3b',
  '#c0392b',
  '#d35400',
  '#8e44ad',
  '#2c3e50',
  '#16a085',
];

Color _hex(String hex) =>
    Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));

/// Écran 75.
class PublishContentView extends StackedView<PublishContentViewModel> {
  const new({
    required this.service,
    required this.onBack,
    required this.onPublished,
    super.key,
    this.initialMedia,
  });

  final VendorContentService service;
  final VoidCallback onBack;
  final VoidCallback onPublished;

  /// Média déjà choisi (partage depuis la galerie du téléphone, galerie DYM).
  final ContentMedia? initialMedia;

  @override
  PublishContentViewModel viewModelBuilder(BuildContext context) =>
      PublishContentViewModel(service: service, media: initialMedia);

  @override
  void onViewModelReady(PublishContentViewModel viewModel) =>
      unawaited(viewModel.init());

  @override
  Widget builder(
    BuildContext context,
    PublishContentViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final media = vm.media;
    final story = vm.kind == ContentKind.story;
    final pickers = Wrap(
      alignment: WrapAlignment.center,
      spacing: DymTokenSpace.s2,
      runSpacing: DymTokenSpace.s3,
      children: [
        DymButton(
          label: l10n.contentFilm,
          icon: Icons.videocam_rounded,
          variant: DymButtonVariant.secondary,
          expanded: false,
          onPressed: () => vm.pick(video: true, source: PhotoSource.camera),
        ),
        if (story)
          DymButton(
            label: l10n.photoTake,
            icon: Icons.photo_camera_rounded,
            variant: DymButtonVariant.secondary,
            expanded: false,
            onPressed: () => vm.pick(video: false, source: PhotoSource.camera),
          ),
        DymButton(
          label: l10n.contentGallery,
          icon: Icons.photo_library_rounded,
          variant: DymButtonVariant.secondary,
          expanded: false,
          onPressed: () => vm.pick(video: !story, source: PhotoSource.gallery),
        ),
      ],
    );
    final taggedProducts = [
      for (final p in vm.products)
        if (vm.tagged.contains(p.id)) p,
    ];
    return Scaffold(
      backgroundColor: c.background,
      appBar: DymPageAppBar(
        title: l10n.contentPublishTitle,
        onBack: onBack,
        backLabel: l10n.authBack,
      ),
      bottomNavigationBar: DymBottomAction(
        leading: Text(
          switch (vm.failure) {
            NetworkFailure() => l10n.errorOffline,
            Failure() => l10n.errorGeneric,
            null => story ? l10n.contentStoryHint : l10n.contentVideoHint,
          },
          textAlign: TextAlign.center,
          style: t.label.copyWith(
            color: vm.failure == null ? c.textSecondary : c.pimentStrong,
            fontWeight: FontWeight.w400,
          ),
        ),
        label: story ? l10n.contentPublishStory : l10n.contentPublishVideo,
        icon: Icons.send_rounded,
        loading: vm.publishing,
        onPressed: vm.canPublish
            ? () async {
                if (await vm.publish()) onPublished();
              }
            : null,
      ),
      body: SafeArea(
        child: DymContentWidth(
          child: ListView(
            padding: EdgeInsets.all(DymLayout.gutter(context)),
            children: [
              // Trois gestes, un seul choix.
              Wrap(
                spacing: DymTokenSpace.s2,
                runSpacing: DymTokenSpace.s2,
                children: [
                  DymFilterChip(
                    label: l10n.contentStory,
                    selected: story && !vm.textMode,
                    onTap: () => vm
                      ..selectKind(ContentKind.story)
                      ..setTextMode(value: false),
                  ),
                  DymFilterChip(
                    label: l10n.contentTextMode,
                    selected: vm.textMode,
                    onTap: () => vm
                      ..selectKind(ContentKind.story)
                      ..setTextMode(value: true),
                  ),
                  DymFilterChip(
                    label: l10n.contentVideo,
                    selected: !story,
                    onTap: () => vm.selectKind(ContentKind.video),
                  ),
                ],
              ),
              const SizedBox(height: DymTokenSpace.s3),
              if (vm.textMode) ...[
                AspectRatio(
                  aspectRatio: 4 / 3,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(DymTokenRadius.card),
                    child: ColoredBox(
                      color: _hex(vm.background),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(DymTokenSpace.s4),
                          child: Text(
                            vm.text.trim().isEmpty
                                ? l10n.contentTextHint
                                : vm.text,
                            textAlign: TextAlign.center,
                            style: t.title.copyWith(
                              color: Colors.white,
                              fontSize: 22,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: DymTokenSpace.s3),
                Wrap(
                  spacing: DymTokenSpace.s2,
                  children: [
                    for (final color in storyColors)
                      Semantics(
                        button: true,
                        selected: vm.background == color,
                        label: color,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => vm.setBackground(color),
                          child: CircleAvatar(
                            radius: 18,
                            backgroundColor: _hex(color),
                            child: vm.background == color
                                ? const Icon(
                                    Icons.check_rounded,
                                    color: Colors.white,
                                  )
                                : null,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: DymTokenSpace.s3),
                DymTextField(
                  label: l10n.contentTextLabel,
                  maxLength: 500,
                  minLines: 2,
                  maxLines: 6,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: vm.setText,
                ),
              ] else if (media == null)
                Container(
                  constraints: const BoxConstraints(minHeight: 240),
                  padding: const EdgeInsets.all(DymTokenSpace.s4),
                  decoration: BoxDecoration(
                    color: c.muted,
                    borderRadius: BorderRadius.circular(DymTokenRadius.card),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        story ? l10n.contentPickStory : l10n.contentPickVideo,
                        textAlign: TextAlign.center,
                        style: t.body,
                      ),
                      const SizedBox(height: DymTokenSpace.s4),
                      pickers,
                    ],
                  ),
                )
              else ...[
                AspectRatio(
                  aspectRatio: 4 / 3,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(DymTokenRadius.card),
                    child: ColoredBox(
                      color: c.tintVertTendre,
                      child: media.isVideo
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.movie_rounded,
                                    size: 56,
                                    color: c.brandDeep,
                                  ),
                                  Text(
                                    l10n.contentVideoReady,
                                    style: t.body.copyWith(color: c.brandDeep),
                                  ),
                                ],
                              ),
                            )
                          : Image(
                              image: service.mediaPreview(media),
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const SizedBox(),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: DymTokenSpace.s3),
                pickers,
              ],
              const SizedBox(height: DymTokenSpace.s4),
              Text(l10n.contentTagged, style: t.title),
              const SizedBox(height: DymTokenSpace.s2),
              if (vm.products.isEmpty)
                Text(
                  l10n.contentNoProducts,
                  style: t.body.copyWith(color: c.textSecondary),
                ),
              Wrap(
                spacing: DymTokenSpace.s2,
                runSpacing: DymTokenSpace.s2,
                children: [
                  for (final p in vm.products)
                    DymFilterChip(
                      label: p.name,
                      multiple: true,
                      selected: vm.tagged.contains(p.id),
                      onTap: () => vm.toggleTag(p.id),
                    ),
                ],
              ),
              if (taggedProducts.length >= 5)
                Text(
                  l10n.contentTagLimit,
                  style: t.label.copyWith(color: c.textSecondary),
                ),
              const SizedBox(height: DymTokenSpace.s3),
              if (!vm.textMode)
                DymTextField(
                  label: l10n.contentCaption,
                  maxLength: 200,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (v) => vm.caption = v,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
