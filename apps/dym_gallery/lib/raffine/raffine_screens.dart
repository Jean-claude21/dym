import 'package:dym_gallery/raffine/r_home.dart';
import 'package:dym_gallery/raffine/r_kitchen_cart.dart';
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
  RaffineScreen('r02', 'Accueil', (_) => const RaffineHome()),
  RaffineScreen('r03', 'Boutique', (_) => const RaffineStore()),
  RaffineScreen('r04', 'Cuisine', (_) => const RaffineKitchen()),
  RaffineScreen('r05', 'Panier', (_) => const RaffineCart()),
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
