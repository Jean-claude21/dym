import 'dart:async';

import 'package:dym_auth/src/auth_flow_viewmodel.dart';
import 'package:dym_auth/src/widgets/step_scaffold.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Entrer par email : Google d'abord (un geste), puis créer un compte ou se
/// connecter avec un mot de passe, ou recevoir un code.
class EmailStep extends StatefulWidget {
  const new({required this.viewModel, super.key});

  final AuthFlowViewModel viewModel;

  @override
  State<EmailStep> createState() => _EmailStepState();
}

class _EmailStepState extends State<EmailStep> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.viewModel.email,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final creating = vm.creating;
    final submit = creating ? vm.submitSignUp : vm.submitPassword;
    return StepScaffold(
      title: creating ? l10n.authSignUpTitle : l10n.authSignInPassword,
      onBack: vm.back,
      children: [
        if (vm.googleAvailable) ...[
          DymButton(
            label: l10n.authContinueGoogle,
            variant: DymButtonVariant.surface,
            leading: const DymGoogleLogo(),
            onPressed: vm.isBusy ? null : vm.chooseGoogle,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              children: [
                Expanded(child: Divider(height: 1, color: c.hairline)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    l10n.authOrEmail,
                    style: t.label.copyWith(color: c.textSecondary),
                  ),
                ),
                Expanded(child: Divider(height: 1, color: c.hairline)),
              ],
            ),
          ),
        ],
        DymTextField(
          label: l10n.authEmailLabel,
          controller: _controller,
          hint: l10n.authEmailHint,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
          onChanged: vm.setEmail,
          status: vm.authError == AuthError.emailInvalid
              ? DymFieldStatus.error
              : DymFieldStatus.none,
          message: l10n.authEmailInvalid,
        ),
        const SizedBox(height: DymTokenSpace.s3),
        _PasswordFields(
          viewModel: vm,
          confirm: creating,
          onSubmitted: () => unawaited(submit()),
        ),
        if (vm.authError case final error?
            when !const {
              AuthError.emailInvalid,
              AuthError.passwordTooShort,
              AuthError.passwordsDiffer,
            }.contains(error))
          AuthErrorBanner(error: error),
        if (creating)
          const SizedBox(height: DymTokenSpace.s4)
        else
          Align(
            alignment: Alignment.centerRight,
            child: _Link(
              label: l10n.authForgotPassword,
              onPressed: vm.isBusy ? null : vm.requestReset,
            ),
          ),
        // Le bouton suit le dernier champ : aucun trajet jusqu'en bas.
        DymButton(
          label: creating ? l10n.authCreateAction : l10n.authSignInPassword,
          loading: vm.isBusy,
          onPressed: submit,
        ),
        if (!creating) ...[
          const SizedBox(height: DymTokenSpace.s2),
          DymButton(
            label: l10n.authUseCode,
            variant: DymButtonVariant.secondary,
            onPressed: vm.isBusy ? null : vm.submitEmail,
          ),
        ],
        const SizedBox(height: DymTokenSpace.s2),
        Center(
          child: _Link(
            label: creating ? l10n.authHaveAccount : l10n.authNoAccount,
            onPressed: vm.isBusy ? null : vm.toggleCreating,
          ),
        ),
      ],
    );
  }
}

class _Link extends StatelessWidget {
  const new({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      minimumSize: const Size(48, DymTokenSize.touchMin),
      padding: EdgeInsets.zero,
      foregroundColor: context.dym.colors.brandDeep,
      textStyle: context.dym.text.body.copyWith(fontWeight: FontWeight.w600),
    ),
    child: Text(label, textAlign: TextAlign.center),
  );
}

/// Mot de passe, demandé deux fois quand on le crée.
class _PasswordFields extends StatelessWidget {
  const new({
    required this.viewModel,
    required this.confirm,
    required this.onSubmitted,
  });

  final AuthFlowViewModel viewModel;
  final bool confirm;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final l10n = DymLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DymPasswordField(
          key: const ValueKey('password'),
          label: confirm ? l10n.authNewPassword : l10n.authPasswordLabel,
          showLabel: l10n.passwordShow,
          hideLabel: l10n.passwordHide,
          onChanged: vm.setPassword,
          onSubmitted: confirm ? null : (_) => onSubmitted(),
          isNew: confirm,
          error: vm.authError == AuthError.passwordTooShort
              ? l10n.authPasswordTooShort
              : null,
        ),
        if (confirm) ...[
          const SizedBox(height: DymTokenSpace.s3),
          DymPasswordField(
            key: const ValueKey('password-again'),
            label: l10n.authPasswordAgain,
            showLabel: l10n.passwordShow,
            hideLabel: l10n.passwordHide,
            onChanged: vm.setPasswordAgain,
            onSubmitted: (_) => onSubmitted(),
            isNew: true,
            error: vm.authError == AuthError.passwordsDiffer
                ? l10n.authPasswordsDiffer
                : null,
          ),
        ],
      ],
    );
  }
}

/// Mot de passe oublié : le code reçu par email, puis le nouveau mot de passe.
class ResetStep extends StatelessWidget {
  const new({required this.viewModel, super.key});

  final AuthFlowViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final l10n = DymLocalizations.of(context);
    return StepScaffold(
      title: l10n.authResetTitle,
      subtitle: Text(l10n.authResetSentTo(vm.email.trim())),
      onBack: vm.back,
      children: [
        DymCodeInput(
          label: l10n.authCodeLabel,
          onChanged: vm.setResetCode,
          error: vm.authError == AuthError.codeWrong,
          enabled: !vm.isBusy,
        ),
        const SizedBox(height: DymTokenSpace.s4),
        _PasswordFields(
          viewModel: vm,
          confirm: true,
          onSubmitted: () => unawaited(vm.submitReset()),
        ),
        if (vm.authError case final error?
            when error != AuthError.passwordTooShort &&
                error != AuthError.passwordsDiffer)
          AuthErrorBanner(error: error),
        const SizedBox(height: DymTokenSpace.s4),
        DymButton(
          label: l10n.authResetAction,
          loading: vm.isBusy,
          onPressed: vm.submitReset,
        ),
        const SizedBox(height: DymTokenSpace.s2),
        Center(
          child: _Link(
            label: vm.canResend
                ? l10n.authResend
                : l10n.authResendIn(vm.resendSeconds),
            onPressed: vm.canResend ? vm.requestReset : null,
          ),
        ),
      ],
    );
  }
}
