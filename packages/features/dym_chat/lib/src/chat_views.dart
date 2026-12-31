import 'dart:async';

import 'package:dym_chat/src/call_service.dart';
import 'package:dym_chat/src/call_views.dart';
import 'package:dym_chat/src/chat_service.dart';
import 'package:dym_chat/src/chat_viewmodels.dart';
import 'package:dym_chat/src/commerce_views.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stacked/stacked.dart';

part 'chat_media.dart';
part 'chat_message_actions.dart';
part 'chat_recording.dart';
part 'chat_composer.dart';
part 'chat_groups.dart';
part 'chat_message_parts.dart';
part 'chat_attachments.dart';
part 'chat_bubbles.dart';
part 'chat_labels.dart';
part 'chat_thread_parts.dart';
part 'conversations_view.dart';
part 'product_share_sheet.dart';

// ------------------------------------------------------------------ 60 · 62

/// Conversation (écran 60 côté cliente, 62 côté vendeuse).
class ChatView extends StackedView<ChatViewModel> {
  const new({
    required this.service,
    required this.conversationId,
    required this.onBack,
    super.key,
    this.onAddToCart,
    this.onOpenProduct,
    this.onOpenOrder,
    this.onOpenStore,
    this.pickProducts,
    this.initialProductId,
    this.orderHeader,
    this.clock = DateTime.now,
    this.refreshEvery = const Duration(seconds: 30),
  });

  final ChatService service;
  final String conversationId;
  final VoidCallback onBack;

  /// Cliente : ajouter au panier un produit partagé.
  final Future<void> Function(CatalogItem item)? onAddToCart;
  final ValueChanged<String>? onOpenProduct;

  /// Ouvrir la commande en cours (bandeau en tête du fil).
  final ValueChanged<String>? onOpenOrder;

  /// Cliente : ouvrir la boutique depuis l'en-tête.
  final ValueChanged<String>? onOpenStore;

  /// Choisir des produits à partager (vendeuse : les siens ; cliente : ceux
  /// de la boutique `storeId`). Nul ou vide : annulé.
  final Future<List<String>?> Function(BuildContext context, String storeId)?
  pickProducts;

  /// Produit à joindre (ouverte depuis une fiche produit).
  final String? initialProductId;

  /// Fil d'une commande : carte fournie par l'app (étapes, code de remise,
  /// appel) à la place du bandeau simple ; nulle : bandeau simple.
  final Widget Function(String orderId)? orderHeader;
  final DateTime Function() clock;
  final Duration? refreshEvery;

  @override
  ChatViewModel viewModelBuilder(BuildContext context) => ChatViewModel(
    service: service,
    conversationId: conversationId,
    refreshEvery: refreshEvery,
    initialProductId: initialProductId,
    clock: clock,
  );

  @override
  void onViewModelReady(ChatViewModel viewModel) => viewModel.load();

