import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/validation/validators.dart';
import 'package:go_gin_tenant_mobile/core/widgets/notice_banner.dart';
import 'package:go_gin_tenant_mobile/core/widgets/password_field.dart';
import 'package:go_gin_tenant_mobile/features/operator/logic/operator_providers.dart';

/// Creates a tenant with its first administrator (the tenant gets an admin group with full access). Closes with the
/// new tenant, or null when cancelled.
class NewTenantDialog extends ConsumerStatefulWidget {
  const NewTenantDialog({super.key});

  @override
  ConsumerState<NewTenantDialog> createState() => _NewTenantDialogState();
}

class _NewTenantDialogState extends ConsumerState<NewTenantDialog> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _code = TextEditingController();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _adminUsername = TextEditingController();
  final TextEditingController _adminEmail = TextEditingController();
  final TextEditingController _adminName = TextEditingController();
  final TextEditingController _adminPassword = TextEditingController();

  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _adminUsername.dispose();
    _adminEmail.dispose();
    _adminName.dispose();
    _adminPassword.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final repository = ref.read(operatorRepositoryProvider);
    if (_busy || repository == null) return;
    if (_error != null) {
      // Drop the server's field messages first (forceErrorText would make validate() fail again).
      setState(() => _error = null);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    try {
      final tenant = await repository.create(
        code: Validators.normalizeTenant(_code.text),
        name: _name.text.trim(),
        adminUsername: _adminUsername.text.trim(),
        adminEmail: _adminEmail.text.trim(),
        adminName: _adminName.text.trim(),
        adminPassword: _adminPassword.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(tenant);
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
    final v = Validators(s);
    return AlertDialog(
      title: Text(s.t('operator.newTitle')),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(s.t('operator.newHelp')),
              const SizedBox(height: 12),
              if (_error != null) ...<Widget>[
                NoticeBanner(text: s.errorText(_error!), isError: true),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _code,
                decoration: InputDecoration(
                  labelText: s.t('operator.code'),
                  helperText: s.t('operator.codeHelp'),
                  helperMaxLines: 2,
                ),
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.next,
                forceErrorText: s.fieldError(_error, 'code'),
                validator: v.tenant,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _name,
                decoration: InputDecoration(labelText: s.t('operator.name')),
                textInputAction: TextInputAction.next,
                forceErrorText: s.fieldError(_error, 'name'),
                validator: v.required,
              ),
              const SizedBox(height: 20),
              Text(s.t('operator.adminSection'), style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              TextFormField(
                controller: _adminUsername,
                decoration: InputDecoration(labelText: s.t('operator.adminUsername')),
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.next,
                validator: v.username,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _adminEmail,
                decoration: InputDecoration(labelText: s.t('operator.adminEmail')),
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.next,
                validator: v.email,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _adminName,
                decoration: InputDecoration(labelText: s.t('operator.adminName')),
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: v.name,
              ),
              const SizedBox(height: 12),
              PasswordField(
                controller: _adminPassword,
                label: s.t('operator.adminPassword'),
                autofillHints: const <String>[AutofillHints.newPassword],
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _create(),
                validator: v.password,
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: Text(s.t('form.cancel'))),
        FilledButton(onPressed: _busy ? null : _create, child: Text(s.t('operator.new'))),
      ],
    );
  }
}
