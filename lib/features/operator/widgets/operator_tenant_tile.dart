import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/features/operator/data/operator_models.dart';
import 'package:go_gin_tenant_mobile/features/operator/widgets/operator_state_chip.dart';

/// What the operator can do with one tenant.
enum OperatorAction { contract, rename, suspend, resume }

/// One tenant of the console: name, code, state, the contract in a line, and a menu of actions. A tap opens the contract.
class OperatorTenantTile extends StatelessWidget {
  const OperatorTenantTile({super.key, required this.tenant, required this.onAction});

  final OperatorTenant tenant;
  final ValueChanged<OperatorAction> onAction;

  String _contractLine(AppStrings s) {
    final parts = <String>[
      if (tenant.amount != null) 'Rp ${formatAmount(tenant.amount!)}',
      tenant.endsOn == null ? s.t('operator.noEnd') : '${s.t('operator.ends')} ${tenant.endsOn}',
      if (tenant.daysLeft != null)
        tenant.daysLeft! >= 0
            ? s.t('operator.daysLeft', <String, Object>{'n': tenant.daysLeft!})
            : s.t('operator.daysLate', <String, Object>{'n': -tenant.daysLeft!}),
      if (tenant.graceDays > 0) s.t('operator.graceDays', <String, Object>{'n': tenant.graceDays}),
    ];
    return parts.join('  ·  ');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Card(
      child: ListTile(
        onTap: () => onAction(OperatorAction.contract),
        title: Text(tenant.name.isEmpty ? tenant.code : tenant.name),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(tenant.code, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 4),
              Text(_contractLine(s)),
              const SizedBox(height: 8),
              OperatorStateChip(state: tenant.state),
            ],
          ),
        ),
        isThreeLine: true,
        trailing: PopupMenuButton<OperatorAction>(
          onSelected: onAction,
          itemBuilder: (BuildContext context) => <PopupMenuEntry<OperatorAction>>[
            PopupMenuItem<OperatorAction>(value: OperatorAction.contract, child: Text(s.t('operator.editContract'))),
            PopupMenuItem<OperatorAction>(value: OperatorAction.rename, child: Text(s.t('operator.rename'))),
            if (tenant.isSuspended)
              PopupMenuItem<OperatorAction>(value: OperatorAction.resume, child: Text(s.t('operator.resume')))
            else
              PopupMenuItem<OperatorAction>(value: OperatorAction.suspend, child: Text(s.t('operator.suspend'))),
          ],
        ),
      ),
    );
  }
}
