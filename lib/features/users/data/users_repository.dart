import 'dart:typed_data';

import 'package:dio/dio.dart' show FormData, MultipartFile;

import 'package:go_gin_tenant_mobile/core/api/api_client.dart';
import 'package:go_gin_tenant_mobile/core/api/parsing.dart';
import 'package:go_gin_tenant_mobile/features/users/data/import_result.dart';
import 'package:go_gin_tenant_mobile/features/users/data/my_permissions.dart';
import 'package:go_gin_tenant_mobile/features/users/data/transfer.dart';
import 'package:go_gin_tenant_mobile/features/users/data/user.dart';

/// docs/users-api.md in the backend.
class UsersRepository {
  UsersRepository(this._api);

  final ApiClient _api;

  static const int perPage = 10;

  Future<PagedResult<User>> list(UsersFilters filters, {int page = 1, int size = perPage}) async {
    final body = await _api.get(
      '/users',
      query: <String, dynamic>{
        'page': page,
        'per_page': size,
        'sort': '-created_at',
        ...filters.toQuery(),
      },
    );
    return PagedResult<User>.fromEnvelope(body, User.fromJson);
  }

  Future<User> get(String id) async {
    final body = await _api.get('/users/$id');
    return parseBody<User>(() => User.fromJson(asMap(envelopeData(body))));
  }

  /// GET /auth/profile: who the signed-in user is (name, group, level, unit, picture). Needs no grant.
  Future<User> profile() async {
    final body = await _api.get('/auth/profile');
    return parseBody<User>(() => User.fromJson(asMap(envelopeData(body))));
  }

  /// GET /auth/permissions: the endpoints the signed-in user may call, as "METHOD /api/v1/path". Needs no grant.
  Future<MyPermissions> permissions() async {
    final body = await _api.get('/auth/permissions');
    return parseBody<MyPermissions>(() {
      final data = asMap(envelopeData(body));
      return MyPermissions(<String>{
        for (final Object? item in (data['permissions'] as List<dynamic>?) ?? const <dynamic>[]) item! as String,
      });
    });
  }

  /// The picture of a user (GET /auth/users/:id/avatar), seen by everybody who can see the user.
  Future<Uint8List> avatar(String id) => _api.getBytes('/auth/users/$id/avatar');

  /// PUT /users/:id/avatar: the content is an image (PNG, JPEG, GIF or WebP, at most 5 MiB). The old picture goes.
  Future<void> setAvatar(String id, Uint8List bytes, {String filename = 'avatar.jpg'}) async {
    await _api.put(
      '/users/$id/avatar',
      data: FormData.fromMap(<String, dynamic>{'file': MultipartFile.fromBytes(bytes, filename: filename)}),
    );
  }

  /// POST /users/import (multipart, field `file`): creates the users of an .xlsx file, all or nothing (docs/users-import.md).
  /// With [dryRun] the file is only checked. A file with problems is a 422 `validation_failed` whose details name
  /// `row N column` and the rule (see [ImportProblem]).
  Future<ImportResult> importUsers(Uint8List bytes, String filename, {bool dryRun = false}) async {
    final body = await _api.post(
      '/users/import',
      query: dryRun ? <String, dynamic>{'dry_run': true} : null,
      data: FormData.fromMap(<String, dynamic>{'file': MultipartFile.fromBytes(bytes, filename: filename)}),
    );
    return parseBody<ImportResult>(() => ImportResult.fromJson(asMap(envelopeData(body))));
  }

  Future<void> removeAvatar(String id) async {
    await _api.delete('/users/$id/avatar');
  }

  /// GET /users/:id/transfers: the history of a user (moves, promotions, demotions), newest first.
  Future<List<Transfer>> transfers(String id) async {
    final body = await _api.get('/users/$id/transfers');
    return parseBody<List<Transfer>>(
      () => <Transfer>[for (final item in asList(envelopeData(body))) Transfer.fromJson(asMap(item))],
    );
  }

