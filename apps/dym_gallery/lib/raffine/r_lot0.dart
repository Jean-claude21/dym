import 'package:dym_gallery/demo/demo_assets.dart';
import 'package:dym_gallery/raffine/raffine_common.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Rayon, modèle « Liste » : filtres d'origine, lignes produit identiques,
/// boutique de chaque produit, « + » aligné sur le prix.
class RaffineAisle extends StatelessWidget {
  const new({super.key});

  static const _items = [
    ('tomates', 'Tomates', "le tas · Étal d'Akossiwa", 500, 2),
    ('gombo', 'Gombo frais', "le tas · Étal d'Akossiwa", 300, 1),
    ('aubergines', 'Aubergines', 'le tas · Étal de Kodjo', 300, 0),
    ('oignons', 'Oignons', "le tas · Étal d'Akossiwa", 400, 0),
    ('piment', 'Piment frais', 'le tas · Étal de Kodjo', 200, 0),
    ('ademe', 'Adémè', 'la botte · Chez Fatou', 250, 0),
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.dym.text;
    return DymListPage(
      title: 'Légumes',
      subtitle: '24 produits dans 6 boutiques',
      onBack: () {},
      backLabel: 'Retour',
      actions: [
        IconButton(
          onPressed: () {},
          tooltip: 'Chercher dans Légumes',
          icon: const Icon(Icons.search_rounded),
        ),
      ],
      header: const _Filters(),
      floating: const RaffineMiniCart(),
      itemCount: _items.length,
      itemBuilder: (context, i) {
        final (photo, name, sub, price, count) = _items[i];
        return DymListRow(
          leading: RaffineProductPhoto(name: photo),
          title: name,
          subtitle: sub,
          detail: Text(fcfa(price), style: t.price),
          trailing: DymAddButton(
            onPressed: () {},
            count: count,
            semanticLabel: 'Ajouter $name',
          ),
          onTap: () {},
        );
      },
    );
  }
}

class _Filters extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    const filters = ['Partout', 'Au marché', 'Fait maison', 'Boutique'];
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(
          DymPageMetrics.gutter,
          0,
          DymPageMetrics.gutter,
          12,
        ),
        itemCount: filters.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final on = i == 0;
          return Material(
            color: on ? c.textPrimary : c.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(DymTokenRadius.chip),
              side: BorderSide(color: on ? c.textPrimary : c.lineStrong),
            ),
            child: InkWell(
              onTap: () {},
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Center(
                  child: Text(
                    filters[i],
                    style: t.label.copyWith(
                      fontWeight: FontWeight.w600,
                      color: on ? c.card : c.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Moi, modèle « Réglages » : profil et commande en cours, puis cinq
/// groupes titrés (décision 0025).
class RaffineMe extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    DymSettingsRow row(IconData i, String l, {String? v}) =>
        DymSettingsRow(icon: i, label: l, value: v, onTap: () {});
    return Scaffold(
      backgroundColor: c.card,
      bottomNavigationBar: const RaffineTabs(current: 4),
      body: DymSettingsPage(
        title: 'Moi',
        header: Row(
          children: [
            RaffineFace(image: DemoImages.person('awa'), size: 52),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Awa', style: t.title),
                  Text(
                    'Bè · cliente depuis octobre',
                    style: t.label.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
            TextButton(onPressed: () {}, child: const Text('Modifier')),
          ],
        ),
        groups: [
          DymSettingsGroup(
            title: 'Mes courses',
            rows: [
              row(
                Icons.receipt_long_outlined,
                'Mes commandes',
                v: '1 en cours',
              ),
              row(Icons.checklist_rounded, 'Mes courses', v: '3 listes'),
              row(Icons.favorite_border_rounded, 'Mes favoris'),
              row(Icons.place_outlined, 'Mes adresses'),
            ],
          ),
          DymSettingsGroup(
            title: 'Argent',
            rows: [
              row(
                Icons.account_balance_wallet_outlined,
                'Mon wallet',
                v: fcfa(12500),
              ),
              row(Icons.workspace_premium_outlined, 'DYM+'),
            ],
          ),
          DymSettingsGroup(
            title: 'Ensemble',
            rows: [row(Icons.groups_outlined, 'Mes espaces', v: 'Famille')],
          ),
          DymSettingsGroup(
            title: 'Créer',
            rows: [row(Icons.videocam_outlined, 'Créer et partager')],
          ),
          DymSettingsGroup(
            title: 'Réglages',
            rows: [
              row(Icons.notifications_none_rounded, 'Notifications'),
              row(Icons.language_rounded, 'Langue', v: 'Français'),
              row(Icons.data_saver_on_outlined, 'Économie de données'),
              row(Icons.help_outline_rounded, 'Aide et contact'),
            ],
          ),
        ],
        footer: Column(
          children: [
            DymSettingsRow(
              icon: Icons.logout_rounded,
              label: 'Se déconnecter',
              onTap: () {},
              destructive: true,
            ),
          ],
        ),
      ),
    );
  }
}

/// Vidéo, modèle « Plein écran » : fil, auteur, produits de la vidéo et
/// « Tout pour la recette » à portée du pouce.
class RaffineVideo extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.dym.text;
    const white = Colors.white;
    Widget side(IconData i, String n) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        children: [
          Icon(i),
          Text(n, style: t.label.copyWith(color: white, fontSize: 12)),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: Colors.black,
      bottomNavigationBar: const RaffineTabs(current: 2),
      body: DymImmersivePage(
        background: Image(
          image: DemoImages.store('cour-esi'),
          fit: BoxFit.cover,
        ),
        top: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final (i, l) in ['Composer', 'Vidéos', 'Recettes'].indexed)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(
                  children: [
                    Text(
                      l,
                      style: t.body.copyWith(
                        color: i == 1 ? white : white.withValues(alpha: 0.7),
                        fontWeight: i == 1 ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: 20,
                      height: 2,
                      color: i == 1 ? white : Colors.transparent,
                    ),
                  ],
                ),
              ),
          ],
        ),
        side: Column(
          children: [
            side(Icons.favorite_border_rounded, '1,2 k'),
            side(Icons.chat_bubble_outline_rounded, '48'),
            side(Icons.bookmark_border_rounded, 'Garder'),
            side(Icons.ios_share_rounded, 'Partager'),
          ],
        ),
        bottom: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                RaffineFace(image: RaffineData.esi, size: 32),
                const SizedBox(width: 8),
                Text(
                  "Les jus d'Esi",
                  style: t.body.copyWith(
                    color: white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Contenu rémunéré',
                  style: t.label.copyWith(
                    color: white.withValues(alpha: 0.8),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(right: 56),
              child: Text(
                'Mon bissap au gingembre, pour 6 personnes',
                style: t.body.copyWith(color: white),
              ),
            ),
            const SizedBox(height: 12),
            DymButton(
              label: 'Tout pour la recette · ${fcfa(1850)}',
              icon: Icons.shopping_bag_outlined,
              onPressed: () {},
            ),
          ],
        ),
      ),
    );
  }
}
