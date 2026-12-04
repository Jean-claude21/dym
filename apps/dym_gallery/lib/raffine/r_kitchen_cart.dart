import 'package:dym_gallery/raffine/raffine_common.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Cuisine : on dit ce qu'on veut cuisiner, DYM compose le panier chez les
/// boutiques proches.
class RaffineKitchen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final ingredients = [
      ('gombo', 'Gombo frais', 'le tas', 300, RaffineData.akossiwa),
      ('tomates', 'Tomates', 'le tas', 500, RaffineData.akossiwa),
      ('piment', 'Piment frais', 'le tas', 200, RaffineData.akossiwa),
      ('poisson-fume', 'Poisson fumé', 'la pièce', 1500, RaffineData.fatou),
      ('huile-rouge', 'Huile rouge', '50 cl', 900, RaffineData.fatou),
    ];
    return Scaffold(
      backgroundColor: c.card,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Text('Cuisine', style: t.display),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Text(
                'Dis ce que tu veux préparer, on trouve tout près de toi.',
                style: t.body.copyWith(color: c.textSecondary),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                height: 52,
                padding: const EdgeInsets.only(left: 14),
                decoration: BoxDecoration(
                  border: Border.all(color: c.brand, width: 1.5),
                  borderRadius: BorderRadius.circular(DymTokenRadius.field),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Sauce gombo pour 4',
                        style: t.body.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    IconButton(
                      onPressed: () {},
                      tooltip: 'Dicter',
                      icon: Icon(Icons.mic_none_rounded, color: c.brand),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Sauce gombo · 4 personnes', style: t.title),
                        const SizedBox(height: 2),
                        Text(
                          '5 produits · 2 boutiques · prêt en 1 h',
                          style: t.label.copyWith(color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  TextButton(onPressed: () {}, child: const Text('Modifier')),
                ],
              ),
            ),
            const SizedBox(height: 8),
            for (final (photo, name, unit, price, face) in ingredients)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    RaffineProductPhoto(name: photo, size: 56),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: t.body.copyWith(fontWeight: FontWeight.w600),
                          ),
                          Row(
                            children: [
                              RaffineFace(image: face, size: 18),
                              const SizedBox(width: 6),
                              Text(
                                unit,
                                style: t.label.copyWith(color: c.textSecondary),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Text(fcfa(price), style: t.price),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                padding: const EdgeInsets.only(top: 14),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: c.hairline)),
                ),
                child: Row(
                  children: [
                    Text('Total des produits', style: t.body),
                    const Spacer(),
                    Text(fcfa(3400), style: t.price.copyWith(fontSize: 18)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: DymButton(
                label: 'Tout ajouter au panier',
                onPressed: () {},
              ),
            ),
            const SizedBox(height: 32),
            const RaffineSection(title: 'Idées pour ce soir'),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: 4,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) => OutlinedButton(
                  onPressed: () {},
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.textPrimary,
                    side: BorderSide(color: c.hairline),
                    minimumSize: const Size(48, 44),
                  ),
                  child: Text(
                    const [
                      'Poisson braisé',
                      'Riz gras',
                      'Pâte et sauce',
                      'Salade de fruits',
                    ][i],
                    style: t.label.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const RaffineTabs(current: 2),
    );
  }
}

/// Panier, modèle « Tunnel » : regroupé par boutique avec la vendeuse,
/// livraison, quand, paiement dans le même écran ; un seul bouton en bas.
class RaffineCart extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Scaffold(
      backgroundColor: c.card,
      bottomNavigationBar: const RaffineTabs(current: 3),
      body: DymFlowPage(
        title: 'Panier',
        subtitle: '6 articles · 2 boutiques · une seule livraison',
        actions: [
          IconButton(
            onPressed: () {},
            tooltip: 'Enregistrer dans Mes courses',
            icon: const Icon(Icons.bookmark_border_rounded),
          ),
        ],
        action: DymBottomAction(
          label: 'Commander · ${fcfa(4200)}',
          onPressed: () {},
        ),
        children: [
          _StoreGroup(
            face: RaffineData.akossiwa,
            name: "Étal d'Akossiwa",
            meta: 'Au marché · prête vers 13:15',
            lines: const [
              ('tomates', 'Tomates', 'le tas', 500, 2),
              ('gombo', 'Gombo frais', 'le tas', 300, 1),
              ('piment', 'Piment frais', 'le tas', 200, 1),
            ],
          ),
          const SizedBox(height: 12),
          _StoreGroup(
            face: RaffineData.esi,
            name: "Les jus d'Esi",
            meta: 'Fait maison · prête vers 13:20',
            lines: const [('bissap', 'Jus de bissap', '1 L', 1000, 2)],
          ),
          const SizedBox(height: 28),
          const DymFormSection(
            title: 'Livraison',
            child: _Choice(
              icon: Icons.place_outlined,
              title: 'Maison · Bè',
              detail: 'Portail bleu après la pharmacie',
            ),
          ),
          const DymFormSection(
            title: 'Quand',
            child: _Choice(
              icon: Icons.schedule_rounded,
              title: 'Dès que possible',
              detail: 'Vers 13:40',
            ),
          ),
          const DymFormSection(
            title: 'Paiement',
            child: _Choice(
              icon: Icons.payments_outlined,
              title: 'Cash à la livraison',
              detail: 'Mobile Money et wallet possibles',
            ),
          ),
          _Line(label: 'Produits', value: fcfa(3500)),
          _Line(label: 'Livraison · 35 min', value: fcfa(700)),
          const SizedBox(height: 8),
          Divider(color: c.hairline, height: 1),
          const SizedBox(height: 8),
          _Line(label: 'Total', value: fcfa(4200), strong: true),
          const SizedBox(height: 8),
          Text(
            'Si un produit manque, la boutique propose un équivalent au même '
            'prix.',
            style: t.label.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const new({required this.icon, required this.title, required this.detail});

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return InkWell(
      onTap: () {},
      borderRadius: BorderRadius.circular(DymTokenRadius.card),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        decoration: BoxDecoration(
          border: Border.all(color: c.hairline),
          borderRadius: BorderRadius.circular(DymTokenRadius.card),
        ),
        child: Row(
          children: [
            Icon(icon, color: c.textPrimary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: t.body.copyWith(fontWeight: FontWeight.w600),
                  ),
                  Text(detail, style: t.label.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
            Text(
              'Changer',
              style: t.label.copyWith(
                color: c.brand,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}

class _StoreGroup extends StatelessWidget {
  const new({
    required this.face,
    required this.name,
    required this.meta,
    required this.lines,
  });

  final ImageProvider face;
  final String name;
  final String meta;
  final List<(String, String, String, int, int)> lines;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Padding(
      padding: EdgeInsets.zero,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: c.hairline),
          borderRadius: BorderRadius.circular(DymTokenRadius.card),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
              child: Row(
                children: [
                  RaffineFace(image: face, size: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: t.body.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          meta,
                          style: t.label.copyWith(color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Divider(color: c.hairline, height: 1),
            for (final (photo, product, unit, price, qty) in lines)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                child: Row(
                  children: [
                    RaffineProductPhoto(name: photo, size: 52),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product,
                            style: t.body.copyWith(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '$unit · ${fcfa(price * qty)}',
                            style: t.label.copyWith(color: c.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    _Stepper(qty: qty),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const new({required this.qty});

  final int qty;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    Widget button(IconData icon, String label) => IconButton(
      onPressed: () {},
      tooltip: label,
      icon: Icon(icon, size: 20, color: c.brand),
    );
    return Container(
      height: 40,
      decoration: BoxDecoration(
        border: Border.all(color: c.hairline),
        borderRadius: BorderRadius.circular(DymTokenRadius.button),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(Icons.remove_rounded, 'Retirer un'),
          Text('$qty', style: t.price.copyWith(fontSize: 15)),
          button(Icons.add_rounded, 'Ajouter un'),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const new({required this.label, required this.value, this.strong = false});

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(
            label,
            style: strong
                ? t.body.copyWith(fontWeight: FontWeight.w700)
                : t.body.copyWith(color: c.textSecondary),
          ),
          const Spacer(),
          Text(value, style: strong ? t.price.copyWith(fontSize: 18) : t.body),
        ],
      ),
    );
  }
}
