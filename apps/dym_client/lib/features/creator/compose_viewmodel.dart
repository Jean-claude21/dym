import 'package:dym_client/features/creator/creator_service.dart';
import 'package:dym_client/features/creator/creator_studio_viewmodel.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:stacked/stacked.dart';

class ComposeViewModel extends BaseViewModel {
  new({required this.service});

  final CreatorService service;
  CreatorMedia? media;

  /// Légende saisie (suivie sans reconstruire l'écran).
  String caption = '';
  List<ContentCategory> categories = const [];
  String? categoryId;

  /// Catégorie proposée par l'IA (affichée, choisie si la créatrice valide).
  String? suggestedSlug;
  bool suggesting = false;
  final tagged = <CatalogItem>[];

  /// Ingrédients génériques de la recette (spec 038).
  List<ShoppingItem> ingredients = const [];
  bool findingIngredients = false;
  List<CatalogItem> results = const [];
  bool publishing = false;
  CreatorError? problem;

  static const maxTags = 5;

  Future<void> load() async {
    categories = (await service.categories()).valueOrNull ?? const [];
    notifyListeners();
  }

  Future<void> pick({required bool video, required PhotoSource source}) async {
    switch (await service.pick(video: video, source: source)) {
      case Ok(value: final m?):
        media = m;
        problem = null;
      case Ok():
        break;
      case Err(failure: final f):
        problem = creatorErrorOf(f);
    }
    notifyListeners();
  }

  /// Revient au choix : la légende et le reste sont gardés.
  void clearMedia() {
    media = null;
    notifyListeners();
  }

  void choose(String? id) {
    categoryId = id;
    notifyListeners();
  }

  /// L'IA propose une catégorie à partir de la légende.
  Future<void> suggest() async {
    if (suggesting) return;
    suggesting = true;
    notifyListeners();
    suggestedSlug = await service.suggestCategory(caption);
    suggesting = false;
    final match = categories.where((c) => c.slug == suggestedSlug).firstOrNull;
    if (match != null && categoryId == null) categoryId = match.id;
    notifyListeners();
  }

  void addIngredient(String label) {
    final value = label.trim();
    if (value.isEmpty || ingredients.length >= 15) return;
    ingredients = [...ingredients, ShoppingItem(label: value)];
    notifyListeners();
  }

  void removeIngredient(int index) {
    ingredients = [...ingredients]..removeAt(index);
    notifyListeners();
  }

  /// L'IA repère les ingrédients dans la légende ; ils s'ajoutent à la liste.
  Future<void> findIngredients() async {
    if (findingIngredients) return;
    findingIngredients = true;
    notifyListeners();
    final found = await service.suggestIngredients(caption);
    final known = {for (final i in ingredients) i.label.toLowerCase()};
    ingredients = [
      ...ingredients,
      for (final i in found)
        if (!known.contains(i.label.toLowerCase())) i,
    ].take(15).toList();
    findingIngredients = false;
    notifyListeners();
  }

  Future<void> search(String text) async {
    if (text.trim().length < 2) return;
    results = (await service.searchProducts(text)).valueOrNull ?? const [];
    notifyListeners();
  }

  void toggleTag(CatalogItem item) {
    if (tagged.any((p) => p.id == item.id)) {
      tagged.removeWhere((p) => p.id == item.id);
    } else if (tagged.length < maxTags) {
      tagged.add(item);
    }
    notifyListeners();
  }

  /// `true` : publié.
  Future<bool> publish() async {
    final m = media;
    if (m == null || publishing) return false;
    publishing = true;
    problem = null;
    notifyListeners();
    final chosen = categories.where((c) => c.id == categoryId).firstOrNull;
    final source = chosen == null
        ? 'default'
        : (chosen.slug == suggestedSlug ? 'ai' : 'chosen');
    final result = await service.publish(
      media: m,
      caption: caption.trim().isEmpty ? null : caption.trim(),
      categoryId: chosen?.id,
      categorySource: source,
      productIds: [for (final p in tagged) p.id],
      ingredients: ingredients,
    );
    publishing = false;
    if (result case Err(:final failure)) problem = creatorErrorOf(failure);
    notifyListeners();
    return result.isOk;
  }
}
