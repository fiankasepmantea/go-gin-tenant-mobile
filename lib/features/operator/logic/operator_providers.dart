import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_gin_tenant_mobile/app/api_providers.dart';
import 'package:go_gin_tenant_mobile/features/operator/data/operator_models.dart';
import 'package:go_gin_tenant_mobile/features/operator/data/operator_repository.dart';

/// The operator key, in memory only. It is never written to the token store, the preferences or the log: it is gone
/// when the app closes, and [clear] drops it when the operator leaves the console.
class OperatorKey extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String key) => state = key;

  void clear() => state = null;
}

final NotifierProvider<OperatorKey, String?> operatorKeyProvider =
    NotifierProvider<OperatorKey, String?>(OperatorKey.new);

/// The operator API with the key, or null while no key was given.
final Provider<OperatorRepository?> operatorRepositoryProvider = Provider<OperatorRepository?>((Ref ref) {
  final key = ref.watch(operatorKeyProvider);
  if (key == null) return null;
  return OperatorRepository(ref.watch(apiClientProvider), key);
});

/// Every tenant with its contract. Invalidate it after a change: the console shows what the server says.
final FutureProvider<List<OperatorTenant>> operatorTenantsProvider = FutureProvider<List<OperatorTenant>>((Ref ref) async {
  final repository = ref.watch(operatorRepositoryProvider);
  if (repository == null) return const <OperatorTenant>[];
  return repository.tenants();
});
