import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Le point choisi décide des boutiques (spec 120) : aucun service de l'app
/// n'envoie plus le seul quartier au serveur.
void main() {
  test('chaque appel part du lieu choisi, jamais du seul quartier', () {
    final sources = Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    for (final file in sources) {
      expect(
        file.readAsStringSync(),
        isNot(contains('zoneId: _discovery.zone.value')),
        reason: file.path,
      );
    }
  });
}
