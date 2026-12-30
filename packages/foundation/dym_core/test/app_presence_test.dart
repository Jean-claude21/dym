import 'package:dym_core/dym_core.dart';
import 'package:test/test.dart';

void main() {
  const idle = Duration(milliseconds: 40);
  Future<void> wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

  test('sans relais, l’app ne se repose jamais', () async {
    final presence = AppPresence(idleAfter: idle)..touch();
    await wait(90);
    expect(presence.active, isTrue);
  });

  test('avec un relais : repos sans geste, réveil au geste', () async {
    final presence = AppPresence(idleAfter: idle)..canRest = true;
    final seen = <bool>[];
    final sub = presence.changes.listen(seen.add);
    await wait(90);
    expect(presence.active, isFalse);
    presence.touch();
    expect(presence.active, isTrue);
    expect(seen, [false, true]);
    await sub.cancel();
    presence.canRest = false;
  });

  test('arrière-plan : au repos ; retour : active', () {
    final presence = AppPresence(idleAfter: idle)..foreground = false;
    expect(presence.active, isFalse);
    presence.foreground = true;
    expect(presence.active, isTrue);
  });

  test('la relecture régulière se met en pause au repos', () async {
    final presence = AppPresence(idleAfter: idle)..foreground = false;
    var ticks = 0;
    final timer = activeTimer(
      const Duration(milliseconds: 10),
      () => ticks++,
      presence: presence,
    );
    await wait(50);
    expect(ticks, 0);
    presence.foreground = true;
    await wait(50);
    expect(ticks, greaterThan(0));
    timer.cancel();
  });
}
