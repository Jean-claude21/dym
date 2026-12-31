import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/content/report_sheet.dart';
import 'package:dym_client/features/discovery/discovery_service.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_client/features/orders/order_texts.dart';
import 'package:dym_client/features/orders/orders_service.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

part 'store_reviews_view.dart';

/// Libellé d'une étiquette d'avis.
String reviewTagLabel(DymLocalizations l10n, ReviewTag tag) => switch (tag) {
  ReviewTag.fresh => l10n.reviewTagFresh,
  ReviewTag.wellPacked => l10n.reviewTagWellPacked,
  ReviewTag.fast => l10n.reviewTagFast,
  ReviewTag.friendly => l10n.reviewTagFriendly,
  ReviewTag.notFresh => l10n.reviewTagNotFresh,
  ReviewTag.badlyPacked => l10n.reviewTagBadlyPacked,
  ReviewTag.late => l10n.reviewTagLate,
  ReviewTag.missingItems => l10n.reviewTagMissingItems,
  ReviewTag.unknown => '',
};

/// Étiquettes proposées selon la note (revue O8) : ce qui n'allait pas
/// jusqu'à 3 étoiles, ce qui était bien à 4 et 5 ; aucune sans note.
List<ReviewTag> reviewTagsFor(int rating) => switch (rating) {
  0 => const [],
  <= 3 => ReviewTag.negative,
  _ => ReviewTag.positive,
};

/// Étoiles (lecture seule, ou tactiles avec [onChanged]).
class ReviewStars extends StatelessWidget {
  const new({required this.rating, super.key, this.size = 20, this.onChanged});

  final int rating;
  final double size;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    return Semantics(
      label: l10n.reviewStarsLabel(rating),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= 5; i++)
            if (onChanged == null)
              Icon(
                i <= rating ? Icons.star_rounded : Icons.star_border_rounded,
                size: size,
                color: i <= rating ? c.plantain : c.textSecondary,
              )
            else
              IconButton(
                tooltip: l10n.reviewStarsLabel(i),
                iconSize: size,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => onChanged!(i),
                icon: Icon(
                  i <= rating ? Icons.star_rounded : Icons.star_border_rounded,
                  color: i <= rating ? c.plantain : c.textSecondary,
                ),
              ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ 63

/// Laisser un avis (écran 63).
class ReviewFormViewModel extends BaseViewModel {
  new({required this.service, required this.orderId, required this.onSent});

  final OrdersService service;
  final String orderId;
  final void Function(Review review) onSent;

  int rating = 0;
  final tags = <ReviewTag>{};
  String comment = '';
  Failure? failure;

  bool get canSend => rating > 0 && !isBusy;

  void setRating(int value) {
    rating = value;
    // Une étiquette d'un autre ton n'a plus de sens avec la nouvelle note.
    tags.retainAll(reviewTagsFor(value));
    notifyListeners();
  }

  void toggle(ReviewTag tag) {
    if (!tags.remove(tag)) tags.add(tag);
    notifyListeners();
  }

  Future<void> send() async {
    if (!canSend) return;
    failure = null;
    final result = await runBusyFuture(
      service.leaveReview(
        orderId,
        rating: rating,
        tags: tags.toList(),
        comment: comment.trim().isEmpty ? null : comment.trim(),
      ),
    );
    switch (result) {
      case Ok(:final value):
        onSent(value);
      case Err(failure: final f):
        failure = f;
        notifyListeners();
    }
  }
}

class ReviewFormView extends StackedView<ReviewFormViewModel> {
  const new({
    required this.service,
    required this.orderId,
    required this.storeName,
    required this.onBack,
    required this.onSent,
    super.key,
  });

  final OrdersService service;
  final String orderId;
  final String storeName;
  final VoidCallback onBack;
  final void Function(Review review) onSent;

  @override
  ReviewFormViewModel viewModelBuilder(BuildContext context) =>
      ReviewFormViewModel(service: service, orderId: orderId, onSent: onSent);

  @override
  Widget builder(
    BuildContext context,
    ReviewFormViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final error = switch (vm.failure) {
      null => null,
      ValidationFailure(message: 'review_exists') => l10n.reviewExists,
      ValidationFailure(message: 'review_not_allowed') => l10n.reviewNotAllowed,
      NetworkFailure() => l10n.errorOffline,
      _ => l10n.errorGeneric,
    };
    final children = <Widget>[
      const SizedBox(height: DymTokenSpace.s3),
      Text(
        l10n.reviewQuestion,
        textAlign: TextAlign.center,
        style: t.display.copyWith(fontSize: 26),
      ),
      const SizedBox(height: DymTokenSpace.s3),
      Center(
        child: ReviewStars(
          rating: vm.rating,
          size: 40,
          onChanged: vm.setRating,
        ),
      ),
      const SizedBox(height: DymTokenSpace.s3),
      Wrap(
        spacing: DymTokenSpace.s2,
        runSpacing: DymTokenSpace.s2,
        alignment: WrapAlignment.center,
        children: [
          for (final tag in reviewTagsFor(vm.rating))
            DymFilterChip(
              label: reviewTagLabel(l10n, tag),
              icon: vm.tags.contains(tag) ? Icons.check_circle_rounded : null,
              selected: vm.tags.contains(tag),
              multiple: true,
              onTap: () => vm.toggle(tag),
            ),
        ],
      ),
      const SizedBox(height: DymTokenSpace.s3),
      DymTextField(
        label: l10n.reviewCommentLabel,
        minLines: 2,
        maxLines: 5,
        maxLength: 500,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (v) => vm.comment = v,
      ),
      if (error != null) CartIssue(label: error),
    ];
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            CartHeader(
              title: l10n.reviewTitle,
              subtitle: storeName,
              onBack: onBack,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                children: [
                  for (final w in children) DymContentWidth.form(child: w),
                ],
              ),
            ),
            DymContentWidth.form(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                child: DymButton(
                  label: l10n.reviewPublish,
                  icon: Icons.check_rounded,
                  loading: vm.isBusy,
                  onPressed: vm.canSend ? vm.send : null,
                ),
              ),
            ),
            TextButton(onPressed: onBack, child: Text(l10n.reviewLater)),
          ],
        ),
      ),
    );
  }
}
