import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/app/session.dart';
import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/validation/validators.dart';
import 'package:go_gin_tenant_mobile/core/widgets/notice_banner.dart';
import 'package:go_gin_tenant_mobile/core/widgets/password_field.dart';
import 'package:go_gin_tenant_mobile/features/auth/logic/auth_providers.dart';
import 'package:go_gin_tenant_mobile/features/auth/logic/otp_errors.dart';
import 'package:go_gin_tenant_mobile/features/auth/widgets/otp_channel_picker.dart';

/// Changes the own password. When the server asks for a one-time code (a `validation_failed` on the field `code`), the
/// form shows the channel choice and the code input; the code goes with the next try.
class ChangePasswordForm extends ConsumerStatefulWidget {
  const ChangePasswordForm({super.key});

  @override
  ConsumerState<ChangePasswordForm> createState() => _ChangePasswordFormState();
}

class _ChangePasswordFormState extends ConsumerState<ChangePasswordForm> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _current = TextEditingController();
  final TextEditingController _new = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  final TextEditingController _code = TextEditingController();

  bool _submitting = false;
  bool _needCode = false;
  bool _sending = false;
  bool _codeSent = false;
  String _channel = 'email';
  Object? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).requestChangeCode(_channel);
      if (!mounted) return;
      setState(() => _codeSent = true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_error != null) {
      // Drop the server's field messages first (forceErrorText would make validate() fail again).
      setState(() => _error = null);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _submitting = true);
    try {
      await ref.read(authRepositoryProvider).changePassword(
            currentPassword: _current.text,
            newPassword: _new.text,
            otp: _needCode ? _code.text.trim() : null,
          );
      // The server ended every session, this one included: sign in again with the new password.
      ref.read(sessionProvider.notifier).signedOut(notice: SessionNotice.passwordChanged);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        if (hasFieldError(error, 'code')) _needCode = true;
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final v = Validators(s);
    final error = _error;
    // The first time the server asks for a code it is an invitation, not a mistake.
    final asking = error != null && hasFieldError(error, 'code') && !_codeSent;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (error != null) ...<Widget>[
            NoticeBanner(text: asking ? s.t('otp.needed') : otpErrorText(s, error), isError: !asking),
            const SizedBox(height: 16),
          ],
          PasswordField(
            controller: _current,
            label: s.t('account.current'),
            serverError: s.fieldError(error, 'current_password'),
            validator: v.required,
          ),
          const SizedBox(height: 16),
          PasswordField(
            controller: _new,
            label: s.t('form.password'),
            autofillHints: const <String>[AutofillHints.newPassword],
            serverError: s.fieldError(error, 'new_password'),
            validator: v.password,
          ),
          const SizedBox(height: 16),
          PasswordField(
            controller: _confirm,
            label: s.t('reset.confirm'),
            autofillHints: const <String>[AutofillHints.newPassword],
            textInputAction: _needCode ? TextInputAction.next : TextInputAction.done,
            onSubmitted: _needCode ? null : (_) => _submit(),
            validator: (String? value) => value == _new.text ? null : s.t('reset.mismatch'),
          ),
          if (_needCode) ...<Widget>[
            const SizedBox(height: 16),
            OtpChannelPicker(value: _channel, onChanged: (String value) => setState(() => _channel = value)),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: _sending ? null : _sendCode,
                child: Text(_codeSent ? s.t('otp.resend') : s.t('otp.send')),
              ),
            ),
            if (_codeSent) ...<Widget>[
              const SizedBox(height: 8),
              Text(s.t('otp.sent'), style: Theme.of(context).textTheme.bodySmall),
            ],
            const SizedBox(height: 16),
            TextFormField(
              controller: _code,
              decoration: InputDecoration(labelText: s.t('otp.code'), counterText: ''),
              textInputAction: TextInputAction.done,
              keyboardType: TextInputType.number,
              maxLength: 6,
              autocorrect: false,
              enableSuggestions: false,
              onFieldSubmitted: (_) => _submit(),
              validator: v.required,
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(s.t('account.submit')),
          ),
        ],
      ),
    );
  }
}
