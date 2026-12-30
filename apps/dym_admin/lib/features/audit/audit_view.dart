import 'dart:convert';

import 'package:dym_admin/features/ops/admin_service.dart';
import 'package:dym_admin/features/ops/admin_texts.dart';
import 'package:dym_admin/features/ops/admin_widgets.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// Journal d'audit (écran 58) : recherche, filtres, avant et après.
class AdminAuditViewModel extends AdminViewModel {
  new({required this.service});

  final AdminService service;
  static const pageSize = 50;

  String _query = '';
  String? _action;
  String? _entityType;
  int _offset = 0;
  AdminAuditPage? _page;
  AdminAuditEntry? _selected;

  String? get action => _action;
  String? get entityType => _entityType;
  int get offset => _offset;
  AdminAuditPage? get page => _page;
  bool get ready => _page != null && !failed;
  AdminAuditEntry? get selected => _selected;
  bool get hasPrevious => _offset > 0;
  bool get hasNext => (_page?.total ?? 0) > _offset + pageSize;

  Future<void> load() => run(service.currencies, () async {
    final result = await service.audit(
      query: _query.isEmpty ? null : _query,
      action: _action,
      entityType: _entityType,
      offset: _offset,
    );
    if (result case Ok(:final value)) _page = value;
    return result.failureOrNull;
  });

  Future<void> search(String value) async {
    _query = value.trim();
    _offset = 0;
    await load();
  }

  Future<void> selectAction(String? value) async {
    _action = value;
    _offset = 0;
    await load();
  }

  Future<void> selectEntityType(String? value) async {
    _entityType = value;
    _offset = 0;
    await load();
  }

  Future<void> nextPage() async {
    if (!hasNext) return;
    _offset += pageSize;
    await load();
  }

  Future<void> previousPage() async {
    if (!hasPrevious) return;
    _offset = (_offset - pageSize).clamp(0, _offset);
    await load();
  }

  void open(AdminAuditEntry? entry) {
    _selected = entry;
    notifyListeners();
  }
}

/// Écran 58.
class AdminAuditView extends StackedView<AdminAuditViewModel> {
  const new({required this.service, super.key});

  final AdminService service;

  @override
  AdminAuditViewModel viewModelBuilder(BuildContext context) =>
      AdminAuditViewModel(service: service);

