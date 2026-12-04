import 'dart:async';

import 'package:dym_chat/dym_chat.dart';
import 'package:dym_client/features/orders/orders_service.dart';
import 'package:dym_client/features/orders/orders_views.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Non-lus de la boîte de réception : notifications (suivies en direct par
/// [OrdersService.unread]) plus messages (lus à l'ouverture et à chaque
/// [refresh], sans interrogation régulière).
class InboxUnread extends ValueNotifier<int> {
  new({required this.orders, this.chat}) : super(0) {
    orders.unread.addListener(_sum);
    _sum();
  }

  final OrdersService orders;
  final ChatService? chat;
  int _messages = 0;

  void _sum() => value = orders.unread.value + _messages;

  /// Relit les deux compteurs.
  Future<void> refresh() async {
    await orders.refreshUnread();
    if (chat case final chat?) {
      if (await chat.unreadCount() case Ok(:final value)) _messages = value;
    }
    _sum();
  }

  @override
  void dispose() {
    orders.unread.removeListener(_sum);
    super.dispose();
  }
}

/// Boîte de réception (décision 0025) : messages et notifications dans un
/// seul écran, en deux onglets.
class InboxView extends StatelessWidget {
  const new({
    required this.orders,
    required this.chat,
    required this.onBack,
    required this.onOpenConversation,
    required this.onOpenOrder,
    super.key,
    this.onOpenCart,
    this.onOpenShoppingList,
    this.onOpenSpace,
    this.onRetryPayment,
    this.onReview,
    this.initialTab = 0,
    this.clock = DateTime.now,
    this.refreshEvery = const Duration(seconds: 60),
  });

  final OrdersService orders;
  final ChatService chat;
  final VoidCallback onBack;
  final ValueChanged<String> onOpenConversation;
  final ValueChanged<String> onOpenOrder;
  final VoidCallback? onOpenCart;
  final ValueChanged<String>? onOpenShoppingList;
  final ValueChanged<String>? onOpenSpace;
  final ValueChanged<String>? onRetryPayment;
  final void Function(String orderId, String storeName)? onReview;

  /// 0 : messages, 1 : notifications.
  final int initialTab;
  final DateTime Function() clock;

  /// Rafraîchissement de la liste des messages ; nul : jamais (tests).
  final Duration? refreshEvery;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: Scaffold(
        backgroundColor: c.card,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 56,
                child: Row(
                  children: [
                    const SizedBox(width: 4),
                    IconButton(
                      onPressed: onBack,
                      tooltip: l10n.authBack,
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  DymPageMetrics.gutter,
                  4,
                  DymPageMetrics.gutter,
                  8,
                ),
                child: Semantics(
                  header: true,
                  child: Text(l10n.inboxTitle, style: t.display),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: c.hairline)),
                ),
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  padding: const EdgeInsets.symmetric(
                    horizontal: DymPageMetrics.gutter - 12,
                  ),
                  labelColor: c.textPrimary,
                  unselectedLabelColor: c.textSecondary,
                  labelStyle: t.body.copyWith(fontWeight: FontWeight.w700),
                  unselectedLabelStyle: t.body,
                  indicatorColor: c.brand,
                  indicatorSize: TabBarIndicatorSize.label,
                  dividerColor: Colors.transparent,
                  tabs: [
                    Tab(text: l10n.chatMessagesTitle),
                    Tab(text: l10n.notificationsTitle),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    ConversationsView(
                      service: chat,
                      onOpen: onOpenConversation,
                      clock: clock,
                      refreshEvery: refreshEvery,
                      embedded: true,
                    ),
                    NotificationsView(
                      service: orders,
                      onBack: onBack,
                      onOpenOrder: onOpenOrder,
                      onOpenCart: onOpenCart,
                      onOpenConversation: onOpenConversation,
                      onOpenShoppingList: onOpenShoppingList,
                      onOpenSpace: onOpenSpace,
                      onRetryPayment: onRetryPayment,
                      onReview: onReview,
                      clock: clock,
                      embedded: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
