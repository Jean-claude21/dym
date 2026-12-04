import 'package:dym_gallery/catalog/catalog_page.dart';
import 'package:dym_gallery/raffine/raffine_screens.dart';
import 'package:dym_gallery/shell/demo_banner.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Accueil de la galerie : écrans de la direction « Raffinée », catalogue.
class GalleryHome extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: c.background,
        title: Text('Galerie DYM · dym_ui', style: t.title),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(28),
          child: DemoBanner(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Écrans de la direction « Raffinée » (décision 0024) et '
            'catalogue des composants.',
            style: t.body.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: 12),
          const Center(child: CountrySwitch()),
          const SizedBox(height: 16),
          const DymSectionHeader(title: 'Direction raffinée · décision 0024'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in raffineScreens)
                DymButton(
                  label: s.title,
                  variant: DymButtonVariant.secondary,
                  expanded: false,
                  compact: true,
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => RaffinePreview(screen: s),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const DymSectionHeader(title: 'Design system'),
          const SizedBox(height: 8),
          DymButton(
            label: 'Ouvrir le catalogue',
            icon: Icons.palette_outlined,
            variant: DymButtonVariant.secondary,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const CatalogPage()),
            ),
          ),
        ],
      ),
    );
  }
}
