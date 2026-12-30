import 'dart:async';

import 'package:dym_core/dym_core.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neon_kit/neon_kit.dart';
import 'package:stream_channel/stream_channel.dart';

void main() {
  testWidgets('au repos la connexion se ferme ; un geste la rouvre', (
    tester,
  ) async {
    var opened = 0;
    final client = NeonLiveClient(
      functionsUrl: Uri.parse('https://functions.test'),
      token: () async => const Ok('jeton'),
      connect: (_) async {
        opened++;
        return StreamChannelController<Object?>().foreign;
      },
    );
    final live = LiveConnection(client)..attach();
    final sub = live.signals.listen((_) {});
    await tester.pump();
    expect(opened, 1);

    AppPresence.instance.canRest = true;
    await tester.pump(const Duration(minutes: 6));
    expect(client.status, LiveStatus.idle);

    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    expect(opened, 2);

    AppPresence.instance.canRest = false;
    unawaited(sub.cancel());
    await tester.pump();
  });
}
