import 'dart:async';

import 'package:dym_ui/src/components/dym_add_button.dart';
import 'package:dym_ui/src/components/dym_quantity_stepper.dart';
import 'package:dym_ui/src/theme/dym_motion.dart';
import 'package:flutter/material.dart';

/// Quantité au panier d'un produit (maquettes m1, m2, m3) : « + » vide, puis
/// carré plein avec la quantité. Un toucher sur la quantité ouvre « − n + » ;
/// il se referme seul après [closeAfter] sans toucher.
class DymCartControl extends StatefulWidget {
  const new({
    required this.quantity,
    required this.onChanged,
    required this.addLabel,
    super.key,
    this.decreaseLabel = '−',
    this.increaseLabel = '+',
    this.closeAfter = const Duration(seconds: 3),
  });

  /// Quantité déjà au panier.
  final int quantity;

  /// Nouvelle quantité voulue (0 : retirer).
  final ValueChanged<int> onChanged;

  /// Libellé lu du « + », ex. « Ajouter Tomates ».
  final String addLabel;
  final String decreaseLabel;
  final String increaseLabel;
  final Duration closeAfter;

  @override
  State<DymCartControl> createState() => _DymCartControlState();
}

class _DymCartControlState extends State<DymCartControl> {
  bool _open = false;
  Timer? _timer;

  void _arm() {
    _timer?.cancel();
    _timer = Timer(widget.closeAfter, () {
      if (mounted) setState(() => _open = false);
    });
  }

  @override
  void didUpdateWidget(DymCartControl old) {
    super.didUpdateWidget(old);
    if (widget.quantity == 0 && _open) {
      _timer?.cancel();
      _open = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.quantity;
    final Widget child;
    if (q > 0 && _open) {
      child = DymQuantityStepper(
        key: const ValueKey('stepper'),
        quantity: q,
        dense: true,
        decreaseLabel: widget.decreaseLabel,
        increaseLabel: widget.increaseLabel,
        onChanged: (value) {
          _arm();
          widget.onChanged(value);
        },
      );
    } else {
      child = DymAddButton(
        key: ValueKey(q > 0 ? 'count' : 'add'),
        count: q,
        semanticLabel: widget.addLabel,
        onPressed: q == 0
            ? () => widget.onChanged(1)
            : () {
                setState(() => _open = true);
                _arm();
              },
      );
    }
    return AnimatedSwitcher(
      duration: DymMotion.of(context, DymMotion.fast),
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.centerRight,
        children: [...previous, ?current],
      ),
      child: child,
    );
  }
}
