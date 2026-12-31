part of 'disputes_views.dart';

// ------------------------------------------------------------------ 50

/// Écran 50 : mon signalement (fil, décision, réponse).
class DisputeView extends StackedView<DisputeViewModel> {
  const new({
    required this.service,
    required this.orderId,
    required this.onBack,
    super.key,
    this.clock = DateTime.now,
  });

  final OrdersService service;
  final String orderId;
  final VoidCallback onBack;
  final DateTime Function() clock;

  @override
  DisputeViewModel viewModelBuilder(BuildContext context) =>
      DisputeViewModel(service: service, orderId: orderId);

  @override
  void onViewModelReady(DisputeViewModel viewModel) => viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    DisputeViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final d = vm.dispute;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            CartHeader(
              title: l10n.disputeMine,
              subtitle: d?.storeName,
              onBack: onBack,
            ),
            Expanded(
              child: !vm.ready || d == null
                  ? DiscoveryState(
                      failure: vm.isBusy ? null : vm.failure,
                      onRetry: vm.load,
                    )
                  : _Thread(vm: vm, dispute: d, now: clock()),
            ),
          ],
        ),
      ),
    );
  }
}

class _Thread extends StatefulWidget {
  const new({required this.vm, required this.dispute, required this.now});

  final DisputeViewModel vm;
  final Dispute dispute;
  final DateTime now;

  @override
  State<_Thread> createState() => _ThreadState();
}

class _ThreadState extends State<_Thread> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final d = widget.dispute;
    final vm = widget.vm;
    final refund = d.refundMinor == null ? null : vm.money(d.refundMinor!);
    final children = <Widget>[
      CartCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: DymTokenSpace.s2,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: d.isOpen ? c.tintVertTendre : c.muted,
                borderRadius: BorderRadius.circular(DymTokenRadius.chip),
              ),
              child: Text(
                d.isOpen ? l10n.disputeOpenStatus : l10n.disputeResolvedStatus,
                style: t.label.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: DymTokenSpace.s1),
            Text(
              '${disputeReasonLabel(l10n, d.reason)} · '
              '${timeAgo(l10n, d.createdAt, widget.now)}',
              style: t.label.copyWith(color: c.textSecondary, fontSize: 15),
            ),
            if (!d.isOpen)
              Padding(
                padding: const EdgeInsets.only(top: DymTokenSpace.s1),
                child: Text(
                  refund == null
                      ? l10n.disputeNoAction
                      : l10n.disputeRefunded(refund.format()),
                  style: t.title.copyWith(fontSize: 16),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: DymTokenSpace.s3),
      if (d.photoKeys.isNotEmpty) ...[
        Text(
          l10n.disputePhotosSent,
          style: t.body.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: DymTokenSpace.s2),
        Wrap(
          spacing: DymTokenSpace.s2,
          runSpacing: DymTokenSpace.s2,
          children: [
            for (final key in d.photoKeys)
              ClipRRect(
                borderRadius: BorderRadius.circular(DymTokenRadius.tile),
                child: SizedBox.square(
                  dimension: 88,
                  child: switch (vm.photoUrls[key]) {
                    final url? => Image(
                      image: dymNetworkImage(url),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => ColoredBox(color: c.muted),
                    ),
                    null => ColoredBox(
                      color: c.muted,
                      child: Icon(Icons.photo_outlined, color: c.textSecondary),
                    ),
                  },
                ),
              ),
          ],
        ),
        const SizedBox(height: DymTokenSpace.s3),
      ],
      for (final m in d.messages)
        Padding(
          padding: const EdgeInsets.only(bottom: DymTokenSpace.s2),
          child: Container(
            padding: const EdgeInsets.all(DymTokenSpace.s3),
            decoration: BoxDecoration(
              color: switch (m.authorRole) {
                'vendor' => c.tintVertTendre,
                'admin' => c.muted,
                _ => c.card,
              },
              borderRadius: BorderRadius.circular(DymTokenRadius.tile),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(switch (m.authorRole) {
                  'vendor' => d.storeName ?? '',
                  'admin' => l10n.disputeTeam,
                  _ => l10n.disputeYou,
                }, style: t.title.copyWith(fontSize: 15, color: c.brandDeep)),
                Text(m.body, style: t.body),
                Text(
                  timeAgo(l10n, m.createdAt, widget.now),
                  style: t.label.copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
        ),
      if (vm.sendFailure != null)
        CartIssue(
          label: vm.sendFailure is NetworkFailure
              ? l10n.errorOffline
              : l10n.errorGeneric,
        ),
    ];
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            children: [
              for (final w in children) DymContentWidth.form(child: w),
            ],
          ),
        ),
        if (d.isOpen)
          DymContentWidth.form(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: DymTextField(
                      label: l10n.disputeWriteMessage,
                      hint: l10n.disputeWriteMessage,
                      controller: _text,
                      maxLength: 1000,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                  ),
                  const SizedBox(width: DymTokenSpace.s2),
                  IconButton.filled(
                    tooltip: l10n.disputeSendMessage,
                    style: IconButton.styleFrom(
                      backgroundColor: c.brand,
                      minimumSize: const Size(52, 52),
                    ),
                    onPressed: vm.sending
                        ? null
                        : () async {
                            if (await vm.send(_text.text)) _text.clear();
                          },
                    icon: Icon(Icons.send_rounded, color: c.onBrand),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Appareil photo ou galerie.
Future<PhotoSource?> _pickSource(BuildContext context) {
  final l10n = DymLocalizations.of(context);
  return showModalBottomSheet<PhotoSource>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            minTileHeight: 56,
            leading: const Icon(Icons.photo_camera_rounded),
            title: Text(l10n.photoTake),
            onTap: () => Navigator.of(sheet).pop(PhotoSource.camera),
          ),
          ListTile(
            minTileHeight: 56,
            leading: const Icon(Icons.photo_library_rounded),
            title: Text(l10n.photoFromGallery),
            onTap: () => Navigator.of(sheet).pop(PhotoSource.gallery),
          ),
        ],
      ),
    ),
  );
}
