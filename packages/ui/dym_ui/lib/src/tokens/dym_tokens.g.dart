// GÉNÉRÉ — ne pas modifier.
// Source : docs/design/tokens/dym.tokens.json
// Commande : melos run tokens
// ignore_for_file: public_member_api_docs

import 'dart:ui' show Color, FontFeature, FontWeight, Offset;

import 'package:flutter/painting.dart' show BoxShadow, TextStyle;

abstract final class DymTokenColors {
  /// Vert DYM, seule couleur de l'interface : action principale, onglet actif, liens, prix mis en avant. Rare. Blanc dessus : 10.6:1.
  static const brandPrimary = Color(0xFF0E4632);

  /// Vert plus profond : texte vert sur les teintes pâles.
  static const brandPrimaryDeep = Color(0xFF0A3826);

  /// Exception : argent à encaisser (app vendeuse) et notes. Jamais décoratif.
  static const accentPlantain = Color(0xFFF6C343);

  /// Exception : erreur, rupture. Jamais décoratif.
  static const accentPiment = Color(0xFFD93F33);

  /// Tomate foncée : petit texte blanc sur badge, texte d'erreur. Blanc dessus : 6.0:1.
  static const accentPimentStrong = Color(0xFFB83229);

  /// Réservé aux illustrations. Pas dans l'interface.
  static const accentHuile = Color(0xFFE8892B);

  /// Ancien indigo, aligné sur le vert : liens en vert (une seule couleur).
  static const accentIndigo = Color(0xFF0E4632);

  /// Fond blanc : le vide est la première matière du design.
  static const surfaceBackground = Color(0xFFFFFFFF);

  /// Carte et champ : se distinguent par un filet, jamais par une ombre.
  static const surfaceCard = Color(0xFFFFFFFF);

  /// Fond discret : fonds de photos produits, squelettes, champs désactivés.
  static const surfaceMuted = Color(0xFFF5F6F3);

  /// Filet de séparation et bordure de carte (1 px).
  static const lineHairline = Color(0xFFECEDEA);

  /// Bordure des champs et puces non choisies.
  static const lineStrong = Color(0xFFD5D8D2);

  /// Gris très foncé, plus doux que le noir. Sur blanc : 14.4:1.
  static const textPrimary = Color(0xFF2B2B2B);

  /// Texte secondaire, 13 px minimum. Sur blanc : 5.1:1.
  static const textSecondary = Color(0xFF6B6F6C);
  static const textOnBrand = Color(0xFFFFFFFF);

  /// Seul aplat d'attention (bloc IA, commande à confirmer). Texte #674832 dessus.
  static const tintPeche = Color(0xFFFFF1E6);

  /// Vert très pâle : pastille « Au marché », onglet actif discret.
  static const tintVertTendre = Color(0xFFEEF4F0);

  /// Fond du cash à encaisser.
  static const tintPlantainClair = Color(0xFFFBF1D3);

  /// Fond des alertes et erreurs.
  static const tintPimentClair = Color(0xFFF8DEDA);

  /// Pastille « Boutique » : neutre.
  static const tintIndigoClair = Color(0xFFF5F6F3);
  static const originMarcheBg = Color(0xFFEEF4F0);

  /// 9.5:1
  static const originMarcheFg = Color(0xFF0A3826);
  static const originMaisonBg = Color(0xFFFFF1E6);

  /// 9.0:1 sur pêche
  static const originMaisonFg = Color(0xFF674832);
  static const originBoutiqueBg = Color(0xFFF5F6F3);

  /// Neutre, 13.4:1
  static const originBoutiqueFg = Color(0xFF2B2B2B);
}

abstract final class DymTokenSpace {
  static const double s1 = 4.0;
  static const double s2 = 8.0;
  static const double s3 = 12.0;

  /// Marge latérale d'écran.
  static const double s4 = 16.0;
  static const double s5 = 24.0;
  static const double s6 = 32.0;
}

abstract final class DymTokenRadius {
  /// Puces et filtres : même coin que les boutons.
  static const double chip = 6.0;

  /// Tuiles et photos produits.
  static const double tile = 8.0;

  /// Cartes et feuilles du bas.
  static const double card = 8.0;

