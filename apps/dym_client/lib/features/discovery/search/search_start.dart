part of 'search_view.dart';

/// Avant la saisie : rayons en photos, un toucher lance la recherche.
class _Start extends StatelessWidget {
  const new({required this.viewModel});

  final SearchViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final vm = viewModel;
    final aisles = vm.aisles;
    if (aisles.isEmpty && vm.history.isEmpty && vm.popular.isEmpty) {
      return _Message(text: l10n.searchPrompt);
    }
    Widget chips(Iterable<Widget> children) => Padding(
      padding: const EdgeInsets.only(top: DymTokenSpace.s2),
      child: Wrap(
        spacing: DymTokenSpace.s2,
        // Les pastilles portent déjà leur zone de toucher de 48.
        children: [...children],
      ),
    );
    final section = t.body.copyWith(fontWeight: FontWeight.w600);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        DymLayout.gutter(context),
        DymTokenSpace.s4,
        DymLayout.gutter(context),
        DymTokenSpace.s4,
      ),
      children: [
        // Ses recherches récentes d'abord : la plupart se répètent.
        if (vm.history.isNotEmpty) ...[
          Row(
            children: [
              Expanded(child: Text(l10n.searchRecent, style: section)),
              TextButton(
                onPressed: vm.forgetHistory,
                child: Text(l10n.searchHistoryClear),
              ),
            ],
          ),
          chips([
            for (final h in vm.history)
              ActionChip(
                avatar: Icon(switch (h.source) {
                  SearchSource.voice => Icons.mic_rounded,
                  SearchSource.photo => Icons.photo_camera_rounded,
                  SearchSource.text => Icons.history_rounded,
                }, color: c.brandDeep),
                label: Text(h.query),
                onPressed: () => vm.searchFor(h.query, SearchSource.text),
              ),
          ]),
          const SizedBox(height: DymTokenSpace.s4),
        ],
        if (vm.popular.isNotEmpty) ...[
          Text(l10n.homePopular, style: section),
          chips([
            for (final name in vm.popular)
              ActionChip(
                avatar: Icon(Icons.trending_up_rounded, color: c.brandDeep),
                label: Text(name),
                onPressed: () => vm.searchFor(name, SearchSource.text),
              ),
          ]),
          const SizedBox(height: DymTokenSpace.s4),
        ],
        if (aisles.isNotEmpty) Text(l10n.homeAisles, style: section),
        for (final (i, aisle) in aisles.indexed) ...[
          if (i > 0) Divider(height: 1, color: c.hairline),
          InkWell(
            onTap: () => viewModel.searchFor(
              aisle.label.resolve(locale),
              SearchSource.text,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 60),
              child: Row(
                children: [
                  ClipOval(
                    child: Container(
                      width: 44,
                      height: 44,
                      color: c.tintVertTendre,
                      padding: const EdgeInsets.all(4),
                      child: Image(
                        image:
                            DymIllustrations.aisle(aisle.icon) ??
                            DymIllustrations.storeOpened,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: DymTokenSpace.s3),
                  Expanded(
                    child: Text(aisle.label.resolve(locale), style: t.body),
                  ),
                  Icon(Icons.chevron_right_rounded, color: c.textSecondary),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const new({required this.text, this.busy = false});

  final String text;
  final bool busy;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(DymTokenSpace.s5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (busy) ...[
            const CircularProgressIndicator(),
            const SizedBox(height: DymTokenSpace.s3),
          ],
          Text(
            text,
            textAlign: TextAlign.center,
            style: context.dym.text.body.copyWith(
              color: context.dym.colors.textSecondary,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Choix de la source d'une photo, puis recherche (72).
Future<void> _choosePhoto(BuildContext context, SearchViewModel vm) async {
  final l10n = DymLocalizations.of(context);
  final source = await showModalBottomSheet<PhotoSource>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            minTileHeight: 56,
            leading: const Icon(Icons.photo_camera_rounded),
            title: Text(l10n.photoTake),
            onTap: () => Navigator.of(sheet).pop(PhotoSource.camera),
          ),
          ListTile(
            minTileHeight: 56,
            leading: const Icon(Icons.photo_library_rounded),
            title: Text(l10n.photoFromGallery),
            onTap: () => Navigator.of(sheet).pop(PhotoSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source != null) await vm.searchPhoto(source);
}

/// Écoute (71), puis recherche du texte entendu.
Future<void> _openVoice(BuildContext context, SearchViewModel vm) async {
  final ai = vm.ai;
  if (ai == null) return;
  final chosen = await Navigator.of(context).push<(String, SearchSource)>(
    MaterialPageRoute(
      builder: (route) => VoiceSearchView(
        service: ai,
        onBack: () => Navigator.of(route).pop(),
        onSearch: (text, source) => Navigator.of(route).pop((text, source)),
      ),
    ),
  );
  if (chosen case (final text, final source)) {
    await vm.searchFor(text, source);
  }
}

/// Complétions pendant la saisie.
class _Suggestions extends StatelessWidget {
  const new({required this.viewModel});

  final SearchViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final vm = viewModel;
    return Semantics(
      label: l10n.searchSuggestions,
      container: true,
      child: SizedBox(
        height: 56,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(
            horizontal: DymLayout.gutter(context),
            vertical: DymTokenSpace.s1,
          ),
          children: [
            for (final s in vm.suggestions)
              Padding(
                padding: const EdgeInsets.only(right: DymTokenSpace.s2),
                child: ActionChip(
                  avatar: Icon(
                    s.isCategory
                        ? Icons.category_rounded
                        : Icons.north_west_rounded,
                    color: c.brandDeep,
                  ),
                  label: Text(s.label.resolve(locale)),
                  onPressed: () =>
                      vm.searchFor(s.label.resolve(locale), SearchSource.text),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// En-tête « D'après ta photo : … » (72).
class _PhotoHeader extends StatelessWidget {
  const new({
    required this.bytes,
    required this.query,
    required this.onEdit,
    required this.onNewPhoto,
  });

  final Uint8List bytes;
  final String query;
  final VoidCallback onEdit;
  final VoidCallback onNewPhoto;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: DymTokenSpace.s1),
      child: Wrap(
        spacing: DymTokenSpace.s3,
        runSpacing: DymTokenSpace.s2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(DymTokenRadius.tile),
            child: SizedBox.square(
              dimension: 72,
              child: bytes.isEmpty
                  ? ColoredBox(
                      color: c.tintVertTendre,
                      child: Icon(
                        Icons.photo_camera_rounded,
                        color: c.brandDeep,
                      ),
                    )
                  : Image.memory(
                      bytes,
                      fit: BoxFit.cover,
                      semanticLabel: l10n.photoSearchYourPhoto,
                    ),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 240),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.photoSearchFrom, style: t.label),
                Text(
                  query,
                  style: t.display.copyWith(fontSize: 24, color: c.brandDeep),
                ),
                TextButton(
                  onPressed: onEdit,
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  child: Text(l10n.photoSearchEdit),
                ),
              ],
            ),
          ),
          DymButton(
            label: l10n.photoSearchNew,
            icon: Icons.photo_camera_rounded,
            variant: DymButtonVariant.secondary,
            compact: true,
            expanded: false,
            onPressed: onNewPhoto,
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatefulWidget {
  const new({required this.viewModel, this.initial = ''});

  final SearchViewModel viewModel;
  final String initial;

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final vm = widget.viewModel;
    // Texte posé par la voix, la photo, l'historique ou une suggestion.
    if (_controller.text != vm.text) {
      _controller.value = TextEditingValue(
        text: vm.text,
        selection: TextSelection.collapsed(offset: vm.text.length),
      );
    }
    final clear = _controller.text.isEmpty
        ? null
        : IconButton(
            tooltip: l10n.searchClear,
            onPressed: () {
              _controller.clear();
              vm.setText('');
              setState(() {});
            },
            icon: const Icon(Icons.cancel_rounded),
          );
    return TextField(
      controller: _controller,
      autofocus: widget.initial.isEmpty,
      textInputAction: TextInputAction.search,
      onChanged: vm.setText,
      onSubmitted: (_) => vm.submitTyped(),
      style: context.dym.text.body.copyWith(fontSize: 18),
      decoration: InputDecoration(
        hintText: l10n.searchHint,
        filled: true,
        fillColor: c.card,
        prefixIcon: Icon(Icons.search_rounded, color: c.textSecondary),
        suffixIcon: !vm.aiEnabled
            ? clear
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ?clear,
                  IconButton(
                    tooltip: l10n.voiceSearchAction,
                    onPressed: () => _openVoice(context, vm),
                    icon: Icon(Icons.mic_rounded, color: c.brandDeep),
                  ),
                  IconButton(
                    tooltip: l10n.photoSearchAction,
                    onPressed: () => _choosePhoto(context, vm),
                    icon: Icon(Icons.photo_camera_rounded, color: c.brandDeep),
                  ),
                ],
              ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DymTokenRadius.chip),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
      ),
    );
  }
}
