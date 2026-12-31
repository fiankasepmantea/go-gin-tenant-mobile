import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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

/// Sets a new password with the 6-digit code that was sent by e-mail or WhatsApp. The account fields come from the
/// forgot-password screen ([tenant], [identifier]) and can be typed when the user already has a code.
class ResetCodeScreen extends ConsumerStatefulWidget {
  const ResetCodeScreen({super.key, this.tenant, this.identifier, this.channel = 'email'});

  final String? tenant;
  final String? identifier;
  final String channel;

  @override
  ConsumerState<ResetCodeScreen> createState() => _ResetCodeScreenState();
}

class _ResetCodeScreenState extends ConsumerState<ResetCodeScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  late final TextEditingController _tenant;
  late final TextEditingController _identifier;
  final TextEditingController _code = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirm = TextEditingController();

  late String _channel;
  bool _submitting = false;
  bool _sending = false;
  bool _resent = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _tenant = TextEditingController(text: widget.tenant ?? ref.read(sessionProvider).tenant);
    _identifier = TextEditingController(text: widget.identifier ?? '');
    _channel = widget.channel == 'whatsapp' ? 'whatsapp' : 'email';
  }

  @override
  void dispose() {
    _tenant.dispose();
    _identifier.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _resend() async {
    if (_sending || _tenant.text.trim().isEmpty || _identifier.text.trim().isEmpty) return;
    setState(() {
      _sending = true;
      _resent = false;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).requestResetCode(
            tenantCode: Validators.normalizeTenant(_tenant.text),
            identifier: _identifier.text.trim(),
            channel: _channel,
          );
      if (!mounted) return;
      setState(() => _resent = true);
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
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).resetPasswordWithCode(
            tenantCode: Validators.normalizeTenant(_tenant.text),
            identifier: _identifier.text.trim(),
            code: _code.text.trim(),
            newPassword: _password.text,
          );
      if (!mounted) return;
      ref.read(sessionProvider.notifier).showNotice(SessionNotice.passwordReset);
      context.go('/login');
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final v = Validators(s);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('otp.title'))),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(s.t('otp.help', <String, Object>{'channel': s.t(_channel == 'email' ? 'otp.channelEmail' : 'otp.channelWhatsapp')})),
                    const SizedBox(height: 16),
                    if (_resent) ...<Widget>[
                      NoticeBanner(text: s.t('otp.sent')),
                      const SizedBox(height: 16),
                    ],
                    if (_error != null) ...<Widget>[
                      NoticeBanner(text: otpErrorText(s, _error!), isError: true),
                      const SizedBox(height: 16),
                    ],
                    TextFormField(
                      controller: _tenant,
                      decoration: InputDecoration(labelText: s.t('login.tenant')),
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      enableSuggestions: false,
                      keyboardType: TextInputType.url,
                      validator: v.tenant,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _identifier,
                      decoration: InputDecoration(labelText: s.t('forgot.identifier')),
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      enableSuggestions: false,
                      validator: v.required,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _code,
                      decoration: InputDecoration(labelText: s.t('otp.code'), counterText: ''),
                      textInputAction: TextInputAction.next,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      autocorrect: false,
                      enableSuggestions: false,
                      forceErrorText: hasFieldError(_error, 'code') ? s.t('otp.invalid') : null,
                      validator: v.required,
                    ),
                    const SizedBox(height: 16),
                    PasswordField(
                      controller: _password,
                      label: s.t('form.password'),
                      autofillHints: const <String>[AutofillHints.newPassword],
                      serverError: s.fieldError(_error, 'new_password'),
                      validator: v.password,
                    ),
                    const SizedBox(height: 16),
                    PasswordField(
                      controller: _confirm,
                      label: s.t('reset.confirm'),
                      autofillHints: const <String>[AutofillHints.newPassword],
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submit(),
                      validator: (String? value) => value == _password.text ? null : s.t('reset.mismatch'),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _submitting ? null : _submit,
                      child: _submitting
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(s.t('otp.reset')),
                    ),
                    const SizedBox(height: 16),
                    OtpChannelPicker(value: _channel, onChanged: (String value) => setState(() => _channel = value)),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _sending ? null : _resend,
                      child: Text(s.t('otp.resend')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
