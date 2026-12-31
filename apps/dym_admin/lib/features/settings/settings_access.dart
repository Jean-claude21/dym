part of 'settings_view.dart';

/// Recherche (spec 028) : poids du classement et noms locaux du pays choisi.
class _Search extends StatelessWidget {
  const new({required this.vm});

  final AdminSettingsViewModel vm;

  static String weightLabel(DymLocalizations l10n, String key) => switch (key) {
    'weight_text' => l10n.adminWeightText,
    'weight_same_store' => l10n.adminWeightSameStore,
    'weight_open' => l10n.adminWeightOpen,
    'weight_rating' => l10n.adminWeightRating,
    'weight_price' => l10n.adminWeightPrice,
    _ => l10n.adminWeightSameZone,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final rule = vm.search.ruleFor(vm.country);
    final synonyms = vm.search.synonyms
        .where((s) => s.countryCode == vm.country || s.countryCode == null)
        .toList();

    Future<void> editWeights() async {
      final values = await showSettingDialog(
        context,
        title: l10n.adminEditRanking,
        fields: [
          for (final key in RankingRule.keys)
            SettingField(
              key,
              weightLabel(l10n, key),
              initial: '${rule.weights[key] ?? 0}',
              keyboard: TextInputType.number,
            ),
        ],
      );
      if (values == null) return;
      final weights = <String, int>{};
      for (final key in RankingRule.keys) {
        final v = int.tryParse(values[key]?.trim() ?? '');
        if (v == null || v < 0 || v > 100) return;
        weights[key] = v;
      }
      await vm.setRanking(weights);
    }

    Future<void> addSynonym() async {
      final values = await showSettingDialog(
        context,
        title: l10n.adminAddSynonym,
        fields: [
          SettingField('term', l10n.adminSynonymTerm),
          SettingField('synonyms', l10n.adminSynonymList),
        ],
      );
      if (values == null) return;
      final list = (values['synonyms'] ?? '')
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      final term = values['term']?.trim() ?? '';
      if (term.isEmpty || list.isEmpty) return;
      await vm.setSynonym(term, list);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.adminRankingHelp,
          style: t.body.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: DymTokenSpace.s2),
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final key in RankingRule.keys)
                AdminField(weightLabel(l10n, key), '${rule.weights[key] ?? 0}'),
            ],
          ),
        ),
        const SizedBox(height: DymTokenSpace.s3),
        Align(
          alignment: Alignment.centerLeft,
          child: DymButton(
            label: l10n.adminEditRanking,
            icon: Icons.tune_rounded,
            expanded: false,
            onPressed: vm.acting ? null : editWeights,
          ),
        ),
        const SizedBox(height: DymTokenSpace.s5),
        Text(l10n.adminSynonymsTitle, style: t.title),
        const SizedBox(height: DymTokenSpace.s2),
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (synonyms.isEmpty) AdminEmpty(l10n.adminNoData),
              for (final s in synonyms)
                ListTile(
                  title: Text(s.term),
                  subtitle: Text(s.synonyms.join(', ')),
                  trailing: IconButton(
                    tooltip: l10n.adminRemoveSynonym(s.term),
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: vm.acting
                        ? null
                        : () => vm.setSynonym(s.term, const []),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: DymTokenSpace.s3),
        Align(
          alignment: Alignment.centerLeft,
          child: DymButton(
            label: l10n.adminAddSynonym,
            icon: Icons.add_rounded,
            variant: DymButtonVariant.secondary,
            expanded: false,
            onPressed: vm.acting ? null : addSynonym,
          ),
        ),
      ],
    );
  }
}

/// Admins : par défaut (ADMIN_EMAILS), actifs et invitations en attente.
class _Admins extends StatefulWidget {
  const new({required this.vm});

  final AdminSettingsViewModel vm;

  @override
  State<_Admins> createState() => _AdminsState();
}

