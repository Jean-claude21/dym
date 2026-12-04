import 'package:dym_gallery/raffine/r_home.dart';
import 'package:dym_gallery/raffine/r_kitchen_cart.dart';
import 'package:dym_gallery/raffine/r_lot0.dart';
import 'package:dym_gallery/raffine/r_onboarding.dart';
import 'package:dym_gallery/raffine/r_store.dart';
import 'package:dym_gallery/shell/device_frame.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Un écran de la direction « Raffinée » (décision 0024).
@immutable
class RaffineScreen {
  const new(this.id, this.title, this.builder);

  final String id;
  final String title;
  final WidgetBuilder builder;
}

/// Les écrans construits en Flutter, dans l'ordre du parcours.
final raffineScreens = <RaffineScreen>[
  RaffineScreen('r00', 'Splash', (_) => const RaffineSplash()),
  RaffineScreen('r01', 'Bienvenue', (_) => const RaffineWelcome()),
  RaffineScreen('m1', 'Vitrine · Accueil', (_) => const RaffineHome()),
  RaffineScreen('m2', 'Liste · Rayon', (_) => const RaffineAisle()),
  RaffineScreen('m3', 'Fiche · Boutique', (_) => const RaffineStore()),
  RaffineScreen('m4', 'Tunnel · Panier', (_) => const RaffineCart()),
  RaffineScreen('m5', 'Réglages · Moi', (_) => const RaffineMe()),
  RaffineScreen('m6', 'Plein écran · Vidéo', (_) => const RaffineVideo()),
  RaffineScreen(
    'r04',
    'Cuisine (ancienne proposition)',
    (_) => const RaffineKitchen(),
  ),
];

/// Aperçu d'un écran au format téléphone (412 × 915).
class RaffinePreview extends StatelessWidget {
  const new({required this.screen, super.key});

  final RaffineScreen screen;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.dym.colors.muted,
      appBar: AppBar(title: Text('${screen.id} · ${screen.title}')),
      body: DeviceFrame(
        format: DeviceFormat.phone,
        child: Builder(builder: screen.builder),
      ),
    );
  }
}
