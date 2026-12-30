import 'dart:math' as math;

import 'package:dym_client/features/discovery/copilot/copilot_service.dart';
import 'package:dym_client/features/discovery/search_ai_service.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:flutter/foundation.dart';
import 'package:stacked/stacked.dart';

/// Copilote d'intention (écran 73) : intention → panier proposé, chiffré
/// par la base ; retrait d'une ligne (rechiffrage), tout ajouter, ou retour
/// à la recherche classique.
class CopilotViewModel extends BaseViewModel {
  new({
    required this.service,
    this.ai,
    this.proposalShown,
    this.remember = true,
  });

  final CopilotService service;

  /// Voix et photo (spec 018) ; absent ou coupé : texte seul.
  final SearchAiService? ai;

  /// Garde les demandes de la personne ; faux pour une liste de courses,
  /// dont le texte n'est pas écrit par elle.
  final bool remember;

  /// Dernières demandes, la plus récente d'abord.
  List<String> recent = const [];

  CountryConfig? config;
  bool aiEnabled = false;
  String? asked;
  CopilotProposal? proposal;
  Failure? failure;
  bool thinking = false;
  String? removing;
  bool adding = false;

  /// Lignes refusées par le panier (rupture entre-temps).
  List<CopilotLine> refused = const [];

  /// `true` tant qu'une proposition à ajouter est affichée (Cuisine cache
  /// alors le mini-panier : une seule action verte).
  final ValueNotifier<bool>? proposalShown;

  /// Rechiffrage en cours (personnes, quantité d'une ligne).
  bool quoting = false;

  /// Quantités proposées par l'IA pour `baseServings` personnes.
  Map<String, int> _baseQuantities = const {};

  void _shown() {
    proposalShown?.value = !(proposal?.isEmpty ?? true);
  }

  @override
  void notifyListeners() {
    _shown();
    super.notifyListeners();
  }

  Future<void> init({String? initialText}) async {
    config = (await service.countryConfig()).valueOrNull;
    aiEnabled = await ai?.aiEnabled() ?? false;
    if (remember) recent = await service.recent.read();
    notifyListeners();
    if (initialText != null && initialText.trim().length >= 2) {
      await ask(initialText);
    }
  }

  Future<void> ask(String text) async {
    final value = text.trim();
    if (value.length < 2 || thinking) return;
    asked = value;
    proposal = null;
    failure = null;
    refused = const [];
    thinking = true;
    notifyListeners();
    switch (await service.propose(value)) {
      case Ok(:final value):
        proposal = value;
        _baseQuantities = {
          for (final l in value.lines) l.variantId: l.quantity,
        };
        // Seulement ce qui a donné un panier : le reste ne sert à rien.
        if (remember && !value.isEmpty) {
          recent = await service.recent.add(asked!);
        }
      case Err(failure: final f):
        failure = f;
    }
    thinking = false;
    notifyListeners();
  }

  /// Oublie les dernières demandes.
  Future<void> forgetRecent() async {
    await service.recent.clear();
    recent = const [];
    notifyListeners();
  }

  Future<void> remove(CopilotLine line) async {
    final current = proposal;
    if (current == null || removing != null) return;
    removing = line.variantId;
    notifyListeners();
    switch (await service.remove(current, line.variantId)) {
      case Ok(:final value):
        proposal = value;
      case Err(failure: final f):
        failure = f;
    }
    removing = null;
    notifyListeners();
  }

  /// Quantités ajustées pour [value] personnes, rechiffrées par la base.
  Future<void> setServings(int value) async {
    final current = proposal;
    final base = current?.baseServings;
    if (current == null || base == null || value < 1) return;
    await _requote(
      current
          .withQuantities({
            for (final l in current.lines)
              l.variantId: math.max(
                1,
                ((_baseQuantities[l.variantId] ?? l.quantity) * value / base)
                    .round(),
              ),
          })
          .withServings(value),
    );
  }

  /// Quantité d'une ligne, rechiffrée par la base.
  Future<void> setQuantity(CopilotLine line, int value) async {
    final current = proposal;
    if (current == null || value < 1) return;
    await _requote(current.withQuantities({line.variantId: value}));
  }

  Future<void> _requote(CopilotProposal next) async {
    if (quoting) return;
    quoting = true;
    notifyListeners();
    switch (await service.requote(next)) {
      case Ok(:final value):
        proposal = value;
      case Err(failure: final f):
        failure = f;
    }
    quoting = false;
    notifyListeners();
  }

  /// `true` : tout est au panier.
  Future<bool> addAll() async {
    final current = proposal;
    if (current == null || current.isEmpty || adding) return false;
    adding = true;
    notifyListeners();
    refused = await service.addAll(current);
    adding = false;
    notifyListeners();
    return refused.isEmpty;
  }

  /// Photo d'un plat ou d'un produit : décrite, puis demandée au copilote.
  Future<void> askPhoto(PhotoSource source) async {
    final ai = this.ai;
    if (ai == null) return;
    final picked = await ai.pickPhoto(source);
    if (picked case Ok(value: final p?)) {
      thinking = true;
      notifyListeners();
      final described = await ai.describePhoto(p);
      thinking = false;
      switch (described) {
        case Ok(value: final text?):
          await ask(text);
        case Ok(value: null):
          failure = const ValidationFailure('photo_unrecognized');
          notifyListeners();
        case Err(failure: final f):
          failure = f;
          notifyListeners();
      }
    }
  }
}
