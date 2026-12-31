import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/widgets/notice_banner.dart';
import 'package:go_gin_tenant_mobile/features/operator/data/operator_models.dart';
import 'package:go_gin_tenant_mobile/features/operator/logic/operator_providers.dart';

/// Changes the display name of a tenant (its code stays). Closes with true when saved.
class RenameDialog extends ConsumerStatefulWidget {
  const RenameDialog({super.key, required this.tenant});

  final OperatorTenant tenant;

  @override
  ConsumerState<RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends ConsumerState<RenameDialog> {
  late final TextEditingController _name = TextEditingController(text: widget.tenant.name);

  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final repository = ref.read(operatorRepositoryProvider);
    final name = _name.text.trim();
    if (_busy || repository == null || name.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await repository.rename(widget.tenant.code, name);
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
      title: Text(s.t('operator.renameTitle')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_error != null) ...<Widget>[
            NoticeBanner(text: s.errorText(_error!), isError: true),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _name,
            autofocus: true,
            decoration: InputDecoration(labelText: s.t('operator.name'), helperText: widget.tenant.code),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(false), child: Text(s.t('form.cancel'))),
        FilledButton(onPressed: _busy ? null : _save, child: Text(s.t('form.save'))),
      ],
    );
  }
}