  Future<void> _call(
    BuildContext context,
    CallService calls,
    CallKind kind,
    String name,
  ) => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (route) => CallView(
        service: calls,
        conversationId: conversationId,
        kind: kind,
        peerName: name,
        onClose: () {
          // L'écran se ferme aussi tout seul après la fin.
          if (route.mounted && (ModalRoute.of(route)?.isCurrent ?? false)) {
            Navigator.of(route).pop();
          }
        },
      ),
    ),
  );

  @override
  Widget builder(BuildContext context, ChatViewModel viewModel, Widget? child) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final conv = vm.thread?.conversation;
    final vendor = service.role == ChatRole.vendor;
    final name = conv == null ? '' : conv.title(service.role);
    final openStore = vendor || conv == null || conv.isGroup
        ? null
        : onOpenStore;
    void openGroup() => Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => GroupInfoPage(vm: viewModel, onLeft: onBack),
      ),
    );
    final group = conv?.isGroup ?? false;
    final identity = Row(
      children: [
        _Avatar(
          name: name,
          radius: 20,
          icon: switch (conv?.kind) {
            'family' => Icons.family_restroom_rounded,
            'group_buy' => Icons.shopping_basket_rounded,
            _ => null,
          },
        ),
        const SizedBox(width: DymTokenSpace.s2),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.title.copyWith(fontSize: 18),
              ),
              // « Awa écrit… » remplace le sous-titre (spec 111).
              if (vm.typingRole != null)
                Text(
                  vm.typingName.isEmpty
                      ? l10n.chatTypingSomeone
                      : l10n.chatTyping(vm.typingName),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.label.copyWith(
                    color: c.brandDeep,
                    fontStyle: FontStyle.italic,
                  ),
                )
              else if (group)
                Text(
                  l10n.chatMembers(conv?.membersCount ?? 0),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.label.copyWith(color: c.textSecondary),
                )
              else if (openStore != null)
                Text(
                  l10n.chatSeeStore,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.label.copyWith(
                    color: c.brandDeep,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
    final header = Material(
      color: c.card,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, DymTokenSpace.s2, 4),
        child: Row(
          children: [
            IconButton(
              tooltip: l10n.authBack,
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            Expanded(
              child: (conv?.isGroup ?? false)
                  ? InkWell(
                      borderRadius: BorderRadius.circular(DymTokenRadius.chip),
                      onTap: openGroup,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: DymTokenSize.touchMin,
                        ),
                        child: identity,
                      ),
                    )
                  : openStore == null
                  ? identity
                  : InkWell(
                      borderRadius: BorderRadius.circular(DymTokenRadius.chip),
                      onTap: () => openStore(conv!.storeId),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: DymTokenSize.touchMin,
                        ),
                        child: identity,
                      ),
                    ),
            ),
            // Appels : à deux seulement.
            if (service.calls case final calls?
                when !(conv?.isGroup ?? false)) ...[
              IconButton(
                tooltip: l10n.callAudio,
                onPressed: () => _call(context, calls, CallKind.audio, name),
                icon: Icon(Icons.call_rounded, color: c.brandDeep),
              ),
              // Vidéo ouverte par le flag `calls_video` (spec 089).
              if (vm.videoCalls)
                IconButton(
                  tooltip: l10n.callVideo,
                  onPressed: () => _call(context, calls, CallKind.video, name),
                  icon: Icon(Icons.videocam_rounded, color: c.brandDeep),
                ),
            ],
            if (vm.ready)
              PopupMenuButton<String>(
                tooltip: l10n.chatMoreOptions,
                icon: const Icon(Icons.more_vert_rounded),
                onSelected: (value) {
                  if (value == 'group') openGroup();
                  if (value == 'search') vm.openSearch();
                  if (value == 'media') {
                    Navigator.of(context).push<void>(
                      MaterialPageRoute(builder: (_) => ChatMediaPage(vm: vm)),
                    );
                  }
                },
                itemBuilder: (_) => [
                  if (conv?.isGroup ?? false)
                    PopupMenuItem(
                      value: 'group',
                      child: ListTile(
                        leading: const Icon(Icons.groups_rounded),
                        title: Text(l10n.chatGroupInfo),
                      ),
                    ),
                  PopupMenuItem(
                    value: 'search',
                    child: ListTile(
                      leading: const Icon(Icons.search_rounded),
                      title: Text(l10n.chatSearchInThread),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'media',
                    child: ListTile(
                      leading: const Icon(Icons.perm_media_outlined),
                      title: Text(l10n.chatMediaTitle),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
    final searchHeader = Material(
      color: c.card,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, DymTokenSpace.s2, 4),
        child: Row(
          children: [
            IconButton(
              tooltip: l10n.chatClose,
              onPressed: vm.closeSearch,
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            Expanded(
              child: TextField(
                autofocus: true,
                onChanged: vm.setSearch,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: l10n.chatSearchInThread,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (!vm.ready) {
      return Scaffold(
        backgroundColor: c.background,
        body: SafeArea(
          child: Column(
            children: [
              header,
              Expanded(
                child: _State(
                  failure: vm.isBusy ? null : vm.failure,
                  onRetry: vm.load,
                ),
              ),
            ],
          ),
        ),
      );
    }
    final now = clock();
    final entries = vm.entries.reversed.toList();
    final order = vm.activeOrder;
    final openOrder = onOpenOrder;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: vm.searching
            ? Column(
                children: [
                  searchHeader,
                  Divider(height: 1, color: c.hairline),
                  Expanded(child: _SearchResults(vm: vm)),
                ],
              )
            : Column(
                children: [
                  header,
                  Divider(height: 1, color: c.hairline),
                  if ((conv?.orderId, orderHeader) case (
                    final id?,
                    final build?,
                  ))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: build(id),
                    )
                  else if (order != null)
                    _OrderBanner(
                      order: order,
                      total: vm.activeOrderTotal,
                      onOpen: openOrder == null
                          ? null
                          : () => openOrder(order.id),
                    ),
                  if (vm.offline) const _OfflineNote(),
                  Expanded(
                    child: entries.isEmpty
                        ? _EmptyThread(
                            name: name,
                            vendor: vendor,
                            orderThread: conv?.isOrderThread ?? false,
                            group: conv?.isGroup ?? false,
                          )
                        : ListView.builder(
                            reverse: true,
                            padding: EdgeInsets.symmetric(
                              horizontal: DymLayout.gutter(context),
                              vertical: DymTokenSpace.s2,
                            ),
                            itemCount: entries.length,
                            itemBuilder: (context, i) => DymContentWidth.form(
                              child: switch (entries[i]) {
                                ChatDayEntry(:final day) => _DaySeparator(
                                  label: chatDayLabel(context, day, now),
                                ),
                                ChatNewEntry(:final count) =>
                                  _NewMessagesSeparator(count: count),
                                final ChatMessageEntry e => _Bubble(
                                  entry: e,
                                  vm: vm,
                                  onAddToCart: onAddToCart,
                                  onOpenProduct: onOpenProduct,
                                ),
                                final ChatOutgoingEntry e => _OutgoingBubble(
                                  entry: e,
                                  vm: vm,
                                ),
                              },
                            ),
                          ),
                  ),
                  if (vm.sendFailure != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: DymTokenSpace.s3,
                        vertical: DymTokenSpace.s1,
                      ),
                      child: Text(
                        switch (vm.sendFailure) {
                          NetworkFailure() => l10n.errorOffline,
                          ValidationFailure(message: 'too_large') =>
                            l10n.chatDocumentTooLarge,
                          ValidationFailure(message: 'unsupported') =>
                            l10n.chatDocumentUnsupported,
                          ServerFailure(message: final m)
                              when m.contains('too_late') =>
                            l10n.chatDeleteTooLate,
                          _ => l10n.chatSendFailed,
                        },
                        style: t.label.copyWith(
                          color: c.pimentStrong,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  if (vm.pendingProductId != null)
                    DymContentWidth.form(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          DymTokenSpace.s3,
                          DymTokenSpace.s1,
                          DymTokenSpace.s3,
                          0,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: DymButton(
                                label: l10n.chatAttachProduct,
                                icon: Icons.sell_rounded,
                                variant: DymButtonVariant.secondary,
                                onPressed: vm.sendPendingProduct,
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.chatDismiss,
                              onPressed: vm.dismissPendingProduct,
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                      ),
                    ),
                  // Fil d'une commande terminée (spec 109) : lecture seule.
                  if (conv?.closed ?? false)
                    Padding(
                      padding: const EdgeInsets.all(DymTokenSpace.s3),
                      child: Text(
                        l10n.chatThreadClosed,
                        textAlign: TextAlign.center,
                        style: t.label.copyWith(color: c.textSecondary),
                      ),
                    )
                  else ...[
                    if (vm.quickReplies.isNotEmpty) _QuickReplies(vm: vm),
                    DymContentWidth.form(
                      child: _Composer(
                        vm: vm,
                        pickProducts: switch ((pickProducts, conv)) {
                          (final pick?, final conv?) => (context) => pick(
                            context,
                            conv.storeId,
                          ),
                          _ => null,
                        },
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
