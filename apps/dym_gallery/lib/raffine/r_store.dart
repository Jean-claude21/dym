import 'package:dym_gallery/demo/demo_assets.dart';
import 'package:dym_gallery/raffine/raffine_common.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Page boutique, modèle « Fiche » : couverture, portrait de la vendeuse,
/// faits, rayons de la boutique, produits avec « + » aligné sur le prix.
class RaffineStore extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return DymDetailPage(
      cover: DemoImages.store('etal-akossiwa'),
      portrait: RaffineData.akossiwa,
      onBack: () {},
      backLabel: 'Retour',
      coverActions: [
        DymRoundIconButton(
          icon: Icons.chat_bubble_outline_rounded,
          tooltip: 'Écrire à Akossiwa',
          onPressed: () {},
        ),
        DymRoundIconButton(
          icon: Icons.ios_share_rounded,
          tooltip: 'Partager',
          onPressed: () {},
        ),
      ],
      headerAction: DymButton(
        label: 'Suivre',
        icon: Icons.add_rounded,
        variant: DymButtonVariant.secondary,
        expanded: false,
        compact: true,
        onPressed: () {},
      ),
      title: "Étal d'Akossiwa",
      meta: 'Au marché · Bè · ouvert jusqu’à 19:00',
      facts: const [
        DymFact(value: '4,8', label: '126 avis', icon: Icons.star_rounded),
        DymFact(value: '35 min', label: 'livraison'),
        DymFact(value: '6 h', label: 'arrivage'),
      ],
      floating: const RaffineMiniCart(),
      children: const [
        _AisleTabs(),
        SizedBox(height: 8),
        RaffineProductRow(
          photo: 'tomates',
          name: 'Tomates',
          unit: 'le tas · environ 1 kg',
          price: 500,
          count: 2,
        ),
        RaffineProductRow(
          photo: 'gombo',
          name: 'Gombo frais',
          unit: 'le tas',
          price: 300,
          count: 1,
          note: 'Arrivé ce matin à 6 h',
        ),
        RaffineProductRow(
          photo: 'piment',
          name: 'Piment frais',
          unit: 'le tas',
          price: 200,
          count: 1,
        ),
        RaffineProductRow(
          photo: 'oignons',
          name: 'Oignons',
          unit: 'le tas',
          price: 400,
        ),
        RaffineProductRow(
          photo: 'aubergines',
          name: 'Aubergines',
          unit: 'le tas',
          price: 300,
        ),
      ],
    );
  }
}

class _AisleTabs extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    const aisles = ['Légumes', 'Épices', 'Tubercules', 'Fruits'];
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.hairline)),
      ),
      child: SizedBox(
        height: 44,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
            horizontal: DymPageMetrics.gutter,
          ),
          itemCount: aisles.length,
          separatorBuilder: (_, _) => const SizedBox(width: 24),
          itemBuilder: (context, i) {
            final active = i == 0;
            return Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  aisles[i],
                  style: t.body.copyWith(
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active ? c.textPrimary : c.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  height: 2,
                  width: 28,
                  color: active ? c.brand : Colors.transparent,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
