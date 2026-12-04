import 'package:dym_gallery/demo/demo_assets.dart';
import 'package:dym_gallery/raffine/raffine_common.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Page boutique : couverture, photo de profil de la vendeuse, infos,
/// « Suivre », rayons, produits avec « + » aligné sur le prix.
class RaffineStore extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Scaffold(
      backgroundColor: c.card,
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image(
                      image: DemoImages.store('etal-akossiwa'),
                      fit: BoxFit.cover,
                    ),
                  ),
                  const Positioned(
                    left: 12,
                    top: 36,
                    child: _RoundIcon(icon: Icons.arrow_back_rounded),
                  ),
                  const Positioned(
                    right: 64,
                    top: 36,
                    child: _RoundIcon(icon: Icons.search_rounded),
                  ),
                  const Positioned(
                    right: 12,
                    top: 36,
                    child: _RoundIcon(icon: Icons.ios_share_rounded),
                  ),
                  Positioned(
                    left: 20,
                    bottom: -36,
                    child: RaffineFace(
                      image: RaffineData.akossiwa,
                      size: 76,
                      ring: c.card,
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    DymButton(
                      label: 'Suivre',
                      icon: Icons.add_rounded,
                      variant: DymButtonVariant.secondary,
                      expanded: false,
                      compact: true,
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Étal d'Akossiwa", style: t.display),
                    const SizedBox(height: 4),
                    Text(
                      'Au marché · Bè · ouvert jusqu’à 19:00',
                      style: t.label.copyWith(
                        color: c.textSecondary,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const _Facts(),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const _AisleTabs(),
              Divider(color: c.hairline, height: 1),
              const SizedBox(height: 8),
              const RaffineProductRow(
                photo: 'tomates',
                name: 'Tomates',
                unit: 'le tas · environ 1 kg',
                price: 500,
                count: 2,
              ),
              const RaffineProductRow(
                photo: 'gombo',
                name: 'Gombo frais',
                unit: 'le tas',
                price: 300,
                count: 1,
                note: 'Arrivage de 6 h',
              ),
              const RaffineProductRow(
                photo: 'piment',
                name: 'Piment frais',
                unit: 'le tas',
                price: 200,
                count: 1,
              ),
              const RaffineProductRow(
                photo: 'oignons',
                name: 'Oignons',
                unit: 'le tas',
                price: 400,
              ),
              const RaffineProductRow(
                photo: 'aubergines',
                name: 'Aubergines',
                unit: 'le tas',
                price: 300,
              ),
            ],
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: RaffineMiniCart(),
          ),
        ],
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const new({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.dym.colors.card,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () {},
        child: SizedBox.square(
          dimension: 44,
          child: Icon(icon, size: 22, color: context.dym.colors.textPrimary),
        ),
      ),
    );
  }
}

class _Facts extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    Widget fact(String value, String label, {IconData? icon}) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: c.textPrimary),
                const SizedBox(width: 3),
              ],
              Text(value, style: t.price),
            ],
          ),
          const SizedBox(height: 2),
          Text(label, style: t.label.copyWith(color: c.textSecondary)),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: Border.symmetric(horizontal: BorderSide(color: c.hairline)),
      ),
      child: Row(
        children: [
          fact('4,8', '126 avis', icon: Icons.star_rounded),
          fact('35 min', 'livraison'),
          fact('6 h', 'arrivage'),
        ],
      ),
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
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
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
    );
  }
}
