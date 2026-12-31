part of 'r_home.dart';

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
