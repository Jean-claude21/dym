import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_client/features/orders/adjustments_view.dart';
import 'package:dym_client/features/orders/orders_service.dart';
import 'package:dym_client/features/orders/orders_viewmodels.dart';
import 'package:dym_client/features/orders/tracking/tracking_body.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_order_live/dym_order_live.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// Suivi d'une commande (maquette 06, principes : la réponse d'abord) :
/// quand elle arrive, qui la livre et le code à donner, puis son contenu ;
/// les étapes et les gestes rares sont en bas.
class TrackingView extends StackedView<TrackingViewModel> {
  const new({
    required this.service,
    required this.orderId,
    required this.onBack,
    super.key,
    this.onReport,
    this.onDispute,
    this.onReview,
    this.onReordered,
    this.onChat,
    this.onCall,
    this.live,
    this.onOrderChat,
    this.clock = DateTime.now,
    this.adjustments,
  });

  final OrdersService service;
  final String orderId;

  /// Écrire à la boutique (identifiant de la boutique).
  final ValueChanged<String>? onChat;

  /// Appeler un numéro (livreur).
  final ValueChanged<String>? onCall;

  /// Livraison en direct avec itinéraire (spec 109) ; nulle : carte simple.
  final OrderLiveService? live;

  /// Fil de la commande (cliente, boutique, livreur), par la commande.
  final ValueChanged<String>? onOrderChat;

  /// Remplacements et garantie fraîcheur (spec 034) ; absents : masqués.
  final AdjustmentsService? adjustments;
  final VoidCallback onBack;

  /// Heure courante (fenêtre de signalement de 7 jours) ; fixée en test.
  final DateTime Function() clock;

  /// Écran 63 (commande, boutique) ; `true` si un avis est publié.
  final Future<bool> Function(String orderId, String storeName)? onReview;

  /// Réachat réussi : ouvrir le panier.
  final VoidCallback? onReordered;

  /// Écran 49 (commande, boutique) ; `true` si un signalement est envoyé.
  final Future<bool> Function(String orderId, String storeName)? onReport;

  /// Écran 50.
  final ValueChanged<String>? onDispute;

  @override
  TrackingViewModel viewModelBuilder(BuildContext context) =>
      TrackingViewModel(service: service, orderId: orderId)..clock = clock;

  @override
  void onViewModelReady(TrackingViewModel viewModel) => viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    TrackingViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final order = vm.order;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            // Le retour seul : la réponse (quand, où en est-on) fait le titre.
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsets.only(left: 4),
                child: IconButton(
                  tooltip: l10n.authBack,
                  onPressed: onBack,
                  icon: Icon(Icons.arrow_back_rounded, color: c.textPrimary),
                ),
              ),
            ),
            Expanded(
              child: !vm.ready || order == null
                  ? DiscoveryState(
                      failure: vm.isBusy ? null : vm.failure,
                      onRetry: vm.load,
                    )
                  : TrackingBody(
                      vm: vm,
                      order: order,
                      onReport: onReport,
                      onDispute: onDispute,
                      onReview: onReview,
                      onReordered: onReordered,
                      onChat: onChat,
                      onCall: onCall,
                      live: live,
                      onOrderChat: onOrderChat,
                      adjustments: adjustments,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
