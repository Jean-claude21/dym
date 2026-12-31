import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets("un bloc vide ne laisse pas d'espace", (tester) async {
    Future<double> top({required bool withEmpty}) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: DymTheme.light(),
          home: Scaffold(
            body: DymShowcasePage(
              title: 'Bonjour',
              blocks: [
                const DymShowcaseBlock(child: Text('un')),
                if (withEmpty)
                  const DymShowcaseBlock(bleed: true, child: SizedBox.shrink()),
                const DymShowcaseBlock(child: Text('deux')),
              ],
            ),
          ),
        ),
      );
      return tester.getTopLeft(find.text('deux')).dy;
    }

    final expected = await top(withEmpty: false);
    expect(await top(withEmpty: true), expected);
  });
}
