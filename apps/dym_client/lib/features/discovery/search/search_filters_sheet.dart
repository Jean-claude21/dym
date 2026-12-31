part of 'search_view.dart';

// ------------------------------------------------------------------ filtres

/// Écran 30 : feuille des filtres. Renvoie les filtres appliqués, ou rien.
Future<SearchFilters?> showFiltersSheet(
  BuildContext context, {
  required CountryConfig? config,
  required SearchFilters current,
}) => showModalBottomSheet<SearchFilters>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => SearchFiltersSheet(config: config, initial: current),
);

/// Contenu de la feuille des filtres (écran 30).
class SearchFiltersSheet extends StatefulWidget {
  const new({required this.config, required this.initial, super.key});

  final CountryConfig? config;
  final SearchFilters initial;

  @override
  State<SearchFiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<SearchFiltersSheet> {
  late SearchSort _sort = widget.initial.sort;
  late String? _origin = widget.initial.origin;
  late String? _category = widget.initial.categoryId;
  late bool _available = widget.initial.availableOnly;
  late final _min = TextEditingController(
    text: _text(widget.initial.minPriceMinor),
  );
  late final _max = TextEditingController(
    text: _text(widget.initial.maxPriceMinor),
  );

  Currency? get _currency => widget.config?.currency;

  String _text(int? minor) {
    final c = widget.config?.currency;
    if (minor == null || c == null) return '';
    final units = c.minorUnits;
    if (units == 0) return '$minor';
    final s = minor.toString().padLeft(units + 1, '0');
    final cut = s.length - units;
    return '${s.substring(0, cut)},${s.substring(cut)}';
  }

  int? _parse(TextEditingController controller) {
    final c = _currency;
    if (c == null || controller.text.trim().isEmpty) return null;
    return Money.parseMajor(controller.text, c);
  }

  SearchFilters get _draft => SearchFilters(
    sort: _sort,
    origin: _origin,
    categoryId: _category,
    minPriceMinor: _parse(_min),
    maxPriceMinor: _parse(_max),
    availableOnly: _available,
  );

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final config = widget.config;
    final valid = _draft.priceValid;
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: DymTokenSpace.s4, bottom: 8),
      child: Text(text, style: t.title.copyWith(fontSize: 19)),
    );
    final digits = _currency?.minorUnits ?? 0;
    final formatter = FilteringTextInputFormatter.allow(
      RegExp(digits == 0 ? r'[\d\s]' : r'[\d\s.,]'),
    );
    Widget amount(String hint, TextEditingController controller) => Expanded(
      child: DymTextField(
        label: hint,
        hint: hint,
        controller: controller,
        suffixText: _currency?.symbol,
        keyboardType: TextInputType.numberWithOptions(decimal: digits > 0),
        inputFormatters: [formatter],
        onChanged: (_) => setState(() {}),
      ),
    );
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, controller) => Column(
        children: [
          Expanded(
            child: ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.filtersTitle,
                        style: t.display.copyWith(fontSize: 30),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        _sort = SearchSort.relevance;
                        _origin = null;
                        _category = null;
                        _available = false;
                        _min.clear();
                        _max.clear();
                      }),
                      child: Text(l10n.filtersClear),
                    ),
                  ],
                ),
                label(l10n.filtersSort),
                Wrap(
                  runSpacing: DymTokenSpace.s2,
                  spacing: DymTokenSpace.s2,
                  children: [
                    for (final (sort, text) in [
                      (SearchSort.relevance, l10n.sortRelevance),
                      (SearchSort.priceAsc, l10n.sortPriceAsc),
                      (SearchSort.priceDesc, l10n.sortPriceDesc),
                    ])
                      DymFilterChip(
                        label: text,
                        selected: _sort == sort,
                        onTap: () => setState(() => _sort = sort),
                      ),
                  ],
                ),
                label(l10n.filtersOrigin),
                Wrap(
                  runSpacing: DymTokenSpace.s2,
                  spacing: DymTokenSpace.s2,
                  children: [
                    for (final origin
                        in config?.storeOrigins ?? const <StoreOriginInfo>[])
                      DymFilterChip(
                        label: origin.label.resolve(locale),
                        selected: _origin == origin.code,
                        onTap: () => setState(
                          () => _origin = _origin == origin.code
                              ? null
                              : origin.code,
                        ),
                      ),
                  ],
                ),
                label(l10n.filtersPrice),
                Row(
                  children: [
                    amount(l10n.filtersMin, _min),
                    const SizedBox(width: DymTokenSpace.s3),
                    amount(l10n.filtersMax, _max),
                  ],
                ),
                if (!valid)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      l10n.filtersPriceInvalid,
                      style: t.label.copyWith(color: c.pimentStrong),
                    ),
                  ),
                label(l10n.filtersAisle),
                Wrap(
                  runSpacing: DymTokenSpace.s2,
                  spacing: DymTokenSpace.s2,
                  children: [
                    for (final category
                        in config?.topCategories ?? const <Category>[])
                      DymFilterChip(
                        label: category.label.resolve(locale),
                        selected: _category == category.id,
                        onTap: () => setState(
                          () => _category = _category == category.id
                              ? null
                              : category.id,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: DymTokenSpace.s3),
                DymSwitchTile(
                  title: l10n.filtersAvailable,
                  value: _available,
                  onChanged: (value) => setState(() => _available = value),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: DymButton(
                label: l10n.filtersApply,
                onPressed: valid ? () => Navigator.pop(context, _draft) : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
