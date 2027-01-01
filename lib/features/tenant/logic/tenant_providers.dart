import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_gin_tenant_mobile/app/api_providers.dart';
import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/features/tenant/data/tenant_info.dart';
import 'package:go_gin_tenant_mobile/features/tenant/data/tenant_repository.dart';

final Provider<TenantRepository> tenantRepositoryProvider =
    Provider<TenantRepository>((Ref ref) => TenantRepository(ref.watch(apiClientProvider)));

/// The own tenant, for the logo card. Null without permission (403) or when the API cannot be reached.
final FutureProvider<TenantInfo?> tenantInfoProvider = FutureProvider<TenantInfo?>((Ref ref) async {
  if (!ref.watch(signedInProvider)) return null;
  try {
    return await ref.watch(tenantRepositoryProvider).info();
  } on ApiException {
    return null;
  }
});

/// The logo of one tenant. The version is part of the key, so a new logo is fetched and an old one never shown.
class TenantLogoKey {
  const TenantLogoKey(this.code, this.version);

  final String code;
  final int version;

  @override
  bool operator ==(Object other) => other is TenantLogoKey && other.code == code && other.version == version;

  @override
  int get hashCode => Object.hash(code, version);
}

final FutureProviderFamily<Uint8List?, TenantLogoKey> tenantLogoProvider =
    FutureProvider.family<Uint8List?, TenantLogoKey>((Ref ref, TenantLogoKey key) async {
  try {
    final bytes = await ref.watch(tenantRepositoryProvider).logo(key.code);
    return bytes.isEmpty ? null : bytes;
  } on ApiException {
    return null;
  }
});
