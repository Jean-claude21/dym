import 'package:dym_core/dym_core.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  test('micro-interactions ≤ 450 ms (FR-010)', () {
    expect(DymMotion.fast.inMilliseconds, lessThanOrEqualTo(450));
    expect(DymMotion.medium.inMilliseconds, lessThanOrEqualTo(450));
    expect(DymMotion.slow.inMilliseconds, lessThanOrEqualTo(450));
  });

  testWidgets('« réduire les animations » : durée nulle', (tester) async {
    late Duration resolved;
    await pumpDym(
      tester,
      Builder(
        builder: (context) {
          resolved = DymMotion.of(context, DymMotion.slow);
          return const SizedBox();
        },
      ),
      disableAnimations: true,
    );
    expect(resolved, Duration.zero);
  });

  testWidgets('ajout au panier : animation terminée en ≤ 450 ms', (
    tester,
  ) async {
    var quantity = 0;
    await pumpDym(
      tester,
      StatefulBuilder(
        builder: (context, setState) => SizedBox(
          width: 180,
          height: 300,
          child: DymProductCard(
            image: testImage,
            name: 'Gombo frais',
            unit: 'le tas',
            price: Money(300, Currency.xof),
            quantity: quantity,
            onQuantityChanged: (q) => setState(() => quantity = q),
          ),
        ),
      ),
    );
    await tester.tap(find.bySemanticsLabel('Ajouter Gombo frais'));
    await tester.pump();
    await tester.pump(DymMotion.slow);
    expect(tester.hasRunningAnimations, isFalse);
    // Maquettes m1, m2 : la quantité dans le carré plein.
    expect(find.text('1'), findsOneWidget);
    expect(find.byType(DymQuantityStepper), findsNothing);
  });

  testWidgets('quantité : un toucher ouvre « − n + », refermé seul', (
    tester,
  ) async {
    var quantity = 2;
    await pumpDym(
      tester,
      StatefulBuilder(
        builder: (context, setState) => Center(
          child: DymCartControl(
            quantity: quantity,
            addLabel: 'Ajouter Gombo frais',
            onChanged: (q) => setState(() => quantity = q),
          ),
        ),
      ),
    );
    await tester.tap(find.text('2'));
    await tester.pump(DymMotion.slow);
    expect(find.byType(DymQuantityStepper), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pump(DymMotion.slow);
    expect(quantity, 3);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(DymMotion.slow); // fondu de fermeture
    expect(find.byType(DymQuantityStepper), findsNothing);
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('mini-panier : apparition terminée en ≤ 450 ms', (tester) async {
    Widget bar(int n) => SizedBox(
      width: 380,
      child: DymMiniCartBar(
        itemCount: n,
        total: Money(500, Currency.xof) * n,
        summary: '$n articles',
        actionLabel: 'Voir le panier',
        onTap: () {},
      ),
    );
    await pumpDym(tester, bar(0));
    await pumpDym(tester, bar(1));
    await tester.pump();
    await tester.pump(DymMotion.slow);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
