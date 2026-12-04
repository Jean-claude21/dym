import 'package:dym_gallery/demo/demo_assets.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Direction « Raffinée » (décision 0024) : écrans de démonstration construits
/// avec dym_ui pour juger le rendu réel avant la refonte. Données de la
/// galerie uniquement (outil interne) : ces écrans ne sont branchés sur rien.
abstract final class RaffineData {
  static final AssetImage akossiwa = DemoImages.person('akossiwa');
  static final AssetImage esi = DemoImages.person('esi');
  static final AssetImage fatou = DemoImages.person('awa');
  static final AssetImage kodjo = DemoImages.person('kodjo');
  static final AssetImage yawa = DemoImages.person('yawa');
  static final AssetImage character = DemoImages.illustration('dym-personnage');
}

/// Prix au format « 1 000 F CFA » (espaces fines insécables).
String fcfa(int amount) {
  final digits = amount.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(' ');
    buffer.write(digits[i]);
  }
  return '$buffer F CFA';
}

/// Barre d'onglets de la cliente : Accueil, Marché, Cuisine, Panier, Moi.
class RaffineTabs extends StatelessWidget {
  const new({required this.current, super.key});

  final int current;

  @override
  Widget build(BuildContext context) {
    return DymBottomNav(
      currentIndex: current,
      onTap: (_) {},
      items: const [
        DymNavItem(icon: Icons.home_outlined, label: 'Accueil'),
        DymNavItem(icon: Icons.storefront_outlined, label: 'Marché'),
        DymNavItem(icon: Icons.soup_kitchen_outlined, label: 'Cuisine'),
        DymNavItem(
          icon: Icons.shopping_bag_outlined,
          label: 'Panier',
          badge: 6,
        ),
        DymNavItem(icon: Icons.person_outline_rounded, label: 'Moi'),
      ],
    );
  }
}

/// Titre de section : texte 18/700 à gauche, lien vert « Tout voir » à droite.
class RaffineSection extends StatelessWidget {
  const new({required this.title, super.key, this.action, this.subtitle});

  final String title;
  final String? subtitle;
  final String? action;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: t.title),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: t.label.copyWith(color: c.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          if (action != null)
            TextButton(
              onPressed: () {},
              child: Text(
                action!,
                style: t.label.copyWith(
                  color: c.brand,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Photo produit détourée sur fond gris très pâle.
class RaffineProductPhoto extends StatelessWidget {
  const new({required this.name, super.key, this.size = 72});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.08),
      decoration: BoxDecoration(
        color: context.dym.colors.muted,
        borderRadius: BorderRadius.circular(DymTokenRadius.image),
      ),
      child: Image(image: DemoImages.product(name), fit: BoxFit.contain),
    );
  }
}

/// Portrait rond d'une vendeuse.
class RaffineFace extends StatelessWidget {
  const new({required this.image, super.key, this.size = 40, this.ring});

  final ImageProvider image;
  final double size;
  final Color? ring;

  @override
  Widget build(BuildContext context) {
    final photo = ClipOval(
      child: Image(image: image, width: size, height: size, fit: BoxFit.cover),
    );
    if (ring == null) return photo;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(shape: BoxShape.circle, color: ring),
      child: photo,
    );
  }
}

/// Mini-panier flottant : « 6 articles · 2 boutiques », montant, bouton.
class RaffineMiniCart extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Material(
        color: c.brand,
        borderRadius: BorderRadius.circular(DymTokenRadius.button),
        child: InkWell(
          onTap: () {},
          child: SizedBox(
            height: 52,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '6 articles · 2 boutiques',
                      style: t.label.copyWith(
                        color: c.onBrand.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                  Text(
                    'Voir le panier',
                    style: t.body.copyWith(
                      color: c.onBrand,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    fcfa(3500),
                    style: t.price.copyWith(color: c.onBrand, fontSize: 15),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ligne produit : photo, nom, unité, prix ; « + » à droite aligné sur le
/// prix.
class RaffineProductRow extends StatelessWidget {
  const new({
    required this.photo,
    required this.name,
    required this.unit,
    required this.price,
    super.key,
    this.count = 0,
    this.note,
  });

  final String photo;
  final String name;
  final String unit;
  final int price;
  final int count;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          RaffineProductPhoto(name: photo),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: t.body.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(unit, style: t.label.copyWith(color: c.textSecondary)),
                if (note != null) ...[
                  const SizedBox(height: 2),
                  Text(note!, style: t.label.copyWith(color: c.brand)),
                ],
                const SizedBox(height: 6),
                Text(fcfa(price), style: t.price),
              ],
            ),
          ),
          // Le « + » s'aligne sur la ligne du prix (bas du bloc texte).
          Transform.translate(
            offset: const Offset(6, 6),
            child: DymAddButton(
              onPressed: () {},
              count: count,
              semanticLabel: 'Ajouter $name',
            ),
          ),
        ],
      ),
    );
  }
}
