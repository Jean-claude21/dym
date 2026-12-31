part of 'chat_views.dart';

/// Produit proposé au partage (écran 62).
class ShareableProduct {
  const new({required this.id, required this.name, this.detail, this.photo});

  final String id;
  final String name;

  /// Unité et prix, déjà formatés.
  final String? detail;
  final ImageProvider? photo;
}

/// Feuille « Partager un produit » : un ou plusieurs produits cochés
/// (« panier proposé »). Renvoie les identifiants choisis.
Future<List<String>?> showProductShareSheet(
  BuildContext context,
  List<ShareableProduct> products, {
  String? searchLabel,
}) => showModalBottomSheet<List<String>>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  backgroundColor: context.dym.colors.card,
  constraints: const BoxConstraints(maxWidth: DymTokenLayout.formMax),
  builder: (_) =>
      ProductShareSheet(products: products, searchLabel: searchLabel),
);

/// Contenu de la feuille de partage (recherche, sélection multiple).
class ProductShareSheet extends StatefulWidget {
  const new({required this.products, super.key, this.searchLabel});

  final List<ShareableProduct> products;

  /// Libellé du champ de recherche (par défaut : « mes produits »).
  final String? searchLabel;

  @override
  State<ProductShareSheet> createState() => _ProductShareSheetState();
}

class _ProductShareSheetState extends State<ProductShareSheet> {
  String _query = '';
  final _picked = <String>[];

  void _toggle(String id) => setState(() {
    if (!_picked.remove(id)) _picked.add(id);
  });

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final q = _query.trim().toLowerCase();
    final shown = [
      for (final p in widget.products)
        if (q.isEmpty || p.name.toLowerCase().contains(q)) p,
    ];
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: DymTokenSpace.s3),
              child: Text(
                l10n.chatShareProduct,
                style: t.title.copyWith(fontSize: 24),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(DymTokenSpace.s3),
              child: DymTextField(
                label: widget.searchLabel ?? l10n.chatSearchProducts,
                icon: Icons.search_rounded,
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? Center(
                      child: Text(
                        l10n.chatNoProducts,
                        style: t.body.copyWith(color: c.textSecondary),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: DymTokenSpace.s2,
                      ),
                      children: [
                        for (final p in shown)
                          _ShareRow(
                            product: p,
                            picked: _picked.contains(p.id),
                            onTap: () => _toggle(p.id),
                          ),
                      ],
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(DymTokenSpace.s3),
              child: DymButton(
                label: _picked.isEmpty
                    ? l10n.chatShare
                    : l10n.chatShareSelected(_picked.length),
                icon: Icons.send_rounded,
                onPressed: _picked.isEmpty
                    ? null
                    : () => Navigator.pop(context, List.of(_picked)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShareRow extends StatelessWidget {
  const new({required this.product, required this.picked, required this.onTap});

  final ShareableProduct product;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final p = product;
    return Padding(
      padding: const EdgeInsets.only(bottom: DymTokenSpace.s1),
      child: Material(
        color: picked ? c.muted : Colors.transparent,
        borderRadius: BorderRadius.circular(DymTokenRadius.tile),
        child: InkWell(
          borderRadius: BorderRadius.circular(DymTokenRadius.tile),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(DymTokenSpace.s1),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(DymTokenRadius.chip),
                  child: SizedBox(
                    width: 64,
                    height: 64,
                    child: p.photo == null
                        ? _leaf(c)
                        : Image(
                            image: p.photo!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => _leaf(c),
                          ),
                  ),
                ),
                const SizedBox(width: DymTokenSpace.s2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name, style: t.title.copyWith(fontSize: 17)),
                      if (p.detail case final d?)
                        Text(d, style: t.body.copyWith(color: c.brandDeep)),
                    ],
                  ),
                ),
                Checkbox(
                  value: picked,
                  onChanged: (_) => onTap(),
                  activeColor: c.brand,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
