import 'package:dym_models/dym_models.dart';
import 'package:flutter/material.dart';

/// Navigation de l'app, remplaçable en test.
abstract interface class AppNavigator {
  void toSignIn({bool startWithProfile = false});

  void toHome();

  /// Rayon (écran 03).
  void toAisle(String categoryId);

  /// Page boutique (écran 04).
  void toStore(String storeId);

  /// Fiche produit (écran 28).
  void toProduct(String productId);

  /// Recherche (écran 29), texte facultatif lancé à l'ouverture.
  /// [listen] : écoute tout de suite, puis cherche ce qui est entendu.
  void toSearch({String text = '', bool listen = false});

  /// Copilote d'intention (écran 73).
  void toCopilot();

  /// Fil de vidéos d'un produit (C-CAT-12).
  void toProductVideos(String productId);

  /// Stories du quartier, à partir d'une boutique.
  void toStories(List<StoryGroup> groups, int index);

  /// Panier (écran 05).
  void toCart();

  /// Panier de l'onglet « Panier » (design « Épuré ») : sans retour quand
  /// [onBack] est nul.
  Widget cartPage({required VoidCallback onBrowse, VoidCallback? onBack});

  /// Mes commandes, depuis « Moi » (design « Épuré »).
  void toMyOrders();

  /// Mes adresses (écran 35).
  void toAddresses();

  /// « Moi » puis « Mes commandes » (écran 43), pile vidée.
  void toOrders();

  /// Suivi d'une commande (écran 06).
  void toOrder(String orderId);

  /// Centre de notifications (écran 44).
  void toNotifications();

  /// Réglages des notifications (écran 46).
  void toNotificationSettings();

  /// Mes messages (spec 015).
  void toMessages();

  /// Boîte de réception : messages et notifications (décision 0025).
  void toInbox();

  /// Conversation avec une boutique (écran 60), produit à joindre facultatif.
  Future<void> toStoreChat(String storeId, {String? productId});

  /// Conversation existante (notification, liste).
  void toChat(String conversationId);

  /// Aide (écran 66).
  void toHelp();

  /// Mon wallet (spec 025).
  void toWallet();

  /// Mes courses (spec 029).
  void toShoppingLists();

  /// Panier proposé pour une liste (notification de rappel).
  Future<void> toShoppingList(String listId);

  /// Mes favoris (spec 030).
  void toFavorites();

  /// Mes paniers enregistrés (spec 030).
  void toBaskets();

  /// Mes espaces (spec 031).
  void toSpaces();

  /// Achats groupés entre voisins (spec 051).
  void toGroupBuys();

  /// DYM+ (spec 052).
  void toMembership();

  /// Studio créatrice (spec 036).
  void toCreatorStudio();

  /// « Tout pour la faire » d'une recette (spec 038).
  void toRecipe(ContentItem content);

  /// Lien de partage ouvert (spec 040) : « Tout pour la faire » du contenu.
  Future<void> toShared(String code);

  /// Un espace (notification, liste).
  Future<void> toSpace(String spaceId);
}
