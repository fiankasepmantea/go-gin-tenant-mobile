import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_gin_tenant_mobile/app/api_providers.dart';
import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/features/positions/data/position.dart';
import 'package:go_gin_tenant_mobile/features/positions/data/positions_repository.dart';

final Provider<PositionsRepository> positionsRepositoryProvider =
    Provider<PositionsRepository>((Ref ref) => PositionsRepository(ref.watch(apiClientProvider)));

/// The positions of the tenant, for the position picker of the user form. For someone who may not read them the
/// request fails (403) and the picker is not shown.
final FutureProvider<List<Position>> positionsProvider = FutureProvider<List<Position>>((Ref ref) async {
  if (!ref.watch(signedInProvider)) return const <Position>[];
  try {
    return await ref.watch(positionsRepositoryProvider).list();
  } on ApiException catch (error) {
    if (error.status == 403) return const <Position>[];
    rethrow;
  }
});
