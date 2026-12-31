part of 'chat_views.dart';

/// Document : icône du type, nom, taille ; toucher l'ouvre.
class _FileBubble extends StatelessWidget {
  const new({
    required this.name,
    required this.size,
    required this.mine,
    required this.meta,
    this.onOpen,
    this.faded = false,
  });

  final String name;
  final int? size;
  final bool mine;
  final Widget meta;
  final VoidCallback? onOpen;
  final bool faded;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final ext = name.contains('.') ? name.split('.').last.toUpperCase() : '';
    return Opacity(
      opacity: faded ? 0.75 : 1,
      child: Material(
        color: mine ? c.muted : c.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DymTokenRadius.card),
          side: BorderSide(color: c.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Container(
            width: 260,
            padding: const EdgeInsets.all(DymTokenSpace.s2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 52,
                      decoration: BoxDecoration(
                        color: ext == 'PDF' ? c.pimentStrong : c.indigo,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        ext.length > 4 ? ext.substring(0, 4) : ext,
                        style: t.label.copyWith(
                          color: c.onBrand,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: DymTokenSpace.s2),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: t.body.copyWith(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            [
                              _fileSize(context, size),
                              ext,
                            ].where((s) => s.isNotEmpty).join(' · '),
                            style: t.label.copyWith(color: c.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    if (onOpen != null)
                      Icon(
                        Icons.download_rounded,
                        color: c.brandDeep,
                        semanticLabel: l10n.chatDocumentOpen,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                meta,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Vidéo lue dans la bulle ; plein écran au besoin.
class _VideoBubble extends StatelessWidget {
  const new({
    required this.message,
    required this.vm,
    required this.mine,
    required this.meta,
  });

  final ChatMessage message;
  final ChatViewModel vm;
  final bool mine;
  final Widget meta;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final url = vm.mediaUrl(message.id);
    final seconds = ((message.durationMs ?? 0) / 1000).round();
    return Column(
      crossAxisAlignment: mine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(DymTokenRadius.tile),
          child: InlineVideo(
            url: url,
            playLabel: l10n.chatVideoPlay,
            pauseLabel: l10n.chatVideoPause,
            muteLabel: l10n.chatVideoMute,
            unmuteLabel: l10n.chatVideoUnmute,
            fullScreenLabel: l10n.chatFullScreen,
            durationLabel: seconds > 0
                ? _clockOf(Duration(seconds: seconds))
                : null,
            onFullScreen: url == null
                ? null
                : () => unawaited(_openVideo(context, url)),
          ),
        ),
        if (message.body case final caption? when caption.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(caption, style: context.dym.text.body),
          ),
        const SizedBox(height: 2),
        meta,
      ],
    );
  }
}

Future<void> _openVideo(BuildContext context, String url) {
  final l10n = DymLocalizations.of(context);
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (page) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          leading: IconButton(
            tooltip: l10n.chatClose,
            onPressed: () => Navigator.pop(page),
            icon: const Icon(Icons.close_rounded),
          ),
        ),
        body: Center(
          child: LayoutBuilder(
            builder: (context, box) => InlineVideo(
              url: url,
              width: box.maxWidth,
              height: box.maxHeight,
              playLabel: l10n.chatVideoPlay,
              pauseLabel: l10n.chatVideoPause,
              muteLabel: l10n.chatVideoMute,
              unmuteLabel: l10n.chatVideoUnmute,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Photo en plein écran : pincer pour zoomer.
Future<void> _openPhoto(BuildContext context, ImageProvider image) {
  final l10n = DymLocalizations.of(context);
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (page) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          leading: IconButton(
            tooltip: l10n.chatClose,
            onPressed: () => Navigator.pop(page),
            icon: const Icon(Icons.close_rounded),
          ),
        ),
        body: InteractiveViewer(
          maxScale: 5,
          child: Center(
            child: Image(
              image: image,
              fit: BoxFit.contain,
              semanticLabel: l10n.chatPhoto,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Médias et documents d'une conversation (onglets).
class ChatMediaPage extends StatelessWidget {
  const new({required this.vm, super.key});

  final ChatViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final media = vm.mediaMessages;
    final docs = vm.documentMessages;
    Widget empty(String text) => Center(
      child: Padding(
        padding: const EdgeInsets.all(DymTokenSpace.s4),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: t.body.copyWith(color: c.textSecondary),
        ),
      ),
    );
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: c.background,
        appBar: AppBar(
          backgroundColor: c.card,
          title: Text(l10n.chatMediaTitle),
          bottom: TabBar(
            labelColor: c.brandDeep,
            indicatorColor: c.brand,
            tabs: [
              Tab(text: l10n.chatMediaTab),
              Tab(text: l10n.chatDocumentsTab),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            if (media.isEmpty)
              empty(l10n.chatMediaEmpty)
            else
              GridView.builder(
                padding: const EdgeInsets.all(2),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 140,
                  mainAxisSpacing: 2,
                  crossAxisSpacing: 2,
                ),
                itemCount: media.length,
                itemBuilder: (context, i) {
                  final m = media[i];
                  final url = vm.mediaUrl(m.id);
                  final video = m.kind == MessageKind.video;
                  return InkWell(
                    onTap: url == null
                        ? null
                        : () => unawaited(
                            video
                                ? _openVideo(context, url)
                                : _openPhoto(
                                    context,
                                    vm.service.mediaImage(url),
                                  ),
                          ),
                    child: video || url == null
                        ? ColoredBox(
                            color: video ? c.textPrimary : c.muted,
                            child: Icon(
                              video
                                  ? Icons.play_circle_fill_rounded
                                  : Icons.photo_rounded,
                              color: video ? c.card : c.brandDeep,
                              size: 36,
                              semanticLabel: video
                                  ? l10n.chatVideo
                                  : l10n.chatPhoto,
                            ),
                          )
                        : Image(
                            image: vm.service.mediaImage(url),
                            fit: BoxFit.cover,
                            semanticLabel: l10n.chatPhoto,
                            errorBuilder: (_, _, _) =>
                                ColoredBox(color: c.muted),
                          ),
                  );
                },
              ),
            if (docs.isEmpty)
              empty(l10n.chatDocumentsEmpty)
            else
              ListView(
                padding: const EdgeInsets.all(DymTokenSpace.s3),
                children: [
                  for (final m in docs)
                    Padding(
                      padding: const EdgeInsets.only(bottom: DymTokenSpace.s2),
                      child: _FileBubble(
                        name: m.fileName ?? l10n.chatDocument,
                        size: m.fileSize,
                        mine: m.fromMe(vm.role),
                        meta: Text(
                          chatClock(context, m.createdAt),
                          style: t.label.copyWith(color: c.textSecondary),
                        ),
                        onOpen: vm.service.opener == null
                            ? null
                            : () => unawaited(vm.openDocument(m)),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
