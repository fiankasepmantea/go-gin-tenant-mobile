import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_gin_tenant_mobile/app/api_providers.dart';
import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/features/groups/data/group.dart';
import 'package:go_gin_tenant_mobile/features/groups/data/groups_repository.dart';

final Provider<GroupsRepository> groupsRepositoryProvider =
    Provider<GroupsRepository>((Ref ref) => GroupsRepository(ref.watch(apiClientProvider)));

/// The groups of the tenant, for names, pickers and filters. Invalidate it after a change.
final FutureProvider<List<Group>> groupsProvider = FutureProvider<List<Group>>((Ref ref) async {
  if (!ref.watch(signedInProvider)) return const <Group>[];
  return ref.watch(groupsRepositoryProvider).list();
});

/// Whether the signed-in user may read the groups of the tenant. The answer comes from the server itself: a 403 on
/// the group list means the user's group was not granted `GET /groups` (a cashier, for example). While the list is
/// loading, or when it failed for another reason (no network), the answer is "yes", so nothing flickers away.
final Provider<bool> canReadGroupsProvider = Provider<bool>((Ref ref) {
  final error = ref.watch(groupsProvider).error;
  return !(error is ApiException && error.status == 403);
});
