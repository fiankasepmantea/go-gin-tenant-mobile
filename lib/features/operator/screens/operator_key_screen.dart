import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/app/api_providers.dart';
import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/widgets/notice_banner.dart';
import 'package:go_gin_tenant_mobile/core/widgets/password_field.dart';
import 'package:go_gin_tenant_mobile/features/operator/data/operator_repository.dart';
import 'package:go_gin_tenant_mobile/features/operator/logic/operator_providers.dart';

/// Asks for the operator key and checks it with one call before the console opens. The key is kept in memory only.
class OperatorKeyScreen extends ConsumerStatefulWidget {
  const OperatorKeyScreen({super.key});

  @override
  ConsumerState<OperatorKeyScreen> createState() => _OperatorKeyScreenState();
}

class _OperatorKeyScreenState extends ConsumerState<OperatorKeyScreen> {
  final TextEditingController _key = TextEditingController();

  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final key = _key.text.trim();
    if (_busy || key.isEmpty) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final s = context.s;
    try {
      // A throwaway repository: the key is stored only when the server accepted it.
      await OperatorRepository(ref.read(apiClientProvider), key).tenants();
      if (!mounted) return;
      ref.read(operatorKeyProvider.notifier).set(key);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        if (error.status == 401 || error.status == 403) {
          _message = s.t('operator.wrongKey');
        } else if (error.status == 404 || error.status == 501 || error.status == 503) {
          _message = s.t('operator.off');
        } else {
          _message = s.errorText(error);
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('operator.loginTitle')),
        leading: BackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/login')),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(s.t('operator.loginHelp')),
                  const SizedBox(height: 16),
                  if (_message != null) ...<Widget>[
                    NoticeBanner(text: _message!, isError: true),
                    const SizedBox(height: 16),
                  ],
                  PasswordField(
                    controller: _key,
                    label: s.t('operator.key'),
                    autofillHints: const <String>[],
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _open(),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _busy ? null : _open,
                    child: _busy
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(s.t('operator.open')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
