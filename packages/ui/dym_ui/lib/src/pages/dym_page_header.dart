import 'package:dym_ui/src/theme/dym_theme.dart';
import 'package:flutter/material.dart';

/// En-tête commun des pages ouvertes : retour seul sur sa ligne, puis le titre
/// à gauche. À poser dans `Scaffold.appBar`.
class DymPageAppBar extends StatelessWidget implements PreferredSizeWidget {
  const new({
    required this.title,
    required this.onBack,
    required this.backLabel,
    super.key,
    this.actions = const [],
  });

  final String title;
  final VoidCallback onBack;

  /// Libellé lu par le lecteur d'écran.
  final String backLabel;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(100);

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return ColoredBox(
      color: c.background,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  IconButton(
                    tooltip: backLabel,
                    onPressed: onBack,
                    icon: Icon(Icons.arrow_back_rounded, color: c.textPrimary),
                  ),
                  const Spacer(),
                  ...actions,
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Semantics(
                  header: true,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      title,
                      maxLines: 1,
                      style: context.dym.text.display.copyWith(fontSize: 26),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
