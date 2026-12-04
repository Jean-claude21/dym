import 'package:dym_gallery/raffine/raffine_common.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Splash : le logo seul, centré, sur blanc. Rien d'autre.
class RaffineSplash extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Scaffold(
      backgroundColor: c.card,
      body: Stack(
        children: [
          const Center(child: DymLogo(height: 56)),
          Positioned(
            left: 0,
            right: 0,
            bottom: 48,
            child: Text(
              'Le marché de ton quartier, livré chez toi',
              textAlign: TextAlign.center,
              style: t.label.copyWith(color: c.textSecondary, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bienvenue : le personnage DYM, une phrase, deux choix qui se valent.
class RaffineWelcome extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Scaffold(
      backgroundColor: c.card,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            children: [
              Row(
                children: [
                  const DymLogo(height: 24),
                  const Spacer(),
                  OutlinedButton(
                    onPressed: () {},
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 40),
                      foregroundColor: c.textPrimary,
                      side: BorderSide(color: c.hairline),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: Row(
                      children: [
                        Text('FR', style: t.label),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.expand_more_rounded,
                          size: 18,
                          color: c.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Image(image: RaffineData.character, fit: BoxFit.contain),
              const SizedBox(height: 32),
              Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'Bienvenue chez '),
                    TextSpan(
                      text: 'DYM',
                      style: TextStyle(color: c.brand),
                    ),
                    const TextSpan(text: ' !'),
                  ],
                ),
                textAlign: TextAlign.center,
                style: t.display,
              ),
              const SizedBox(height: 10),
              Text(
                "Tu vois, tu as envie, c'est chez toi dans l'heure.",
                textAlign: TextAlign.center,
                style: t.body.copyWith(color: c.textSecondary),
              ),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: DymButton(
                      label: 'Se connecter',
                      variant: DymButtonVariant.secondary,
                      onPressed: () {},
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DymButton(label: "S'inscrire", onPressed: () {}),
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
