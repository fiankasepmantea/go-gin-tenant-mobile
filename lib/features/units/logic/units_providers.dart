import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_gin_tenant_mobile/app/api_providers.dart';
import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/features/units/data/unit.dart';
import 'package:go_gin_tenant_mobile/features/units/data/units_repository.dart';

final Provider<UnitsRepository> unitsRepositoryProvider =
    Provider<UnitsRepository>((Ref ref) => UnitsRepository(ref.watch(apiClientProvider)));

/// The units of the tenant, for the unit picker of the user form. Only administrators may read them: for anyone
/// else the request fails (403) and the picker is not shown. Invalidate it after units change.
final FutureProvider<List<Unit>> unitsProvider = FutureProvider<List<Unit>>((Ref ref) async {
  if (!ref.watch(signedInProvider)) return const <Unit>[];
  try {
    return await ref.watch(unitsRepositoryProvider).list();
  } on ApiException catch (error) {
    if (error.status == 403) return const <Unit>[];
    rethrow;
  }
});
