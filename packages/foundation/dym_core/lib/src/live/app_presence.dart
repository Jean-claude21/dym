import 'dart:async';

/// La personne se sert-elle de l'app en ce moment (spec 115) ?
///
/// L'app est « active » au premier plan, tant qu'un geste a eu lieu depuis
/// moins de [idleAfter]. Au repos, le temps réel et les relectures
/// s'arrêtent : sans cela, un téléphone posé sur un étal empêche la base de
/// dormir. Un geste, un retour dans l'app ou un push la réveille.
///
/// Le repos n'est permis que si [canRest] : il faut un relais (push) pour ne
/// manquer aucune commande.
class AppPresence {
  /// Crée une présence ; les apps partagent [instance].
  new({this.idleAfter = const Duration(minutes: 5)});

  /// Présence de l'app.
  static final AppPresence instance = AppPresence();

  /// Sans geste pendant cette durée, l'app se repose.
  final Duration idleAfter;

  final _changes = StreamController<bool>.broadcast(sync: true);
  Timer? _idle;
  bool _canRest = false;
  bool _foreground = true;
  bool _resting = false;

  /// Vrai quand il est utile de lire le serveur.
  bool get active => _foreground && !_resting;

  /// Passages d'actif à au repos, et retour.
  Stream<bool> get changes => _changes.stream;

  /// Un relais existe (push enregistré) ou l'app peut s'en passer.
  bool get canRest => _canRest;
  set canRest(bool value) {
    _canRest = value;
    touch();
  }

  /// Premier plan ou arrière-plan.
  bool get foreground => _foreground;
  set foreground(bool value) {
    final before = active;
    _foreground = value;
    if (value) _resting = false;
    _arm();
    _emit(before);
  }

  /// Geste de la personne, ou push reçu : l'app est active.
  void touch() {
    final before = active;
    _resting = false;
    _arm();
    _emit(before);
  }

  void _arm() {
    _idle?.cancel();
    _idle = null;
    if (!_canRest || !_foreground) return;
    _idle = Timer(idleAfter, () {
      final before = active;
      _resting = true;
      _emit(before);
    });
  }

  void _emit(bool before) {
    if (active != before) _changes.add(active);
  }
}

/// Relecture régulière, en pause tant que l'app est au repos.
Timer activeTimer(
  Duration every,
  void Function() tick, {
  AppPresence? presence,
}) => Timer.periodic(every, (_) {
  if ((presence ?? AppPresence.instance).active) tick();
});
