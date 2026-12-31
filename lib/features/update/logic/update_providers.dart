import 'dart:io' show Platform;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:go_gin_tenant_mobile/app/api_providers.dart';
import 'package:go_gin_tenant_mobile/features/update/data/app_version_repository.dart';
import 'package:go_gin_tenant_mobile/features/update/data/update_info.dart';

final Provider<AppVersionRepository> appVersionRepositoryProvider =
    Provider<AppVersionRepository>((Ref ref) => AppVersionRepository(ref.watch(apiClientProvider)));

/// The installed version, read once.
final FutureProvider<PackageInfo> packageInfoProvider = FutureProvider<PackageInfo>((Ref ref) => PackageInfo.fromPlatform());

/// Asks the backend whether a newer version exists. Any failure means "no update": the check must never block
/// someone from using the app.
final FutureProvider<UpdateInfo?> updateProvider = FutureProvider<UpdateInfo?>((Ref ref) async {
  try {
    final info = await ref.watch(packageInfoProvider.future);
    final platform = Platform.isIOS ? 'ios' : 'android';
    return await ref.watch(appVersionRepositoryProvider).check(platform: platform, version: info.version);
  } catch (_) {
    return null;
  }
});
