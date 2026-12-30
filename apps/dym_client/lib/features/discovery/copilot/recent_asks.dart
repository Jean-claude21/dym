import 'package:dym_platform/dym_platform.dart';

/// Dernières demandes faites au Composer (spec 116), gardées sur le
/// téléphone seulement : le serveur ne garde pas le texte des demandes.
class RecentAsks {
  /// `account` : personne connectée ; chacune a sa liste (téléphone prêté).
  new({required this._store, required this._account});

  final LocalJsonStore _store;
  final String? Function() _account;

  /// Assez pour refaire une recette sans chercher.
  static const max = 4;

  String? get _key => switch (_account()) {
    final id? => 'recent_asks_$id',
    null => null,
  };

  /// La plus récente d'abord.
  Future<List<String>> read() async {
    final key = _key;
    if (key == null) return const [];
    final raw = await _store.read(key);
    return [
      for (final v in raw is List ? raw : const <Object?>[])
        if (v is String) v,
    ];
  }

  /// Met [text] en tête ; une demande déjà faite remonte, sans doublon.
  Future<List<String>> add(String text) async {
    final key = _key;
    if (key == null) return const [];
    final next = [
      text,
      for (final v in await read())
        if (v.toLowerCase() != text.toLowerCase()) v,
    ].take(max).toList();
    await _store.write(key, next);
    return next;
  }

  /// Efface tout.
  Future<void> clear() async {
    if (_key case final key?) await _store.delete(key);
  }
}
