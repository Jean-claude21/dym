part of 'delivery_admin_views.dart';

// ------------------------------------------------------------------ comptes

class AdminAccountsViewModel extends BaseViewModel {
  new({required this.service});

  final DeliveryAdminService service;
  List<PendingAccount>? accounts;
  Failure? failure;

  Future<void> load() async {
    failure = null;
    switch (await service.pendingAccounts()) {
      case Ok(:final value):
        accounts = value;
      case Err(failure: final f):
        failure = f;
    }
    notifyListeners();
  }

  Future<void> review(
    PendingAccount a, {
    required bool approve,
    String? note,
  }) async {
    if (await runBusyFuture(service.review(a, approve: approve, note: note))
        case Err(failure: final f)) {
      failure = f;
    }
    await load();
  }
}

class AdminAccountsView extends StackedView<AdminAccountsViewModel> {
  const new({required this.service, super.key});

  final DeliveryAdminService service;

  @override
  AdminAccountsViewModel viewModelBuilder(BuildContext context) =>
      AdminAccountsViewModel(service: service);

  @override
  void onViewModelReady(AdminAccountsViewModel viewModel) =>
      unawaited(viewModel.load());

  @override
  Widget builder(
    BuildContext context,
    AdminAccountsViewModel vm,
    Widget? child,
  ) {
    final l10n = DymLocalizations.of(context);
    final accounts = vm.accounts;
    return AdminPage(
      title: l10n.adminAccountsTitle,
      child: accounts == null
          ? (vm.failure == null
                ? const Center(child: CircularProgressIndicator())
                : AdminState(failure: vm.failure, onRetry: vm.load))
          : accounts.isEmpty
          ? AdminEmpty(l10n.adminAccountsEmpty)
          : Column(
              children: [
                for (final a in accounts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: DymTokenSpace.s3),
                    child: AdminCard(
                      title: a.name,
                      trailing: AdminPill(
                        a.kind == 'store'
                            ? l10n.adminAccountStore
                            : l10n.adminAccountCourier,
                        icon: a.kind == 'store'
                            ? Icons.storefront_outlined
                            : Icons.two_wheeler_rounded,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            [a.countryCode, ?a.detail, ?a.contact].join(' · '),
                          ),
                          const SizedBox(height: DymTokenSpace.s2),
                          Wrap(
                            spacing: DymTokenSpace.s2,
                            children: [
                              FilledButton.icon(
                                onPressed: vm.isBusy
                                    ? null
                                    : () => vm.review(a, approve: true),
                                icon: const Icon(Icons.check_rounded),
                                label: Text(l10n.adminAccountApprove),
                              ),
                              OutlinedButton.icon(
                                onPressed: vm.isBusy
                                    ? null
                                    : () async {
                                        final note = await showReasonDialog(
                                          context,
                                          title: l10n.adminAccountReason,
                                          confirmLabel: l10n.adminAccountReject,
                                          destructive: true,
                                        );
                                        if (note != null) {
                                          await vm.review(
                                            a,
                                            approve: false,
                                            note: note,
                                          );
                                        }
                                      },
                                icon: const Icon(Icons.close_rounded),
                                label: Text(l10n.adminAccountReject),
                              ),
                            ],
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

// ------------------------------------------------------------------ incidents

class AdminIncidentsViewModel extends BaseViewModel {
  new({required this.service});

  final DeliveryAdminService service;
  List<DeliveryIncident>? incidents;
  Failure? failure;
  Timer? _timer;

  Future<void> start() async {
    // SOS : relu toutes les 30 s tant que la page est ouverte.
    _timer ??= Timer.periodic(const Duration(seconds: 30), (_) => load());
    await load();
  }

  Future<void> load() async {
    failure = null;
    switch (await service.incidents()) {
      case Ok(:final value):
        incidents = value;
      case Err(failure: final f):
        failure = f;
    }
    notifyListeners();
  }

  Future<void> resolve(DeliveryIncident i) async {
    await service.resolve(i);
    await load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

class AdminIncidentsView extends StackedView<AdminIncidentsViewModel> {
  const new({required this.service, super.key});

  final DeliveryAdminService service;

  @override
  AdminIncidentsViewModel viewModelBuilder(BuildContext context) =>
      AdminIncidentsViewModel(service: service);

  @override
  void onViewModelReady(AdminIncidentsViewModel viewModel) =>
      unawaited(viewModel.start());

  @override
  Widget builder(
    BuildContext context,
    AdminIncidentsViewModel vm,
    Widget? child,
  ) {
    final l10n = DymLocalizations.of(context);
    final list = vm.incidents;
    final c = context.dym.colors;
    return AdminPage(
      title: l10n.adminIncidentsTitle,
      child: list == null
          ? (vm.failure == null
                ? const Center(child: CircularProgressIndicator())
                : AdminState(failure: vm.failure, onRetry: vm.load))
          : list.isEmpty
          ? AdminEmpty(l10n.adminIncidentsEmpty)
          : Column(
              children: [
                for (final i in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: DymTokenSpace.s3),
                    child: AdminCard(
                      borderColor: i.sos ? c.piment : null,
                      title: i.courierName,
                      trailing: AdminPill(
                        i.sos
                            ? l10n.adminIncidentSos
                            : l10n.adminIncidentUnreachable,
                        tone: i.sos ? AdminTone.danger : AdminTone.warning,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SelectableText(i.courierPhone),
                          Text(
                            [
                              TimeOfDay.fromDateTime(i.createdAt.toLocal())
                                  .format(context),
                              if (i.position case final p?)
                                [
                                  p.latitude.toStringAsFixed(5),
                                  p.longitude.toStringAsFixed(5),
                                ].join(', '),
                              ?i.note,
                            ].join(' · '),
                          ),
                          const SizedBox(height: DymTokenSpace.s2),
                          OutlinedButton.icon(
                            onPressed: () => vm.resolve(i),
                            icon: const Icon(Icons.task_alt_rounded),
                            label: Text(l10n.adminIncidentResolve),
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