  /// Creates a user and returns its id (null when the answer has no id).
  Future<String?> create({
    required String name,
    required String username,
    required String email,
    String? phone,
    required String password,
    required bool isActive,
    String? groupId,
    int? groupRank,
    String? unitId,
    String? positionId,
    List<String>? extraGroupIds,
  }) async {
    final body = await _api.post(
      '/users',
      data: <String, dynamic>{
        'name': name,
        'username': username,
        'email': email,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        'password': password,
        'is_active': isActive,
        if (groupId != null) 'group_id': groupId,
        if (groupRank != null) 'group_rank': groupRank,
        if (unitId != null) 'unit_id': unitId,
        if (positionId != null) 'position_id': positionId,
        if (extraGroupIds != null && extraGroupIds.isNotEmpty) 'extra_group_ids': extraGroupIds,
      },
    );
    final data = body is Map<String, dynamic> ? body['data'] : null;
    return data is Map<String, dynamic> ? data['user_id'] as String? : null;
  }

  /// PATCH /users/:id changes only what is sent. `group_id: ""` removes the user from the group, `unit_id: ""` from the unit.
  Future<void> update(
    String id, {
    required String name,
    required String email,
    required String? groupId,
    int? groupRank,
    String? unitId,
    bool includeUnit = false,
    String? positionId,
    bool includePosition = false,
    List<String>? extraGroupIds,
    bool? isActive,
  }) async {
    await _api.patch(
      '/users/$id',
      data: <String, dynamic>{
        'name': name,
        'email': email,
        'group_id': groupId ?? '',
        if (groupRank != null) 'group_rank': groupRank,
        // Only sent when the form could show the unit of the user; `unit_id: ""` removes the user from the unit.
        if (includeUnit) 'unit_id': unitId ?? '',
        // Same for the position; `position_id: ""` removes it, another one also sets the level.
        if (includePosition) 'position_id': positionId ?? '',
        // Only sent when the form could show every extra group of the user; an empty list removes them all.
        if (extraGroupIds != null) 'extra_group_ids': extraGroupIds,
        if (isActive != null) 'is_active': isActive,
      },
    );
  }

  /// PATCH /users/:id with the profile fields only (the edit form): the group, unit, position and level stay as they
  /// are. Those change with [change] (transfer, promotion, demotion).
  Future<void> updateProfile(
    String id, {
    required String name,
    required String email,
    String? phone,
    List<String>? extraGroupIds,
    bool? isActive,
  }) async {
    await change(id, <String, dynamic>{
      'name': name,
      'email': email,
      // An empty text removes the number.
      if (phone != null) 'phone': phone,
      if (extraGroupIds != null) 'extra_group_ids': extraGroupIds,
      if (isActive != null) 'is_active': isActive,
    });
  }

  /// POST /users/:id/transfer (Mutasi): `unit_id` and/or `group_id`. A permission of its own.
  Future<void> transfer(String id, Map<String, dynamic> fields) async {
    await _api.post('/users/$id/transfer', data: fields);
  }

  /// POST /users/:id/promote or /demote (Naik jabatan, Turun jabatan): a position with a higher, or lower, level than
  /// the user has now; the level follows the position. `group_id` is optional. Permissions of their own.
  Future<void> changeLevel(String id, {required bool promote, required String positionId, String? groupId}) async {
    await _api.post(
      '/users/$id/${promote ? 'promote' : 'demote'}',
      data: <String, dynamic>{'position_id': positionId, if (groupId != null) 'group_id': groupId},
    );
  }

  /// PATCH /users/:id with exactly these fields (`group_id`, `unit_id`, `position_id`: "" removes; `group_rank`).
  Future<void> change(String id, Map<String, dynamic> fields) async {
    await _api.patch('/users/$id', data: fields);
  }

  Future<void> setActive(String id, {required bool active}) async {
    await _api.patch('/users/$id', data: <String, dynamic>{'is_active': active});
  }

  Future<void> delete(String id) async {
    await _api.delete('/users/$id');
  }
}
