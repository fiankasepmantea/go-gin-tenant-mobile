import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_gin_tenant_mobile/app/core_providers.dart';
import 'package:go_gin_tenant_mobile/app/session.dart';
import 'package:go_gin_tenant_mobile/core/api/api_client.dart';

final Provider<ApiClient> apiClientProvider = Provider<ApiClient>((Ref ref) {
  return ApiClient(
    config: ref.watch(appConfigProvider),
    tokenStore: ref.watch(tokenStoreProvider),
    onSessionExpired: () => ref.read(sessionProvider.notifier).expire(),
  );
});

/// True while a user is signed in. Data providers watch this so they start over after a sign out and sign in.
final Provider<bool> signedInProvider =
    Provider<bool>((Ref ref) => ref.watch(sessionProvider.select((SessionState s) => s.isSignedIn)));
