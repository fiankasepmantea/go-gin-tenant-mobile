import 'package:go_gin_tenant_mobile/features/operator/data/operator_models.dart';

/// The filter chips of the console.
enum OperatorFilter { all, attention, suspended, due }

/// A contract that ends within this many days is "ending soon".
const int dueWithinDays = 30;

/// The tenants to show: the [filter], then [query] (a part of the name or the code, any case).
List<OperatorTenant> filterTenants(List<OperatorTenant> tenants, OperatorFilter filter, String query) {
  final needle = query.trim().toLowerCase();
  bool matchesFilter(OperatorTenant t) {
    switch (filter) {
      case OperatorFilter.all:
        return true;
      case OperatorFilter.attention:
        return t.needsAttention;
      case OperatorFilter.suspended:
        return t.isSuspended;
      case OperatorFilter.due:
        final left = t.daysLeft;
        return !t.isSuspended && (t.overdue || (left != null && left <= dueWithinDays));
    }
  }

  return <OperatorTenant>[
    for (final tenant in tenants)
      if (matchesFilter(tenant) &&
          (needle.isEmpty || tenant.name.toLowerCase().contains(needle) || tenant.code.toLowerCase().contains(needle)))
        tenant,
  ];
}

/// How many tenants need the attention of the operator.
int attentionCount(List<OperatorTenant> tenants) => tenants.where((OperatorTenant t) => t.needsAttention).length;