  @override
  void onViewModelReady(AdminAuditViewModel viewModel) => viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    AdminAuditViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final page = vm.page;
    final filters = Wrap(
      spacing: DymTokenSpace.s2,
      runSpacing: DymTokenSpace.s2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 340,
          child: DymTextField(
            label: l10n.adminAuditSearch,
            icon: Icons.search_rounded,
            textInputAction: TextInputAction.search,
            onSubmitted: vm.search,
          ),
        ),
        SizedBox(
          width: 260,
          child: DropdownButtonFormField<String?>(
            initialValue: vm.action,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.adminAuditAction),
            items: [
              DropdownMenuItem<String?>(child: Text(l10n.adminAll)),
              for (final a in page?.actions ?? const <String>[])
                DropdownMenuItem(
                  value: a,
                  child: Text(auditActionLabel(l10n, a)),
                ),
            ],
            onChanged: vm.selectAction,
          ),
        ),
        SizedBox(
          width: 220,
          child: DropdownButtonFormField<String?>(
            initialValue: vm.entityType,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.adminAuditEntity),
            items: [
              DropdownMenuItem<String?>(child: Text(l10n.adminAll)),
              for (final e in page?.entityTypes ?? const <String>[])
                DropdownMenuItem(
                  value: e,
                  child: Text(auditEntityLabel(l10n, e)),
                ),
            ],
            onChanged: vm.selectEntityType,
          ),
        ),
      ],
    );
    final dates = MaterialLocalizations.of(context);
    bool newDay(int i, List<AdminAuditEntry> all) =>
        i == 0 ||
        !DateUtils.isSameDay(
          all[i].occurredAt.toLocal(),
          all[i - 1].occurredAt.toLocal(),
        );
    Widget entry(AdminAuditEntry e) {
      final selected = vm.selected == e;
      final quiet = t.label.copyWith(
        color: c.textSecondary,
        fontWeight: FontWeight.w400,
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => vm.open(selected ? null : e),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: DymTokenSpace.s4,
                vertical: DymTokenSpace.s3,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          auditActionLabel(l10n, e.action),
                          style: t.body.copyWith(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          [
                            [
                              auditEntityLabel(l10n, e.entityType),
                              ?e.entityId,
                            ].join(' '),
                            ?e.reason,
                          ].join(' · '),
                          style: quiet,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: DymTokenSpace.s3),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(e.actorFirstName ?? '—', style: t.label),
                      Text(timeLabel(context, e.occurredAt), style: quiet),
                    ],
                  ),
                  const SizedBox(width: DymTokenSpace.s2),
                  Icon(
                    selected
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: c.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (selected) _Changes(entry: e),
        ],
      );
    }

    final table = !vm.ready || page == null
        ? AdminState(failure: vm.isBusy ? null : vm.failure, onRetry: vm.load)
        : AdminCard(
            padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (page.entries.isEmpty) AdminEmpty(l10n.adminNoAudit),
                for (final (i, e) in page.entries.indexed) ...[
                  if (newDay(i, page.entries))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        DymTokenSpace.s4,
                        DymTokenSpace.s3,
                        DymTokenSpace.s4,
                        0,
                      ),
                      child: Text(
                        dates.formatFullDate(e.occurredAt.toLocal()),
                        style: t.label.copyWith(color: c.textSecondary),
                      ),
                    )
                  else
                    Divider(height: 1, color: c.hairline),
                  entry(e),
                ],
                Row(
                  children: [
                    const SizedBox(width: DymTokenSpace.s4),
                    Expanded(
                      child: Text(
                        l10n.adminPageRange(
                          page.total == 0 ? 0 : vm.offset + 1,
                          vm.offset + page.entries.length,
                          page.total,
                        ),
                        style: t.label.copyWith(color: c.textSecondary),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.adminPrevious,
                      onPressed: vm.hasPrevious ? vm.previousPage : null,
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    IconButton(
                      tooltip: l10n.adminNext,
                      onPressed: vm.hasNext ? vm.nextPage : null,
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
              ],
            ),
          );
    return AdminPage(
      title: l10n.adminAuditTitle,
      subtitle: l10n.adminAuditSubtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          filters,
          const SizedBox(height: DymTokenSpace.s3),
          table,
        ],
      ),
    );
  }
}

/// Ce que l'action a changé, champ par champ : avant, puis après.
class _Changes extends StatelessWidget {
  const new({required this.entry});

  final AdminAuditEntry entry;

  static String _text(Object? value) => switch (value) {
    null => '—',
    Map() || List() => jsonEncode(value),
    _ => '$value',
  };

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final before = entry.before ?? const <String, dynamic>{};
    final after = entry.after ?? const <String, dynamic>{};
    final keys = [
      for (final k in {...before.keys, ...after.keys})
        if (_text(before[k]) != _text(after[k])) k,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DymTokenSpace.s4,
        0,
        DymTokenSpace.s4,
        DymTokenSpace.s4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.adminBeforeAfter,
            style: t.label.copyWith(color: c.textSecondary),
          ),
          if (keys.isEmpty) Text(l10n.adminNoChange, style: t.body),
          for (final k in keys)
            Padding(
              padding: const EdgeInsets.only(top: DymTokenSpace.s1),
              child: SelectableText.rich(
                TextSpan(
                  style: t.body,
                  children: [
                    TextSpan(
                      text: '$k : ',
                      style: TextStyle(color: c.textSecondary),
                    ),
                    TextSpan(text: _text(before[k])),
                    TextSpan(
                      text: '  →  ',
                      style: TextStyle(color: c.textSecondary),
                    ),
                    TextSpan(
                      text: _text(after[k]),
                      style: const TextStyle(fontWeight: FontWeight.w600),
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
