part of 'chat_views.dart';

// ------------------------------------------------------------------ 61

/// Conversations (écran 61 ; « Mes messages » côté cliente).
class ConversationsView extends StackedView<ConversationsViewModel> {
  const new({
    required this.service,
    required this.onOpen,
    super.key,
    this.onBack,
    this.clock = DateTime.now,
    this.refreshEvery = const Duration(seconds: 60),
    this.embedded = false,
  });

  final ChatService service;
  final ValueChanged<String> onOpen;
  final VoidCallback? onBack;

  /// Dans la boîte de réception : ni retour ni titre, l'onglet les porte.
  final bool embedded;
  final DateTime Function() clock;
  final Duration? refreshEvery;

  @override
  ConversationsViewModel viewModelBuilder(BuildContext context) =>
      ConversationsViewModel(service: service, refreshEvery: refreshEvery);

  @override
  void onViewModelReady(ConversationsViewModel viewModel) => viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    ConversationsViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final now = clock();
    final back = onBack;
    final newGroup = IconButton(
      tooltip: l10n.chatNewGroup,
      onPressed: () async {
        final title = await askGroupName(context);
        if (title == null) return;
        final id = await vm.createFamilyGroup(title);
        if (id != null) onOpen(id);
      },
      icon: Icon(Icons.group_add_outlined, color: c.textPrimary),
    );
    final header = Row(
      children: [
        if (back != null)
          IconButton(
            tooltip: l10n.authBack,
            onPressed: back,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
        Expanded(
          child: embedded
              ? const SizedBox()
              : Text(l10n.chatMessagesTitle, style: t.display),
        ),
        if (vm.ready && vm.canCreateGroups) newGroup,
        if (vm.ready && vm.unread > 0 && !embedded)
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: DymTokenSpace.s2,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: c.brand,
              borderRadius: BorderRadius.circular(DymTokenRadius.chip),
            ),
            child: Text(
              l10n.chatUnread(vm.unread),
              style: t.label.copyWith(
                fontWeight: FontWeight.w600,
                color: c.onBrand,
              ),
            ),
          ),
      ],
    );
    final shown = vm.shown;
    // Intégrée : « nouveau groupe » rejoint la ligne des filtres.
    final showHeader = !embedded;
    return SafeArea(
      top: !embedded,
      bottom: !embedded,
      child: Column(
        children: [
          if (showHeader)
            DymContentWidth.form(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  DymLayout.gutter(context),
                  DymTokenSpace.s3,
                  DymLayout.gutter(context),
                  DymTokenSpace.s2,
                ),
                child: header,
              ),
            ),
          if (vm.ready && vm.offline) const _OfflineNote(),
          Expanded(
            child: !vm.ready
                ? _State(
                    failure: vm.isBusy ? null : vm.failure,
                    onRetry: vm.load,
                  )
                : RefreshIndicator(
                    onRefresh: vm.load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        DymLayout.gutter(context),
                        0,
                        DymLayout.gutter(context),
                        DymLayout.gutter(context),
                      ),
                      children: [
                        if (vm.searchable)
                          DymContentWidth.form(
                            child: Padding(
                              padding: const EdgeInsets.only(
                                bottom: DymTokenSpace.s2,
                              ),
                              child: DymTextField(
                                label: l10n.chatSearchConversations,
                                icon: Icons.search_rounded,
                                onChanged: vm.setQuery,
                              ),
                            ),
                          ),
                        if (embedded)
                          DymContentWidth.form(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: vm.conversations.isEmpty
                                        ? const SizedBox()
                                        : _FilterChips(vm: vm),
                                  ),
                                  if (vm.canCreateGroups) newGroup,
                                ],
                              ),
                            ),
                          )
                        else if (vm.conversations.isNotEmpty)
                          DymContentWidth.form(child: _FilterChips(vm: vm)),
                        if (vm.conversations.isEmpty)
                          DymStateView(
                            kind: DymStateKind.empty,
                            icon: Icons.chat_bubble_outline_rounded,
                            title: l10n.chatEmptyList,
                            message: '',
                          )
                        else if (shown.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(DymTokenSpace.s4),
                            child: Text(
                              l10n.chatFilterEmpty,
                              textAlign: TextAlign.center,
                              style: t.body.copyWith(color: c.textSecondary),
                            ),
                          ),
                        for (final conv in shown)
                          DymContentWidth.form(
                            child: _ConversationTile(
                              conversation: conv,
                              role: service.role,
                              now: now,
                              pinned: vm.pinned(conv),
                              onTap: () => onOpen(conv.id),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Toutes · Non lues · Commandes.
class _FilterChips extends StatelessWidget {
  const new({required this.vm});

  final ConversationsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final filters = [
      (ConversationFilter.all, l10n.chatFilterAll),
      (ConversationFilter.unread, l10n.chatFilterUnread),
      if (vm.hasOrderThreads)
        (ConversationFilter.orders, l10n.chatFilterOrders),
      if (vm.hasGroups) (ConversationFilter.groups, l10n.chatFilterGroups),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: DymTokenSpace.s2),
      child: Wrap(
        spacing: DymTokenSpace.s1,
        children: [
          for (final (filter, label) in filters)
            DymFilterChip(
              label: label,
              selected: vm.filter == filter,
              onTap: () => vm.setFilter(filter),
            ),
        ],
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const new({
    required this.conversation,
    required this.role,
    required this.now,
    required this.onTap,
    this.pinned = false,
  });

  final Conversation conversation;
  final ChatRole role;
  final DateTime now;
  final VoidCallback onTap;

  /// Fil d'une commande en cours, en tête.
  final bool pinned;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final name = conversation.title(role);
    final last = conversation.lastMessage;
    final at = conversation.lastMessageAt;
    final unread = conversation.unread > 0;
    final icon = _previewIcon(last?.kind);
    // Design « Raffiné » : ligne simple, sans cadre.
    return Padding(
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(DymTokenRadius.card),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                _Avatar(
                  name: name,
                  radius: 26,
                  icon: switch (conversation.kind) {
                    'family' => Icons.family_restroom_rounded,
                    'group_buy' => Icons.shopping_basket_rounded,
                    _ => null,
                  },
                ),
                const SizedBox(width: DymTokenSpace.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.body.copyWith(
                          fontSize: 16,
                          fontWeight: unread
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),
                      if (pinned)
                        Row(
                          children: [
                            Icon(
                              Icons.push_pin_rounded,
                              size: 14,
                              color: c.brandDeep,
                            ),
                            const SizedBox(width: 2),
                            Flexible(
                              child: Text(
                                // Livreur connu : « Commande en cours · avec
                                // Kossi ».
                                switch (conversation.courierName) {
                                  final courier? when courier.isNotEmpty =>
                                    '${l10n.chatPinnedOrder} · '
                                        '${l10n.chatWithCourier(courier)}',
                                  _ => l10n.chatPinnedOrder,
                                },
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.label.copyWith(
                                  color: c.brandDeep,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          if (icon != null) ...[
                            Icon(icon, size: 18, color: c.textSecondary),
                            const SizedBox(width: 4),
                          ],
                          Expanded(
                            child: Text(
                              // Groupe : « Awa : … » pour les autres.
                              switch ((conversation.isGroup, last)) {
                                (true, final m?)
                                    when !m.fromMe(role) &&
                                        (m.authorName ?? '').isNotEmpty =>
                                  '${m.authorName} : '
                                      '${chatPreview(l10n, m, role)}',
                                _ => chatPreview(l10n, last, role),
                              },
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.body.copyWith(
                                color: unread ? c.textPrimary : c.textSecondary,
                                fontWeight: unread ? FontWeight.w600 : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: DymTokenSpace.s2),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (at != null)
                      Text(
                        chatTime(context, at, now),
                        style: t.label.copyWith(
                          color: unread ? c.brandDeep : c.textSecondary,
                          fontWeight: unread ? FontWeight.w700 : null,
                        ),
                      ),
                    if (unread)
                      Container(
                        margin: const EdgeInsets.only(top: 4),
                        constraints: const BoxConstraints(minWidth: 26),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: c.brand,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          '${conversation.unread}',
                          textAlign: TextAlign.center,
                          style: t.label.copyWith(
                            fontWeight: FontWeight.w600,
                            color: c.onBrand,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