class _AdminsState extends State<_Admins> {
  final _email = TextEditingController();
  String _role = 'analyst';

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _invite() async {
    final email = _email.text.trim();
    if (!email.contains('@')) return;
    if (await widget.vm.inviteAdmin(email, role: _role)) _email.clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = widget.vm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.adminAdminsHelp,
          style: t.body.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: DymTokenSpace.s2),
        if (vm.managesAdmins)
          AdminCard(
            child: Wrap(
              spacing: DymTokenSpace.s3,
              runSpacing: DymTokenSpace.s3,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: [
                SizedBox(
                  width: 320,
                  child: DymTextField(
                    label: l10n.authEmailLabel,
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    onSubmitted: (_) => _invite(),
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: _RolePicker(
                    value: _role,
                    roles: vm.roles,
                    onChanged: (r) => setState(() => _role = r),
                  ),
                ),
                DymButton(
                  label: l10n.adminAdminsInvite,
                  icon: Icons.person_add_alt_1_rounded,
                  expanded: false,
                  loading: vm.acting,
                  onPressed: _invite,
                ),
              ],
            ),
          ),
        const SizedBox(height: DymTokenSpace.s3),
        AdminCard(
          child: Column(
            children: [
              if (vm.admins.isEmpty) AdminEmpty(l10n.adminNoData),
              for (final a in vm.admins)
                ListTile(
                  leading: Icon(
                    a.isActive
                        ? Icons.verified_user_rounded
                        : Icons.schedule_send_rounded,
                    color: a.isActive ? c.brandDeep : c.textSecondary,
                  ),
                  title: Text(a.email),
                  subtitle: Text(
                    [
                      adminRoleLabel(l10n, a.role),
                      if (a.firstName != null) a.firstName!,
                      if (a.isDefault) l10n.adminAdminsDefault,
                      if (a.isActive)
                        l10n.adminAdminsActive
                      else
                        l10n.adminAdminsPending,
                    ].join(' · '),
                  ),
                  trailing: a.isDefault || a.isMe || !vm.managesAdmins
                      ? null
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 180,
                              child: _RolePicker(
                                value: a.role,
                                roles: vm.roles,
                                onChanged: (r) => vm.setAdminRole(a, r),
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.adminAdminsRemove,
                              icon: const Icon(Icons.person_remove_rounded),
                              onPressed: vm.acting
                                  ? null
                                  : () => vm.removeAdmin(a),
                            ),
                          ],
                        ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Choix du rôle d'un admin (spec 085).
class _RolePicker extends StatelessWidget {
  const new({
    required this.value,
    required this.roles,
    required this.onChanged,
  });

  final String value;
  final List<String> roles;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return DropdownButtonFormField<String>(
      initialValue: roles.contains(value) ? value : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: l10n.adminRoleLabel),
      items: [
        for (final r in roles)
          DropdownMenuItem(value: r, child: Text(adminRoleLabel(l10n, r))),
      ],
      onChanged: (r) {
        if (r != null && r != value) onChanged(r);
      },
    );
  }
}

/// Clés MCP personnelles (spec 086) : un assistant (Claude…) pilote l'admin
/// et interroge les analytics avec les droits de l'admin. La clé n'est
/// montrée qu'une fois.
class _McpKeys extends StatefulWidget {
  const new({required this.vm});

  final AdminSettingsViewModel vm;

  @override
  State<_McpKeys> createState() => _McpKeysState();
}

class _McpKeysState extends State<_McpKeys> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    if (await widget.vm.createMcpKey(name)) _name.clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = widget.vm;
    final secret = vm.newMcpKey;
    final endpoint = vm.mcpEndpoint;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.adminMcpHelp, style: t.body.copyWith(color: c.textSecondary)),
        const SizedBox(height: DymTokenSpace.s2),
        if (secret != null)
          AdminCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.adminMcpNewKeyTitle, style: t.title),
                const SizedBox(height: DymTokenSpace.s2),
                _CopyLine(label: l10n.adminMcpKeyLabel, value: secret),
                if (endpoint != null)
                  _CopyLine(label: l10n.adminMcpEndpoint, value: endpoint),
                const SizedBox(height: DymTokenSpace.s2),
                Align(
                  alignment: Alignment.centerLeft,
                  child: DymButton(
                    label: l10n.adminMcpDone,
                    icon: Icons.check_rounded,
                    expanded: false,
                    onPressed: vm.forgetNewMcpKey,
                  ),
                ),
              ],
            ),
          )
        else
          AdminCard(
            child: Wrap(
              spacing: DymTokenSpace.s3,
              runSpacing: DymTokenSpace.s3,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: [
                SizedBox(
                  width: 320,
                  child: DymTextField(
                    label: l10n.adminMcpName,
                    controller: _name,
                    onSubmitted: (_) => _create(),
                  ),
                ),
                DymButton(
                  label: l10n.adminMcpCreate,
                  icon: Icons.key_rounded,
                  expanded: false,
                  loading: vm.acting,
                  onPressed: _create,
                ),
              ],
            ),
          ),
        const SizedBox(height: DymTokenSpace.s3),
        AdminCard(
          child: Column(
            children: [
              if (vm.mcpKeys.isEmpty) AdminEmpty(l10n.adminNoData),
              for (final k in vm.mcpKeys)
                ListTile(
                  leading: Icon(
                    k.revoked ? Icons.key_off_rounded : Icons.key_rounded,
                    color: k.revoked ? c.textSecondary : c.brandDeep,
                  ),
                  title: Text('${k.name} · …${k.hint}'),
                  subtitle: Text(
                    k.revoked
                        ? l10n.adminMcpRevoked
                        : switch (k.lastUsedAt) {
                            final at? => l10n.adminMcpLastUsed(
                              MaterialLocalizations.of(context)
                                  .formatShortDate(at.toLocal()),
                            ),
                            null => l10n.adminMcpNeverUsed,
                          },
                  ),
                  trailing: k.revoked
                      ? null
                      : TextButton.icon(
                          onPressed: vm.acting
                              ? null
                              : () => vm.revokeMcpKey(k),
                          icon: const Icon(Icons.block_rounded),
                          label: Text(l10n.adminMcpRevoke),
                        ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Valeur à copier (clé, adresse), sélectionnable.
class _CopyLine extends StatelessWidget {
  const new({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: DymTokenSpace.s2),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: t.label.copyWith(color: c.textSecondary)),
                SelectableText(value, style: t.body),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.adminMcpCopy,
            icon: const Icon(Icons.copy_rounded),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: value));
              if (context.mounted) {
                ScaffoldMessenger.maybeOf(
                  context,
                )?.showSnackBar(SnackBar(content: Text(l10n.adminMcpCopied)));
              }
            },
          ),
        ],
      ),
    );
  }
}