  /// Boutons rectangulaires (forme validée le 2026-12-04), mini-panier, « + ».
  static const double button = 6.0;

  /// Champs de saisie et recherche.
  static const double field = 6.0;

  /// Images dans une liste.
  static const double image = 8.0;
}

abstract final class DymTokenSize {
  /// Cible tactile minimale, même quand le visuel est plus petit.
  static const double touchMin = 48.0;

  /// Bouton « + » carré, coins 6, contour vert 1,5 px, à droite aligné sur le prix (zone de toucher 48 px).
  static const double addButton = 36.0;
  static const double avatarBoutique = 48.0;

  /// Hauteur des boutons.
  static const double buttonHeight = 48.0;

  /// Hauteur des champs.
  static const double fieldHeight = 48.0;

  /// Contour des boutons secondaires et du « + ».
  static const double borderControl = 1.5;
}

abstract final class DymTokenBreakpoints {
  /// Compacte → moyenne (tablette portrait).
  static const double medium = 600.0;

  /// Moyenne → étendue (tablette paysage, téléphone paysage).
  static const double expanded = 840.0;

  /// Étendue → large (bureau).
  static const double large = 1200.0;
}

abstract final class DymTokenLayout {
  /// Marge latérale en classe compacte.
  static const double gutterCompact = 16.0;

  /// Marge latérale en classe moyenne.
  static const double gutterMedium = 24.0;

  /// Marge latérale en classe étendue.
  static const double gutterExpanded = 32.0;

  /// Marge latérale en classe large.
  static const double gutterLarge = 32.0;

  /// Largeur maximale d'un contenu (grilles, accueil).
  static const double contentMax = 1200.0;

  /// Largeur maximale d'un formulaire ou d'une page de lecture.
  static const double formMax = 600.0;

  /// Largeur maximale d'un élément flottant (mini-panier).
  static const double floatingMax = 560.0;

  /// Largeur du rail de navigation.
  static const double railWidth = 88.0;

  /// Largeur du rail de navigation étendu.
  static const double railExtendedWidth = 220.0;
}

abstract final class DymTokenFonts {
  static const package = 'dym_ui';

  /// Titres et prix : Manrope 700 (jamais 800), chiffres tabulaires.
  static const display = 'Manrope';

  /// Texte courant : Manrope 500.
  static const body = 'Manrope';
}

abstract final class DymTokenTypography {
  /// Titre d'écran.
  static const display = TextStyle(
    fontFamily: 'Manrope',
    package: 'dym_ui',
    fontWeight: FontWeight.w700,
    fontSize: 26.0,
    height: 1.2,
    letterSpacing: -0.5,
  );

  /// Titre de section et de carte.
  static const title = TextStyle(
    fontFamily: 'Manrope',
    package: 'dym_ui',
    fontWeight: FontWeight.w700,
    fontSize: 18.0,
    height: 1.3,
    letterSpacing: -0.2,
  );

  /// Prix, chiffres tabulaires.
  static const price = TextStyle(
    fontFamily: 'Manrope',
    package: 'dym_ui',
    fontWeight: FontWeight.w700,
    fontSize: 16.0,
    height: 1.25,
    letterSpacing: -0.1,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const body = TextStyle(
    fontFamily: 'Manrope',
    package: 'dym_ui',
    fontWeight: FontWeight.w500,
    fontSize: 15.0,
    height: 1.45,
  );

  /// Unités, pastilles, texte secondaire. 13 px minimum.
  static const label = TextStyle(
    fontFamily: 'Manrope',
    package: 'dym_ui',
    fontWeight: FontWeight.w500,
    fontSize: 13.0,
    height: 1.35,
  );
}

abstract final class DymTokenShadows {
  /// Aucune ombre (design épuré) : les cartes se distinguent par un filet.
  static const card = BoxShadow(
    color: Color(0x0016201B),
    offset: Offset(0.0, 0.0),
    blurRadius: 0.0,
    spreadRadius: 0.0,
  );

  /// Seule ombre permise : éléments flottants au-dessus du contenu (mini-panier, feuille du bas).
  static const floating = BoxShadow(
    color: Color(0x142B2B2B),
    offset: Offset(0.0, 6.0),
    blurRadius: 20.0,
    spreadRadius: -6.0,
  );
}
