import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Langue choisie sur cet appareil, avant même d'avoir un compte.
class DeviceLocaleStore {
  const new({this._storage = const FlutterSecureStorage()});

  final FlutterSecureStorage _storage;

  static const _key = 'dym.locale';

  /// Code gardé ; nul : aucun choix, ou stockage indisponible.
  Future<String?> read() async {
    try {
      return await _storage.read(key: _key);
    } on Object {
      return null;
    }
  }

  Future<void> write(String code) async {
    try {
      await _storage.write(key: _key, value: code);
    } on Object {
      // Gardé en mémoire pour la session.
    }
  }
}
