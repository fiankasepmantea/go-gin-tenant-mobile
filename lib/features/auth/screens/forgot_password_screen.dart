import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/app/session.dart';
import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/validation/validators.dart';
import 'package:go_gin_tenant_mobile/core/widgets/notice_banner.dart';
import 'package:go_gin_tenant_mobile/features/auth/logic/auth_providers.dart';
import 'package:go_gin_tenant_mobile/features/auth/logic/otp_errors.dart';

/// Asks the backend to send a reset link by e-mail, or a 6-digit code by e-mail or WhatsApp. The answer is the same
/// whether or not the account exists.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  late final TextEditingController _tenant;
  final TextEditingController _identifier = TextEditingController();

  /// `link`, `email` (a code by e-mail) or `whatsapp` (a code by WhatsApp).
  String _method = 'link';
  bool _submitting = false;
  bool _sent = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _tenant = TextEditingController(text: ref.read(sessionProvider).tenant);
  }

  @override
  void dispose() {
    _tenant.dispose();
    _identifier.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _error = null;
      _sent = false;
    });
    try {
      final tenant = Validators.normalizeTenant(_tenant.text);
      final identifier = _identifier.text.trim();
      if (_method == 'link') {
        await ref.read(authRepositoryProvider).forgotPassword(tenantCode: tenant, identifier: identifier);
        if (!mounted) return;
        setState(() => _sent = true);
      } else {
        await ref.read(authRepositoryProvider).requestResetCode(tenantCode: tenant, identifier: identifier, channel: _method);
        if (!mounted) return;
        // The code screen takes it from here.
        context.push(Uri(
          path: '/reset-code',
          queryParameters: <String, String>{'tenant': tenant, 'identifier': identifier, 'channel': _method},
        ).toString());
      }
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
      appBar: AppBar(title: Text(s.t('forgot.title'))),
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
                    Text(s.t('forgot.help')),
                    const SizedBox(height: 16),
                    Text(s.t('forgot.method'), style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      segments: <ButtonSegment<String>>[
                        ButtonSegment<String>(value: 'link', label: Text(s.t('forgot.viaLink'))),
                        ButtonSegment<String>(value: 'email', label: Text(s.t('forgot.viaEmailCode'))),
                        ButtonSegment<String>(value: 'whatsapp', label: Text(s.t('forgot.viaWhatsApp'))),
                      ],
                      selected: <String>{_method},
                      onSelectionChanged: _submitting ? null : (Set<String> next) => setState(() => _method = next.first),
                    ),
                    const SizedBox(height: 16),
                    if (_sent) ...<Widget>[
                      NoticeBanner(text: s.t('forgot.sent')),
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
                      textInputAction: TextInputAction.done,
                      autocorrect: false,
                      enableSuggestions: false,
                      onFieldSubmitted: (_) => _submit(),
                      validator: v.required,
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _submitting ? null : _submit,
                      child: _submitting
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(_method == 'link' ? s.t('forgot.submit') : s.t('forgot.sendCode')),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => context.push(_method == 'link' ? '/reset-password' : '/reset-code'),
                      child: Text(_method == 'link' ? s.t('forgot.haveToken') : s.t('forgot.haveCode')),
                    ),
                    TextButton(
                      onPressed: () => context.canPop() ? context.pop() : context.go('/login'),
                      child: Text(s.t('forgot.back')),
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
