part of 'feed_view.dart';

/// Action de la colonne de droite : icône blanche ombrée, libellé dessous.
class _SideAction extends StatelessWidget {
  const new({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.label,
    this.color = Colors.white,
    this.mirror = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final String? label;
  final Color color;
  final bool mirror;

  @override
  Widget build(BuildContext context) {
    final glyph = Icon(icon, color: color, size: 30, shadows: _shadow);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (mirror)
                  Transform.flip(flipX: true, child: glyph)
                else
                  glyph,
                if (label case final l?)
                  Text(
                    l,
                    maxLines: 1,
                    style: context.dym.text.label.copyWith(
                      fontSize: 12,
                      color: Colors.white,
                      shadows: _shadow,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Vignette d'un produit de la vidéo (photo, nom, prix) ; ouvre la feuille.
class _ProductPill extends StatelessWidget {
  const new({
    required this.product,
    required this.image,
    required this.price,
    required this.onTap,
  });

  final CatalogItem product;
  final ImageProvider? image;
  final Money? price;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Material(
      color: c.card,
      borderRadius: BorderRadius.circular(DymTokenRadius.field),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DymTokenRadius.field),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Row(
            children: [
              ProductThumb(image: image, size: 44),
              const SizedBox(width: DymTokenSpace.s2),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.label.copyWith(
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                    if (price != null)
                      Text(
                        price!.format(),
                        maxLines: 1,
                        style: t.label.copyWith(
                          fontWeight: FontWeight.w400,
                          color: c.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MorePill extends StatelessWidget {
  const new({
    required this.label,
    required this.tooltip,
    required this.onTap,
    this.icon,
  });

  final String label;
  final String tooltip;
  final VoidCallback onTap;

  /// Icône devant le nombre (produits de la recette).
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return Semantics(
      button: true,
      label: tooltip,
      child: Material(
        color: c.card,
        borderRadius: BorderRadius.circular(DymTokenRadius.field),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(DymTokenRadius.field),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 56),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: icon == null ? 0 : 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon case final i?) ...[
                    Icon(i, size: 20, color: c.textPrimary),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: context.dym.text.body.copyWith(
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lecteur réseau (`video_player`) : en boucle, lecture quand la page est
/// visible, pause d'un tap.
Widget networkVideo(BuildContext context, Uri url, {required bool active}) =>
    _NetworkVideo(sources: [url], active: active);

class _NetworkVideo extends StatefulWidget {
  const new({
    required this.sources,
    required this.active,
    super.key,
    this.cacheFile = false,
    this.onWatched,
  });

  /// Adresses à essayer dans l'ordre : la suivante sert si l'une ne se lit pas.
  final List<Uri> sources;
  final bool active;

  /// Vidéo gardée sur le téléphone (économie de données) : revue sans data.
  final bool cacheFile;

  /// Temps regardé (ms) et fin de lecture, à chaque sortie de la page.
  final void Function(int ms, {required bool completed})? onWatched;

  @override
  State<_NetworkVideo> createState() => _NetworkVideoState();
}

class _NetworkVideoState extends State<_NetworkVideo> {
  VideoPlayerController? _controller;
  bool _ready = false;
  final Stopwatch _watch = Stopwatch();
  bool _completed = false;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    unawaited(_open(widget.sources));
  }

  Future<void> _open(List<Uri> sources) async {
    if (sources.isEmpty) return;
    final url = sources.first;
    VideoPlayerController controller;
    try {
      if (widget.cacheFile && !kIsWeb) {
        final file = await DefaultCacheManager().getSingleFile(url.toString());
        controller = VideoPlayerController.file(file);
      } else {
        controller = VideoPlayerController.networkUrl(url);
      }
      if (!mounted) return;
      await controller.initialize();
    } on Object {
      if (mounted) await _open(sources.sublist(1));
      return;
    }
    if (!mounted) {
      unawaited(controller.dispose());
      return;
    }
    await controller.setLooping(true);
    controller.addListener(_tick);
    _controller = controller;
    setState(() => _ready = true);
    if (widget.active) _play();
  }

  /// Fin de lecture : la position repart au début après être passée par la fin.
  void _tick() {
    final value = _controller?.value;
    if (value == null) return;
    final total = value.duration.inMilliseconds;
    if (total > 0 &&
        value.position < _last &&
        _last.inMilliseconds >= total * 0.85) {
      _completed = true;
    }
    _last = value.position;
  }

  void _play() {
    unawaited(_controller?.play());
    _watch.start();
  }

  void _pause() {
    unawaited(_controller?.pause());
    _watch.stop();
  }

  void _report() {
    final ms = _watch.elapsedMilliseconds;
    if (ms >= 500) widget.onWatched?.call(ms, completed: _completed);
    _watch.reset();
    _completed = false;
  }

  @override
  void didUpdateWidget(_NetworkVideo old) {
    super.didUpdateWidget(old);
    if (!_ready || old.active == widget.active) return;
    if (widget.active) {
      _play();
    } else {
      _pause();
      _report();
    }
  }

  @override
  void dispose() {
    _watch.stop();
    _report();
    final controller = _controller;
    controller?.removeListener(_tick);
    unawaited(controller?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    // En préparation : la miniature, posée dessous, reste visible.
    if (!_ready || controller == null) return const SizedBox.expand();
    return GestureDetector(
      onTap: () => controller.value.isPlaying ? _pause() : _play(),
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: controller.value.size.width,
          height: controller.value.size.height,
          child: VideoPlayer(controller),
        ),
      ),
    );
  }
}

/// Sources d'une vidéo (spec 103), de la préférée à la dernière : version
/// légère en économie de données, lecture adaptative (HLS) une fois convertie,
/// puis l'originale gardée chez nous, qui marche même si l'hébergeur vidéo ne
/// répond plus (spec 122).
List<Uri> videoSources(
  ContentItem content,
  ContentService service, {
  required bool dataSaver,
}) => [
  if (dataSaver)
    if (content.lightVideoUrl case final light?) Uri.parse(light),
  if (content.streamUrl case final hls?) Uri.parse(hls),
  if (content.mediaKey case final key?) service.mediaUrl(key),
];
