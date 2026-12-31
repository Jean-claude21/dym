import 'package:dym_gallery/demo/demo_assets.dart';
import 'package:dym_gallery/raffine/raffine_common.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

part 'r_home_shop.dart';

/// Accueil complet de la cliente, dans l'ordre de PARCOURS.md §4.1 :
/// commande en cours, recherche, stories, « Qu'est-ce qu'on mange ? »,
/// racheter, arrivages du matin, boutiques près de toi.
class RaffineHome extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return Scaffold(
      backgroundColor: c.card,
      bottomNavigationBar: const RaffineTabs(current: 0),
      body: DymShowcasePage(
        eyebrow: const _DeliveryLine(),
        title: 'Bonjour Awa',
        actions: [
          IconButton(
            onPressed: () {},
            tooltip: 'Boîte de réception · 2 non lus',
            icon: Badge(
              label: const Text('2'),
              backgroundColor: c.brand,
              textColor: c.onBrand,
              child: const Icon(Icons.inbox_outlined),
            ),
          ),
        ],
        header: const _Search(),
        floating: const RaffineMiniCart(),
        blocks: const [
          _OrderInProgress(),
          DymShowcaseBlock(bleed: true, child: _Stories()),
          _WhatToEat(),
          DymShowcaseBlock(
            title: 'Racheter',
            actionLabel: 'Mes courses',
            bleed: true,
            child: _Rebuy(),
          ),
          DymShowcaseBlock(
            title: 'Arrivages du matin',
            subtitle: 'Ce qui vient d’arriver chez tes boutiques',
            bleed: true,
            child: _Arrivals(),
          ),
          DymShowcaseBlock(
            title: 'Boutiques près de toi',
            actionLabel: 'Carte',
            bleed: true,
            child: _Stores(),
          ),
        ],
      ),
    );
  }
}

class _DeliveryLine extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return InkWell(
      onTap: () {},
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.place_outlined, size: 16, color: c.brand),
          const SizedBox(width: 4),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Livraison à '),
                TextSpan(
                  text: 'Bè',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const TextSpan(text: ' · 35 min'),
              ],
            ),
            style: t.label.copyWith(color: c.textSecondary),
          ),
          Icon(Icons.expand_more_rounded, size: 18, color: c.textSecondary),
        ],
      ),
    );
  }
}

class _Search extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        height: 48,
        padding: const EdgeInsets.only(left: 14),
        decoration: BoxDecoration(
          color: c.muted,
          borderRadius: BorderRadius.circular(DymTokenRadius.field),
        ),
        child: Row(
          children: [
            Icon(Icons.search_rounded, color: c.textSecondary, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Tomates, gari, jus maison…',
                style: t.body.copyWith(color: c.textSecondary),
              ),
            ),
            IconButton(
              onPressed: () {},
              tooltip: 'Chercher par la voix',
              icon: Icon(Icons.mic_none_rounded, color: c.textPrimary),
            ),
            IconButton(
              onPressed: () {},
              tooltip: 'Chercher par photo',
              icon: Icon(Icons.photo_camera_outlined, color: c.textPrimary),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderInProgress extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: c.hairline),
          borderRadius: BorderRadius.circular(DymTokenRadius.card),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  RaffineFace(image: RaffineData.fatou, size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ta commande est en route',
                          style: t.body.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Chez Fatou · arrivée vers 13:40',
                          style: t.label.copyWith(color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: c.textSecondary),
                ],
              ),
              const SizedBox(height: 14),
              const _Steps(done: 3, total: 4),
              const SizedBox(height: 14),
              Row(
                children: [
                  Text('Code de remise', style: t.label),
                  const SizedBox(width: 8),
                  Text(
                    '4 8 2 1',
                    style: t.price.copyWith(color: c.brand, letterSpacing: 1.5),
                  ),
                  const Spacer(),
                  DymButton(
                    label: 'Appeler',
                    icon: Icons.call_outlined,
                    variant: DymButtonVariant.secondary,
                    expanded: false,
                    compact: true,
                    onPressed: () {},
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const new({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: Container(
              height: 4,
              decoration: BoxDecoration(
                color: i < done ? c.brand : c.hairline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Stories extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final stories = [
      (RaffineData.akossiwa, 'Akossiwa', true),
      (RaffineData.esi, 'Esi', true),
      (RaffineData.fatou, 'Fatou', true),
      (RaffineData.kodjo, 'Kodjo', false),
      (RaffineData.yawa, 'Yawa', false),
    ];
    return SizedBox(
      height: 108,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: stories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 4),
        itemBuilder: (context, i) {
          final (image, name, unseen) = stories[i];
          return DymStoryAvatar(
            image: image,
            label: name,
            unseen: unseen,
            onTap: () {},
          );
        },
      ),
    );
  }
}

class _WhatToEat extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    const ink = Color(0xFF674832);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: c.tintPeche,
          borderRadius: BorderRadius.circular(DymTokenRadius.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Qu'est-ce qu'on mange ?", style: t.title),
            const SizedBox(height: 4),
            Text(
              'Dis ce que tu veux cuisiner : DYM compose le panier chez tes '
              'boutiques.',
              style: t.body.copyWith(color: ink),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final dish in [
                  'Sauce gombo',
                  'Poisson braisé',
                  'Jus de bissap',
                ])
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(DymTokenRadius.chip),
                    ),
                    child: Text(dish, style: t.label),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            DymButton(
              label: 'Composer mon panier',
              icon: Icons.auto_awesome_outlined,
              onPressed: () {},
            ),
          ],
        ),
      ),
    );
  }
}
