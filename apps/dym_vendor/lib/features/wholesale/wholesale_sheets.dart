part of 'wholesale_view.dart';

class _Quantity extends StatefulWidget {
  const new({required this.vm, required this.offer});

  final WholesaleViewModel vm;
  final WholesaleOffer offer;

  @override
  State<_Quantity> createState() => _QuantityState();
}

class _QuantityState extends State<_Quantity> {
  late final _quantity = TextEditingController(
    text: '${widget.offer.myQuantity ?? ''}',
  );

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return _Sheet(
      title: widget.offer.productName,
      fields: [
        Text(l10n.wholesaleQuantityHint),
        DymTextField(
          label: l10n.wholesaleQuantity,
          controller: _quantity,
          keyboardType: TextInputType.number,
          autofocus: true,
        ),
      ],
      action: l10n.wholesaleCommit,
      onConfirm: () => widget.vm.commit(widget.offer, _quantity.text),
    );
  }
}

class _NewOffer extends StatefulWidget {
  const new({required this.vm});

  final WholesaleViewModel vm;

  @override
  State<_NewOffer> createState() => _NewOfferState();
}

class _NewOfferState extends State<_NewOffer> {
  final _price = TextEditingController();
  final _min = TextEditingController();
  final _note = TextEditingController();
  List<Product> _products = const [];
  Product? _product;
  int _days = 7;

  @override
  void initState() {
    super.initState();
    unawaited(
      widget.vm.service.products().then((r) {
        if (mounted) setState(() => _products = r.valueOrNull ?? const []);
      }),
    );
  }

  @override
  void dispose() {
    _price.dispose();
    _min.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return _Sheet(
      title: l10n.wholesaleNewOffer,
      fields: [
        Wrap(
          spacing: DymTokenSpace.s2,
          runSpacing: DymTokenSpace.s1,
          children: [
            for (final p in _products)
              ChoiceChip(
                label: Text(p.name),
                selected: _product?.id == p.id,
                onSelected: (_) => setState(() => _product = p),
              ),
          ],
        ),
        DymTextField(
          label: l10n.wholesaleUnitPriceField,
          controller: _price,
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: DymTokenSpace.s4),
        DymTextField(
          label: l10n.wholesaleMinQuantity,
          controller: _min,
          keyboardType: TextInputType.number,
        ),
        Wrap(
          runSpacing: DymTokenSpace.s2,
          spacing: DymTokenSpace.s2,
          children: [
            for (final d in const [3, 7, 14])
              ChoiceChip(
                label: Text(l10n.wholesaleDays(d)),
                selected: _days == d,
                onSelected: (_) => setState(() => _days = d),
              ),
          ],
        ),
        DymTextField(label: l10n.creditNote, controller: _note),
      ],
      action: l10n.wholesalePublish,
      onConfirm: switch (_product) {
        null => null,
        final product => () => widget.vm.create(
          product: product,
          priceText: _price.text,
          minText: _min.text,
          days: _days,
          note: _note.text.trim().isEmpty ? null : _note.text.trim(),
        ),
      },
    );
  }
}

class _Sheet extends StatefulWidget {
  const new({
    required this.title,
    required this.fields,
    required this.action,
    required this.onConfirm,
  });

  final String title;
  final List<Widget> fields;
  final String action;

  /// Nul : il manque un choix, le bouton attend.
  final Future<bool> Function()? onConfirm;

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        DymTokenSpace.s4,
        0,
        DymTokenSpace.s4,
        DymTokenSpace.s4 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: context.dym.text.title),
            for (final w in widget.fields) ...[
              const SizedBox(height: DymTokenSpace.s3),
              w,
            ],
            const SizedBox(height: DymTokenSpace.s3),
            DymButton(
              label: widget.action,
              loading: _busy,
              onPressed: _busy || widget.onConfirm == null
                  ? null
                  : () async {
                      setState(() => _busy = true);
                      final ok = await widget.onConfirm!();
                      if (!context.mounted) return;
                      setState(() => _busy = false);
                      if (ok) Navigator.pop(context);
                    },
            ),
          ],
        ),
      ),
    ),
  );
}
