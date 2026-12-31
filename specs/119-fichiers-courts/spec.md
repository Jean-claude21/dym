# Feature Specification: Fichiers courts

**Feature Branch**: `feat/119-fichiers-courts`

**Created**: 2026-12-31

**Status**: Fait, sauf dix classes d'un seul tenant (voir plus bas)

**Input**: Règle Kete : un fichier = une responsabilité ; au-delà de 500 lignes, le découper par ce
qu'il contient, et le faire vérifier par la CI. Relevé du 2026-12-31 : 54 fichiers dépassent.

## Requirements *(mandatory)*

- **FR-001**: chaque fichier trop long est découpé par sujet (écran, feuille, libellés, modèle de vue),
  en `part` de la même bibliothèque : les imports et les noms privés ne changent pas.
- **FR-002**: aucun changement de code, de texte ni d'écran.
- **FR-003**: `scripts/file-length.mjs` refuse dans la CI un nouveau fichier de plus de 500 lignes.
- **FR-004**: les exceptions ont un plafond égal à leur taille du jour : elles ne peuvent que maigrir.

## Success Criteria *(mandatory)*

1. 44 fichiers découpés, chacun sous 500 lignes, sauf `chat_viewmodels.dart` (réduit de 1280 à 1038).
2. Analyse sans remarque et tests des quatre apps et des paquets verts, sans modifier un test.
3. La CI échoue sur un fichier trop long.

## Hors périmètre

Dix classes d'un seul tenant (faux services de test, navigation, modèle du chat, connexion, fiche
produit, deux dépôts de données). Les couper change la structure du code, pas seulement son
rangement : elles se découpent quand une spec les modifie, sous leurs propres tests.
