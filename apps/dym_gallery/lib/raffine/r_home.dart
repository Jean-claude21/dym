import 'package:dym_gallery/demo/demo_assets.dart';
import 'package:dym_gallery/raffine/raffine_common.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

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
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.only(bottom: 88),
              children: const [
                _Header(),
                _Search(),
                SizedBox(height: 16),
                _OrderInProgress(),
                SizedBox(height: 24),
                _Stories(),
                SizedBox(height: 24),
                _WhatToEat(),
                SizedBox(height: 32),
                RaffineSection(title: 'Racheter', action: 'Mes listes'),
                _Rebuy(),
                SizedBox(height: 32),
                RaffineSection(
                  title: 'Arrivages du matin',
                  subtitle: 'Ce qui vient d’arriver chez tes boutiques',
                ),
                _Arrivals(),
                SizedBox(height: 32),
                RaffineSection(title: 'Boutiques près de toi', action: 'Carte'),
                _Stores(),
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
      ),
      bottomNavigationBar: const RaffineTabs(current: 0),
    );
  }
}

class _Header extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 8, 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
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
                      Icon(
                        Icons.expand_more_rounded,
                        size: 18,
                        color: c.textSecondary,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text('Bonjour Awa', style: t.display),
              ],
            ),
          ),
          IconButton(
            onPressed: () {},
            tooltip: 'Notifications',
            icon: Badge(
              smallSize: 8,
              backgroundColor: c.brand,
              child: const Icon(Icons.notifications_none_rounded),
            ),
          ),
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

class _Rebuy extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final items = [
      ('tomates', 'Tomates', 'le tas', 500, 'Akossiwa'),
      ('gari', 'Gari', 'le bol', 600, 'Fatou'),
      ('bissap', 'Jus de bissap', '1 L', 1000, 'Esi'),
      ('oignons', 'Oignons', 'le tas', 400, 'Akossiwa'),
    ];
    return SizedBox(
      height: 248,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final (photo, name, unit, price, store) = items[i];
          return SizedBox(
            width: 148,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RaffineProductPhoto(name: photo, size: 148),
                const SizedBox(height: 8),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.body.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  '$unit · $store',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.label.copyWith(color: c.textSecondary),
                ),
                const Spacer(),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        fcfa(price),
                        maxLines: 1,
                        style: t.price.copyWith(fontSize: 15),
                      ),
                    ),
                    Transform.translate(
                      offset: const Offset(6, 0),
                      child: DymAddButton(
                        onPressed: () {},
                        semanticLabel: 'Ajouter $name',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Arrivals extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final items = [
      (RaffineData.akossiwa, 'gombo', 'Gombo frais', "Étal d'Akossiwa", '6 h'),
      (RaffineData.fatou, 'poisson-fume', 'Poisson fumé', 'Chez Fatou', '7 h'),
      (RaffineData.esi, 'pack-jus', 'Jus du jour', "Les jus d'Esi", '8 h'),
    ];
    return Column(
      children: [
        for (final (face, photo, product, store, hour) in items)
          InkWell(
            onTap: () {},
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    height: 64,
                    child: Stack(
                      children: [
                        RaffineProductPhoto(name: photo, size: 60),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: RaffineFace(
                            image: face,
                            size: 26,
                            ring: c.card,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product,
                          style: t.body.copyWith(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          store,
                          style: t.label.copyWith(color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'Arrivé à $hour',
                    style: t.label.copyWith(
                      color: c.brand,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Stores extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _StoreCard(
          cover: DemoImages.store('cour-esi'),
          face: RaffineData.esi,
          name: "Les jus d'Esi",
          meta: 'Fait maison · Tokoin',
          rating: '4,9',
          time: '25 min',
          sponsored: true,
        ),
        const SizedBox(height: 20),
        _StoreCard(
          cover: DemoImages.store('etal-akossiwa'),
          face: RaffineData.akossiwa,
          name: "Étal d'Akossiwa",
          meta: 'Au marché · Bè · ouvert jusqu’à 19:00',
          rating: '4,8',
          time: '35 min',
        ),
      ],
    );
  }
}

class _StoreCard extends StatelessWidget {
  const new({
    required this.cover,
    required this.face,
    required this.name,
    required this.meta,
    required this.rating,
    required this.time,
    this.sponsored = false,
  });

  final ImageProvider cover;
  final ImageProvider face;
  final String name;
  final String meta;
  final String rating;
  final String time;
  final bool sponsored;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: InkWell(
        onTap: () {},
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(DymTokenRadius.card),
                  child: AspectRatio(
                    aspectRatio: 16 / 8,
                    child: Image(image: cover, fit: BoxFit.cover),
                  ),
                ),
                if (sponsored)
                  Positioned(
                    left: 10,
                    top: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'À la une · Sponsorisé',
                        style: t.label.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                Positioned(
                  left: 12,
                  bottom: -22,
                  child: RaffineFace(image: face, size: 48, ring: c.card),
                ),
              ],
            ),
            const SizedBox(height: 28),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: t.body.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        meta,
                        style: t.label.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.star_rounded,
                          size: 16,
                          color: c.textPrimary,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          rating,
                          style: t.label.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    Text(time, style: t.label.copyWith(color: c.textSecondary)),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
