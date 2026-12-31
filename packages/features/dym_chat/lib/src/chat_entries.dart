part of 'chat_viewmodels.dart';

/// Réactions proposées d'un appui long (spec 111).
const quickReactions = ['👍', '💚', '😂', '😮', '😢', '🙏'];

/// Réponse rapide proposée au-dessus du champ (spec 070). Le texte vient de
/// la localisation ; la liste dépend du rôle.
enum QuickReply {
  isAvailable,
  price,
  deliveryToday,
  thanks,
  yesAvailable,
  soldOut,
  preparing,
  thanksOrder,
  onMyWay,
  atTheDoor,
  cantFind;

  static const List<QuickReply> client = [
    isAvailable,
    price,
    deliveryToday,
    thanks,
  ];
  static const List<QuickReply> vendor = [
    yesAvailable,
    soldOut,
    preparing,
    thanksOrder,
  ];

  /// Livreur (spec 109).
  static const List<QuickReply> courier = [onMyWay, atTheDoor, cantFind];
}

/// État d'un message parti de cet appareil et pas encore confirmé.
enum OutgoingState { sending, failed }

/// Message envoyé depuis cet appareil, affiché aussitôt (spec 070). Sa clé
/// d'idempotence reste la même à chaque nouvel essai : aucun doublon.
class OutgoingMessage {
  new({
    required this.key,
    required this.kind,
    required this.createdAt,
    this.body,
    this.productId,
    this.photo,
    this.audio,
    this.document,
    this.replyTo,
  });

  final String key;

  /// Document (spec 111).
  final PickedDocument? document;

  /// Message cité.
  final ChatMessage? replyTo;
  final MessageKind kind;
  final DateTime createdAt;
  final String? body;
  final String? productId;
  final PickedPhoto? photo;
  final RecordedAudio? audio;
  OutgoingState state = OutgoingState.sending;
  Failure? failure;
}

/// Ligne du fil : séparateur de jour, message reçu ou envoyé, message en
/// cours d'envoi.
sealed class ChatEntry {
  const new();
}

/// Début d'une journée (date locale, sans heure).
final class ChatDayEntry extends ChatEntry {
  const new(this.day);

  final DateTime day;
}

/// « Nouveaux messages » : premier message reçu depuis ma dernière lecture.
final class ChatNewEntry extends ChatEntry {
  const new(this.count);

  final int count;
}

final class ChatMessageEntry extends ChatEntry {
  const new(
    this.message, {
    required this.continued,
    required this.seen,
    this.delivered = false,
  });

  final ChatMessage message;

  /// Suite d'un message de la même personne, à moins de 5 minutes.
  final bool continued;

  /// Mon message, ouvert par l'autre personne (✓✓ en couleur).
  final bool seen;

  /// Mon message, reçu par l'app de l'autre personne (✓✓ gris).
  final bool delivered;
}

final class ChatOutgoingEntry extends ChatEntry {
  const new(this.message, {required this.continued});

  final OutgoingMessage message;
  final bool continued;
}
