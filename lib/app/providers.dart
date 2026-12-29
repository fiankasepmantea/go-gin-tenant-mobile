import 'dart:io' show Platform;
import 'dart:typed_data';
import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../core/api/api_client.dart';
import '../core/api/api_exception.dart';
import '../core/media/avatar_picker.dart';
import '../core/media/sheet_picker.dart';
import '../features/auth/auth_repository.dart';
import '../features/auth/me.dart';
import '../features/users/user_rules.dart';
import '../features/groups/group.dart';
import '../features/groups/groups_repository.dart';
import '../features/tenant/tenant_info.dart';
import '../features/tenant/tenant_repository.dart';
import '../features/update/app_version_repository.dart';
import '../features/positions/position.dart';
import '../features/positions/positions_repository.dart';
import '../features/units/unit.dart';
import '../features/units/units_repository.dart';
import '../features/update/update_info.dart';
import '../features/users/my_permissions.dart';
import '../features/users/user.dart';
import '../features/users/users_repository.dart';
import 'core_providers.dart';
import 'session.dart';

export 'core_providers.dart';
export 'session.dart';

final Provider<ApiClient> apiClientProvider = Provider<ApiClient>((Ref ref) {
  return ApiClient(
    config: ref.watch(appConfigProvider),
    tokenStore: ref.watch(tokenStoreProvider),
    onSessionExpired: () => ref.read(sessionProvider.notifier).expire(),
  );
});

final Provider<AuthRepository> authRepositoryProvider = Provider<AuthRepository>(
  (Ref ref) => AuthRepository(ref.watch(apiClientProvider), ref.watch(tokenStoreProvider)),
);

final Provider<UsersRepository> usersRepositoryProvider =
    Provider<UsersRepository>((Ref ref) => UsersRepository(ref.watch(apiClientProvider)));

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

final Provider<GroupsRepository> groupsRepositoryProvider =
    Provider<GroupsRepository>((Ref ref) => GroupsRepository(ref.watch(apiClientProvider)));

final Provider<AppVersionRepository> appVersionRepositoryProvider =
    Provider<AppVersionRepository>((Ref ref) => AppVersionRepository(ref.watch(apiClientProvider)));

/// True while a user is signed in. Data providers watch this so they start over after a sign out and sign in.
final Provider<bool> signedInProvider =
    Provider<bool>((Ref ref) => ref.watch(sessionProvider.select((SessionState s) => s.isSignedIn)));

/// The signed-in user (GET /auth/me).
final FutureProvider<Me> meProvider = FutureProvider<Me>((Ref ref) async {
  // Nothing to ask while nobody is signed in; this placeholder is never shown.
  if (!ref.watch(signedInProvider)) return const Me(userId: '', level: 'tenant');
  return ref.watch(authRepositoryProvider).me();
});

/// Who the signed-in user is (GET /auth/profile), for the profile card. Null when it cannot be read: the app works
/// without the card. Invalidate it after the picture or the data of the user changed.
final FutureProvider<User?> profileProvider = FutureProvider<User?>((Ref ref) async {
  if (!ref.watch(signedInProvider)) return null;
  try {
    return await ref.watch(usersRepositoryProvider).profile();
  } on ApiException {
    return null;
  }
});

/// The level and the unit of the signed-in user, for the pickers of the user forms. Unknown until the profile is read.
final Provider<MyStanding> myStandingProvider = Provider<MyStanding>((Ref ref) {
  final user = ref.watch(profileProvider).valueOrNull;
  if (user == null) return MyStanding.unknown;
  return MyStanding(rank: user.groupRank, unitCode: user.unitCode);
});

/// What the signed-in user may do (GET /auth/permissions). The screens hide the buttons the user has no grant for.
/// While it loads, and when it cannot be read, nothing is granted (the buttons wait for it).
final FutureProvider<MyPermissions> permissionsProvider = FutureProvider<MyPermissions>((Ref ref) async {
  if (!ref.watch(signedInProvider)) return const MyPermissions(<String>{});
  try {
    return await ref.watch(usersRepositoryProvider).permissions();
  } on ApiException {
    // Without the list nothing is granted: a button must never show up because a lookup failed.
    return const MyPermissions(<String>{});
  }
});

/// What chooses a picture: the gallery of the phone. Tests replace it.
final Provider<AvatarPicker> avatarPickerProvider = Provider<AvatarPicker>((Ref ref) => pickAvatarFromGallery);

/// What chooses the Excel file of an import. Tests replace it.
final Provider<SpreadsheetPicker> spreadsheetPickerProvider = Provider<SpreadsheetPicker>((Ref ref) => pickSpreadsheet);

/// The picture of one user. The file id is part of the key, so a new picture is fetched and an old one is never shown.
class AvatarKey {
  const AvatarKey(this.userId, this.fileId);

  final String userId;
  final String fileId;

  @override
  bool operator ==(Object other) => other is AvatarKey && other.userId == userId && other.fileId == fileId;

  @override
  int get hashCode => Object.hash(userId, fileId);
}

/// The bytes of a picture, or null when it cannot be loaded (the initial is shown instead).
final FutureProviderFamily<Uint8List?, AvatarKey> avatarBytesProvider =
    FutureProvider.family<Uint8List?, AvatarKey>((Ref ref, AvatarKey key) async {
  try {
    final bytes = await ref.watch(usersRepositoryProvider).avatar(key.userId);
    return bytes.isEmpty ? null : bytes;
  } on ApiException {
    return null;
  }
});

/// The groups of the tenant, for names, pickers and filters. Invalidate it after a change.
final FutureProvider<List<Group>> groupsProvider = FutureProvider<List<Group>>((Ref ref) async {
  if (!ref.watch(signedInProvider)) return const <Group>[];
  return ref.watch(groupsRepositoryProvider).list();
});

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

/// Whether the signed-in user may read the groups of the tenant. The answer comes from the server itself: a 403 on
/// the group list means the user's group was not granted `GET /groups` (a cashier, for example). While the list is
/// loading, or when it failed for another reason (no network), the answer is "yes", so nothing flickers away.
final Provider<bool> canReadGroupsProvider = Provider<bool>((Ref ref) {
  final error = ref.watch(groupsProvider).error;
  return !(error is ApiException && error.status == 403);
});

/// The language of the app, remembered between launches.
class LocaleController extends Notifier<Locale> {
  static const String key = 'locale';

  @override
  Locale build() {
    final saved = ref.read(sharedPreferencesProvider).getString(key);
    if (saved != null && (saved == 'id' || saved == 'en')) return Locale(saved);
    // First launch: follow the phone when it is English, otherwise Indonesian.
    return PlatformDispatcher.instance.locale.languageCode == 'en' ? const Locale('en') : const Locale('id');
  }

  Future<void> set(Locale locale) async {
    state = locale;
    await ref.read(sharedPreferencesProvider).setString(key, locale.languageCode);
  }
}

final NotifierProvider<LocaleController, Locale> localeProvider =
    NotifierProvider<LocaleController, Locale>(LocaleController.new);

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
