import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/widgets/notice_banner.dart';
import 'package:go_gin_tenant_mobile/features/auth/logic/auth_providers.dart';
import 'package:go_gin_tenant_mobile/features/auth/logic/otp_errors.dart';

/// Changes the e-mail address (`email`) or the WhatsApp number (`whatsapp`) of the signed-in user in two steps: the
/// new value is typed and a code is sent to it, then the code confirms it. Closes with true when the change is saved.
class ContactChangeDialog extends ConsumerStatefulWidget {
  const ContactChangeDialog({super.key, required this.channel});

  final String channel;

  @override
  ConsumerState<ContactChangeDialog> createState() => _ContactChangeDialogState();
}

class _ContactChangeDialogState extends ConsumerState<ContactChangeDialog> {
  final TextEditingController _contact = TextEditingController();
  final TextEditingController _code = TextEditingController();

  bool _busy = false;
  bool _codeSent = false;
  Object? _error;

  bool get _isEmail => widget.channel == 'email';

  @override
  void dispose() {
    _contact.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final contact = _contact.text.trim();
    if (_busy || contact.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).requestContactCode(channel: widget.channel, contact: contact);
      if (!mounted) return;
      setState(() => _codeSent = true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final code = _code.text.trim();
    if (_busy || code.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).changeContact(
            channel: widget.channel,
            contact: _contact.text.trim(),
            code: code,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return AlertDialog(
      title: Text(_isEmail ? s.t('contact.changeEmail') : s.t('contact.changePhone')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(s.t('contact.help')),
            const SizedBox(height: 16),
            if (_error != null) ...<Widget>[
              NoticeBanner(text: otpErrorText(s, _error!), isError: true),
              const SizedBox(height: 16),
            ],
            TextField(
              controller: _contact,
              enabled: !_codeSent && !_busy,
              decoration: InputDecoration(labelText: _isEmail ? s.t('contact.newEmail') : s.t('contact.newPhone')),
              keyboardType: _isEmail ? TextInputType.emailAddress : TextInputType.phone,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _sendCode(),
            ),
            if (_codeSent) ...<Widget>[
              const SizedBox(height: 16),
              Text(s.t('otp.sent'), style: Theme.of(context).textTheme.bodySmall),
              TextField(
                controller: _code,
                decoration: InputDecoration(labelText: s.t('otp.code'), counterText: ''),
                keyboardType: TextInputType.number,
                maxLength: 6,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(false), child: Text(s.t('form.cancel'))),
        FilledButton(
          onPressed: _busy ? null : (_codeSent ? _save : _sendCode),
          child: Text(_codeSent ? s.t('contact.confirm') : s.t('otp.send')),
        ),
      ],
    );
  }
}
