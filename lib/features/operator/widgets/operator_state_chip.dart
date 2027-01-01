import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/features/operator/data/operator_models.dart';

/// The state of a tenant as a coloured label (suspended and ended are red, grace and ending soon are amber).
class OperatorStateChip extends StatelessWidget {
  const OperatorStateChip({super.key, required this.state});

  final OperatorState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final Color background;
    final Color foreground;
    switch (state) {
      case OperatorState.suspended:
      case OperatorState.overdue:
        background = scheme.errorContainer;
        foreground = scheme.onErrorContainer;
      case OperatorState.grace:
      case OperatorState.soon:
        background = scheme.tertiaryContainer;
        foreground = scheme.onTertiaryContainer;
      case OperatorState.ok:
      case OperatorState.open:
        background = scheme.secondaryContainer;
        foreground = scheme.onSecondaryContainer;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(12)),
      child: Text(
        context.s.t('operator.state.${state.name}'),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: foreground),
      ),
    );
  }
}
