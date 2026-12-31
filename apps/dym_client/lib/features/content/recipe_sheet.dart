part of 'recipe_sheets.dart';

class _RecipeSheet extends StatefulWidget {
  const new({
    required this.service,
    required this.content,
    required this.config,
  });

  final ContentService service;
  final ContentItem content;
  final CountryConfig? config;

  @override
  State<_RecipeSheet> createState() => _RecipeSheetState();
}

class _RecipeSheetState extends State<_RecipeSheet> {
  CopilotProposal? _proposal;
  Failure? _failure;
  int? _servings;
  bool _loading = true;
  bool _adding = false;
  Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    final result = await widget.service.recipeBasket(
      widget.content,
      servings: _servings,
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      switch (result) {
        case Ok(:final value):
          _proposal = value;
          _servings = value.servings ?? _servings;
          _selected = {for (final l in value.lines) l.variantId};
        case Err(failure: final f):
          _failure = f;
      }
    });
  }

  Future<void> _setServings(int n) async {
    if (n < 1 || n == _servings) return;
    _servings = n;
    await _load();
  }

  Future<void> _add() async {
    final proposal = _proposal;
    final scope = CartScope.maybeOf(context);
    if (proposal == null || scope == null) return;
    setState(() => _adding = true);
    var count = 0;
    for (final line in proposal.lines) {
      if (!_selected.contains(line.variantId)) continue;
      final result = await scope.service.add(
        line.variantId,
        quantity: line.quantity,
      );
      if (result.isOk) {
        count++;
        widget.service.recipeAdded(widget.content, line.variantId);
      }
    }
    if (!mounted) return;
    setState(() => _adding = false);
    if (count > 0) unawaited(HapticFeedback.mediumImpact());
    Navigator.of(context).pop(count);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final proposal = _proposal;
    final servings = _servings;
    final title = widget.content.caption ?? l10n.recipeAllForIt;
    final lines = proposal?.lines ?? const <CopilotLine>[];
    final all = lines.isNotEmpty && _selected.length == lines.length;
    final total = all ? moneyOf(widget.config, proposal?.totalMinor) : null;
    final storeOf = {
      for (final s in proposal?.stores ?? const <CopilotStoreLines>[])
        for (final l in s.lines) l.variantId: s.name,
    };
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Le nombre de personnes est dans le réglage juste dessous.
            Text(
              title,
              style: t.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: DymTokenSpace.s3),
            if (servings != null)
              SizedBox(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(l10n.recipeServings(servings), style: t.body),
                    ),
                    DymQuantityStepper(
                      quantity: servings,
                      min: 1,
                      max: 50,
                      dense: true,
                      decreaseLabel: l10n.recipeServingsLess,
                      increaseLabel: l10n.recipeServingsMore,
                      onChanged: _loading ? (_) {} : _setServings,
                    ),
                  ],
                ),
              ),
            const SizedBox(height: DymTokenSpace.s2),
            Expanded(
              child: _loading && proposal == null
                  ? const Center(child: CircularProgressIndicator())
                  : _failure != null
                  ? DiscoveryState(failure: _failure, onRetry: _load)
                  : ListView(
                      children: [
                        for (final (i, line) in lines.indexed) ...[
                          if (i > 0) Divider(height: 1, color: c.hairline),
                          _RecipeLine(
                            line: line,
                            store: storeOf[line.variantId],
                            selected: _selected.contains(line.variantId),
                            price: moneyOf(widget.config, line.lineMinor),
                            image: switch (line.photoKey) {
                              final key? => widget.service.photo(key),
                              null => null,
                            },
                            locale: locale,
                            onChanged: (on) => setState(() {
                              on
                                  ? _selected.add(line.variantId)
                                  : _selected.remove(line.variantId);
                            }),
                          ),
                        ],
                        if (proposal?.missing case final missing?
                            when missing.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(
                              top: DymTokenSpace.s2,
                            ),
                            child: Text(
                              l10n.copilotMissing(missing.join(', ')),
                              style: t.label.copyWith(
                                color: c.textSecondary,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
            if (proposal != null && proposal.stores.isNotEmpty) ...[
              Divider(height: 1, color: c.hairline),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s2),
                child: Row(
                  children: [
                    Icon(
                      Icons.local_shipping_outlined,
                      size: 18,
                      color: c.textSecondary,
                    ),
                    const SizedBox(width: DymTokenSpace.s1),
                    Expanded(
                      child: Text(
                        l10n.recipeStores(proposal.stores.length),
                        style: t.label.copyWith(
                          color: c.textSecondary,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            DymButton(
              label: total != null
                  ? l10n.recipeAddLines(_selected.length, total.format())
                  : l10n.recipeAddSome(_selected.length),
              icon: Icons.add_shopping_cart_rounded,
              loading: _adding,
              onPressed: _selected.isEmpty || _loading ? null : _add,
            ),
          ],
        ),
      ),
    );
  }
}

class _RecipeLine extends StatelessWidget {
  const new({
    required this.line,
    required this.store,
    required this.selected,
    required this.price,
    required this.image,
    required this.locale,
    required this.onChanged,
  });

  final CopilotLine line;
  final String? store;
  final bool selected;
  final Money? price;
  final ImageProvider? image;
  final String locale;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final unit = [
      if (line.quantity > 1) '${line.quantity} ×',
      ?line.variantLabel,
      ?line.unitLabel?.resolve(locale),
    ].join(' ');
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!selected),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s2),
          child: Row(
            children: [
              Checkbox(
                value: selected,
                onChanged: (v) => onChanged(v ?? false),
              ),
              ProductThumb(image: image, size: 52),
              const SizedBox(width: DymTokenSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                    if (unit.isNotEmpty || store != null)
                      Text(
                        [if (unit.isNotEmpty) unit, ?store].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.label.copyWith(
                          color: c.textSecondary,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                  ],
                ),
              ),
              if (price != null)
                MoneyText(price!, size: 15, color: c.textPrimary),
            ],
          ),
        ),
      ),
    );
  }
}
