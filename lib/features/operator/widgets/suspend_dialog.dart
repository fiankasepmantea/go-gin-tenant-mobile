import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/features/operator/data/operator_models.dart';

/// Asks to suspend a tenant, with an optional reason. Closes with the reason (empty for none), or null when cancelled.
class SuspendDialog extends StatefulWidget {
  const SuspendDialog({super.key, required this.tenant});

  final OperatorTenant tenant;

  @override
  State<SuspendDialog> createState() => _SuspendDialogState();
}

class _SuspendDialogState extends State<SuspendDialog> {
  final TextEditingController _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final scheme = Theme.of(context).colorScheme;
    final name = widget.tenant.name.isEmpty ? widget.tenant.code : widget.tenant.name;
    return AlertDialog(
      title: Text(s.t('operator.suspendTitle')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(s.t('operator.suspendBody', <String, Object>{'name': name})),
          const SizedBox(height: 12),
          TextField(controller: _reason, decoration: InputDecoration(labelText: s.t('operator.reason'))),
        ],
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s.t('form.cancel'))),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError),
          onPressed: () => Navigator.of(context).pop(_reason.text.trim()),
          child: Text(s.t('operator.suspend')),
        ),
      ],
    );
  }
}
