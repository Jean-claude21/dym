part of 'feed_view.dart';

/// Ombre des textes et icônes posés sur la vidéo (pas de voile ni dégradé).
const _shadow = [Shadow(blurRadius: 8, color: Colors.black54)];

class _Tab extends StatelessWidget {
  const new({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.dym.text;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DymTokenRadius.button),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: DymTokenSpace.s2),
            child: Align(
              widthFactor: 1,
              child: Text(
                label,
                style: t.body.copyWith(
                  fontSize: 16,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? Colors.white : Colors.white70,
                  shadows: _shadow,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Séparateur « · » entre deux onglets posés sur la vidéo.
class _Dot extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => const Align(
    widthFactor: 1,
    child: Text(
      '·',
      style: TextStyle(color: Colors.white70, shadows: _shadow),
    ),
  );
}

/// « Pour toi ▾ » : Pour toi, Abonnements ou Près de moi, au choix.
class _FeedFilter extends StatelessWidget {
  const new({required this.vm});

  final FeedViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final c = context.dym.colors;
    final choices = [
      (false, false, l10n.feedForYou),
      (true, false, l10n.feedFollowing),
      (false, true, l10n.feedNear),
    ];
    final current = choices.firstWhere(
      (e) => e.$1 == vm.following && e.$2 == vm.near,
      orElse: () => choices.first,
    );
    return Padding(
      padding: const EdgeInsets.only(right: 6, top: 6, bottom: 6),
      child: PopupMenuButton<int>(
        tooltip: l10n.feedFilter,
        position: PopupMenuPosition.under,
        onSelected: (i) =>
            vm.selectTab(following: choices[i].$1, near: choices[i].$2),
        itemBuilder: (context) => [
          for (final (i, (following, near, label)) in choices.indexed)
            CheckedPopupMenuItem(
              value: i,
              checked: vm.following == following && vm.near == near,
              child: Text(label),
            ),
        ],
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(DymTokenRadius.chip),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                current.$3,
                style: context.dym.text.label.copyWith(
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
              Icon(Icons.expand_more_rounded, size: 20, color: c.textPrimary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fil en échec sur fond noir : hors ligne dit en clair, réessayer.
class _FeedFailure extends StatelessWidget {
  const new({required this.failure, required this.onRetry});

  final Failure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final t = context.dym.text;
    final offline = failure is NetworkFailure;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(DymTokenSpace.s5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              offline ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
              color: Colors.white,
              size: 40,
            ),
            const SizedBox(height: DymTokenSpace.s3),
            Text(
              offline ? l10n.feedOfflineTitle : l10n.errorGeneric,
              textAlign: TextAlign.center,
              style: t.title.copyWith(color: Colors.white),
            ),
            const SizedBox(height: DymTokenSpace.s1),
            Text(
              offline ? l10n.feedOfflineMessage : l10n.errorLoadMessage,
              textAlign: TextAlign.center,
              style: t.body.copyWith(color: Colors.white70),
            ),
            const SizedBox(height: DymTokenSpace.s4),
            DymButton(
              label: l10n.retry,
              icon: Icons.refresh_rounded,
              expanded: false,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

/// Plein écran ou grille.
class _GridToggle extends StatelessWidget {
  const new({required this.vm});

  final FeedViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return IconButton(
      tooltip: vm.grid ? l10n.feedFullScreen : l10n.feedGrid,
      onPressed: vm.toggleGrid,
      icon: Icon(
        vm.grid ? Icons.view_day_outlined : Icons.grid_view_outlined,
        color: Colors.white,
        shadows: _shadow,
      ),
    );
  }
}

/// Puce de catégorie posée sur la vidéo.
class _DarkChip extends StatelessWidget {
  const new({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? Colors.white : Colors.black38,
        borderRadius: BorderRadius.circular(DymTokenRadius.chip),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(DymTokenRadius.chip),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              label,
              style: context.dym.text.label.copyWith(
                fontWeight: FontWeight.w600,
                color: selected ? c.textPrimary : Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GridTile extends StatelessWidget {
  const new({
    required this.content,
    required this.service,
    required this.onTap,
  });

  final ContentItem content;
  final ContentService service;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.dym.text;
    return InkWell(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ContentThumb(item: content, service: service),
          Positioned(
            left: 4,
            right: 4,
            bottom: 4,
            child: Text(
              content.caption ?? '',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: t.label.copyWith(
                color: Colors.white,
                shadows: const [Shadow(blurRadius: 4)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
