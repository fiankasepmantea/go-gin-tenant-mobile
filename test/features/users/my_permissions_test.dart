import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:go_gin_tenant_mobile/core/api/api_client.dart';
import 'package:go_gin_tenant_mobile/core/api/tokens.dart';
import 'package:go_gin_tenant_mobile/core/config/app_config.dart';
import 'package:go_gin_tenant_mobile/features/groups/data/group.dart';
import 'package:go_gin_tenant_mobile/features/users/data/my_permissions.dart';
import 'package:go_gin_tenant_mobile/features/users/data/user.dart';
import 'package:go_gin_tenant_mobile/features/users/data/users_repository.dart';
import '../../support/fake_adapter.dart';
import '../../support/memory_token_store.dart';

final DateTime _now = DateTime.utc(2026, 1, 1, 12);

UsersRepository _repository(Object? data) {
  final adapter = FakeAdapter(
    (RequestOptions o) => jsonResponse(200, <String, Object?>{'success': true, 'code': 'ok', 'data': data}),
  );
  const config = AppConfig(apiBaseUrl: 'http://test');
  final dio = Dio(BaseOptions(baseUrl: config.apiUrl))..httpClientAdapter = adapter;
  final client = ApiClient(
    config: config,
    tokenStore: MemoryTokenStore(
      Tokens(accessToken: 'a', refreshToken: 'r', accessExpiresAt: _now.add(const Duration(minutes: 15))),
    ),
    onSessionExpired: () {},
    dio: dio,
    refreshDio: dio,
    clock: () => _now,
  );
  return UsersRepository(client);
}

void main() {
  group('MyPermissions', () {
    test('allows only what is granted', () {
      const perms = MyPermissions(<String>{'GET /api/v1/users', 'GET /api/v1/users/:id'});
      expect(perms.can('GET', 'users'), isTrue);
      expect(perms.can('POST', 'users'), isFalse);
      expect(perms.can('PATCH', 'users/:id'), isFalse);
    });

    test('allows everything when the list is not known', () {
      const perms = MyPermissions.all();
      expect(perms.can('DELETE', 'groups/:id'), isTrue);
    });

    test('is read from GET /auth/permissions', () async {
      final perms = await _repository(<String, Object?>{
        'permissions': <String>['GET /api/v1/users', 'GET /api/v1/groups'],
      }).permissions();
      expect(perms.can('GET', 'groups'), isTrue);
      expect(perms.can('POST', 'groups'), isFalse);
    });
  });

  group('can_manage', () {
    test('a user can be managed when the API does not say otherwise', () {
      final user = User.fromJson(<String, dynamic>{'user_id': 'u1', 'username': 'a'});
      expect(user.canManage, isTrue);
    });

    test('a peer comes with can_manage false, also after a status change', () {
      final user = User.fromJson(<String, dynamic>{'user_id': 'u2', 'username': 'b', 'can_manage': false});
      expect(user.canManage, isFalse);
      expect(user.withActive(active: false).canManage, isFalse);
    });

    test('a group reads can_manage the same way', () {
      expect(Group.fromJson(<String, dynamic>{'group_id': 'g', 'name': 'x'}).canManage, isTrue);
      expect(Group.fromJson(<String, dynamic>{'group_id': 'g', 'name': 'x', 'can_manage': false}).canManage, isFalse);
    });
  });
}
