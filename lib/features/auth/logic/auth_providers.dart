import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_gin_tenant_mobile/app/api_providers.dart';
import 'package:go_gin_tenant_mobile/app/core_providers.dart';
import 'package:go_gin_tenant_mobile/features/auth/data/auth_repository.dart';
import 'package:go_gin_tenant_mobile/features/auth/data/me.dart';

final Provider<AuthRepository> authRepositoryProvider = Provider<AuthRepository>(
  (Ref ref) => AuthRepository(ref.watch(apiClientProvider), ref.watch(tokenStoreProvider)),
);

/// The signed-in user (GET /auth/me).
final FutureProvider<Me> meProvider = FutureProvider<Me>((Ref ref) async {
  // Nothing to ask while nobody is signed in; this placeholder is never shown.
  if (!ref.watch(signedInProvider)) return const Me(userId: '', level: 'tenant');
  return ref.watch(authRepositoryProvider).me();
});
