import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_gin_tenant_mobile/app/api_providers.dart';
import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/media/avatar_picker.dart';
import 'package:go_gin_tenant_mobile/core/media/sheet_picker.dart';
import 'package:go_gin_tenant_mobile/features/users/data/my_permissions.dart';
import 'package:go_gin_tenant_mobile/features/users/data/user.dart';
import 'package:go_gin_tenant_mobile/features/users/data/users_repository.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/user_rules.dart';

final Provider<UsersRepository> usersRepositoryProvider =
    Provider<UsersRepository>((Ref ref) => UsersRepository(ref.watch(apiClientProvider)));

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
