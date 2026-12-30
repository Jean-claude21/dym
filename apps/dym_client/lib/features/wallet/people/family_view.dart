import 'package:dym_chat/dym_chat.dart' show textFromMinor;
import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/wallet/people/people_code_sheet.dart';
import 'package:dym_client/features/wallet/people/people_wallet_model.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// Famille : ce que chaque enfant a et dépense, ses règles, les invitations.
class FamilyView extends StatelessWidget {
  const new({required this.vm, super.key});

  final PeopleWalletViewModel vm;

  @override
  Widget build(BuildContext context) => ViewModelBuilder.reactive(
    viewModelBuilder: () => vm,
    disposeViewModel: false,
    builder: (context, vm, _) {
      final l10n = DymLocalizations.of(context);
      final t = context.dym.text;
      final c = context.dym.colors;
      final family = vm.family ?? const Family();
      final invitations = family.parents.where((p) => !p.active).toList();
      return Scaffold(
        backgroundColor: c.background,
        body: SafeArea(
          child: Column(
            children: [
              CartHeader(
                title: l10n.familyTitle,
                onBack: () => Navigator.maybePop(context),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                  children: [
                    for (final block in [
                      if (vm.actionFailure != null)
                        CartIssue(
                          label: peopleErrorText(l10n, vm.actionFailure),
                        ),
                      for (final p in invitations)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                l10n.familyInvitedBy(p.firstName),
                                style: t.title,
                              ),
                              const SizedBox(height: 12),
                              DymButton(
                                label: l10n.familyAccept,
                                variant: DymButtonVariant.secondary,
                                onPressed: vm.isBusy
                                    ? null
                                    : () => vm.accept(p),
                              ),
                            ],
                          ),
                        ),
                      if (family.children.isEmpty)
                        Text(
                          l10n.familyHint,
                          style: t.body.copyWith(color: c.textSecondary),
                        ),
                      for (final (i, child) in family.children.indexed) ...[
                        if (i > 0) Divider(height: 1, color: c.hairline),
                        _ChildRow(vm: vm, child: child),
                      ],
                    ])
                      DymContentWidth.form(child: block),
                  ],
                ),
              ),
              DymBottomAction(
                label: l10n.familyInvite,
                onPressed: vm.isBusy
                    ? null
                    : () async {
                        final code = await askPersonCode(context);
                        if (code != null) await vm.invite(code);
                      },
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Un enfant : son solde, sa journée, ses règles.
class _ChildRow extends StatelessWidget {
  const new({required this.vm, required this.child});

  final PeopleWalletViewModel vm;
  final FamilyMember child;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final t = context.dym.text;
    final c = context.dym.colors;
    final small = t.label.copyWith(color: c.textSecondary);
    final spent = child.spentTodayMinor ?? 0;
    final limit = child.dailyLimitMinor;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: c.muted,
                child: Text(
                  child.firstName.characters.firstOrNull?.toUpperCase() ?? '',
                  style: t.body.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  child.firstName,
                  style: t.body.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                child.active
                    ? vm.money(child.balanceMinor ?? 0)
                    : l10n.familyWaiting,
                style: child.active ? t.title : small,
              ),
            ],
          ),
          if (child.active) ...[
            const SizedBox(height: 12),
            if (limit != null && limit > 0) ...[
              // Jauge déjà dite en texte.
              ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: (spent / limit).clamp(0.0, 1.0),
                    minHeight: 4,
                    color: spent >= limit ? c.pimentStrong : c.brand,
                    backgroundColor: c.hairline,
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Text(
              limit == null
                  ? l10n.familySpentFree(vm.money(spent))
                  : l10n.familySpentOf(vm.money(spent), vm.money(limit)),
              style: t.label,
            ),
            if (child.allowanceMinor case final a?)
              Text(
                l10n.familyAllowance(vm.money(a), child.allowanceEveryDays),
                style: small,
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: vm.isBusy
                    ? null
                    : () => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        showDragHandle: true,
                        builder: (_) => _RulesSheet(vm: vm, child: child),
                      ),
                child: Text(l10n.familyRules),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Argent de poche, plafond du jour et rayons autorisés.
class _RulesSheet extends StatefulWidget {
  const new({required this.vm, required this.child});

  final PeopleWalletViewModel vm;
  final FamilyMember child;

  @override
  State<_RulesSheet> createState() => _RulesSheetState();
}

class _RulesSheetState extends State<_RulesSheet> {
  late final TextEditingController _allowance = _field(
    widget.child.allowanceMinor,
  );
  late final TextEditingController _limit = _field(
    widget.child.dailyLimitMinor,
  );
  late int _every = widget.child.allowanceEveryDays;
  late final Set<String> _allowed = {...widget.child.allowedCategories};

  TextEditingController _field(int? minor) => TextEditingController(
    text: minor == null
        ? ''
        : textFromMinor(minor, widget.vm.config?.currency.minorUnits ?? 0),
  );

  @override
  void dispose() {
    _allowance.dispose();
    _limit.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final vm = widget.vm;
    final child = widget.child;
    final allowance = vm.minor(_allowance.text);
    final limit = vm.minor(_limit.text);
    Navigator.pop(context);
    await vm.setRules(
      child,
      allowanceMinor: allowance,
      everyDays: _every,
      dailyLimitMinor: limit,
    );
    final before = {...child.allowedCategories};
    if (before.length != _allowed.length || !before.containsAll(_allowed)) {
      await vm.setCategories(child, _allowed.toList());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final t = context.dym.text;
    final c = context.dym.colors;
    final locale = Localizations.localeOf(context).languageCode;
    final aisles = widget.vm.config?.topCategories ?? const <Category>[];
    const amount = TextInputType.numberWithOptions(decimal: true);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.child.firstName, style: t.title),
            const SizedBox(height: 16),
            DymTextField(
              label: l10n.familyAllowanceLabel,
              controller: _allowance,
              keyboardType: amount,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (days, label) in [
                  (1, l10n.familyEveryDay),
                  (7, l10n.familyEveryWeek),
                  (30, l10n.familyEveryMonth),
                ])
                  DymFilterChip(
                    label: label,
                    selected: _every == days,
                    onTap: () => setState(() => _every = days),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            DymTextField(
              label: l10n.familyLimitLabel,
              controller: _limit,
              keyboardType: amount,
            ),
            if (aisles.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                l10n.familyCategoriesLabel,
                style: t.body.copyWith(fontWeight: FontWeight.w600),
              ),
              Text(
                _allowed.isEmpty
                    ? l10n.familyCategoriesAll
                    : l10n.familyCategoriesSome(_allowed.length),
                style: t.label.copyWith(color: c.textSecondary),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in aisles)
                    DymFilterChip(
                      label: a.label.resolve(locale),
                      selected: _allowed.contains(a.id),
                      onTap: () => setState(
                        () => _allowed.contains(a.id)
                            ? _allowed.remove(a.id)
                            : _allowed.add(a.id),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            DymButton(label: l10n.adminSave, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
