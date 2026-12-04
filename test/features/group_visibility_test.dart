import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_gin_tenant_mobile/core/api/api_client.dart';
import 'package:go_gin_tenant_mobile/core/api/tokens.dart';
import 'package:go_gin_tenant_mobile/core/config/app_config.dart';
import 'package:go_gin_tenant_mobile/features/groups/group.dart';
import 'package:go_gin_tenant_mobile/features/groups/groups_repository.dart';
import 'package:go_gin_tenant_mobile/features/users/user.dart';

import '../support/fake_adapter.dart';
import '../support/memory_token_store.dart';

final DateTime _now = DateTime.utc(2026, 1, 1, 12);

({GroupsRepository repository, FakeAdapter adapter}) _repository() {
  final adapter = FakeAdapter(
    (RequestOptions o) => jsonResponse(200, <String, Object?>{'success': true, 'code': 'ok', 'data': <String, Object?>{}}),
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
  return (repository: GroupsRepository(client), adapter: adapter);
}

void main() {
  group('User', () {
    test('reads group_name from the API', () {
      final user = User.fromJson(<String, dynamic>{
        'user_id': 'u1',
        'username': 'test',
        'group_id': 'g1',
        'group_name': 'kasir',
      });
      expect(user.groupName, 'kasir');
    });

    test('a user without a group has no group name', () {
      final user = User.fromJson(<String, dynamic>{'user_id': 'u1', 'username': 'test', 'group_id': null, 'group_name': null});
      expect(user.groupId, isNull);
      expect(user.groupName, isNull);
    });

    test('an older API without group_name still parses', () {
      final user = User.fromJson(<String, dynamic>{'user_id': 'u1', 'username': 'test'});
      expect(user.groupName, isNull);
    });
  });

  group('Group', () {
    test('reads user_visibility', () {
      final group = Group.fromJson(<String, dynamic>{'group_id': 'g1', 'name': 'kasir', 'user_visibility': 'group'});
      expect(group.userVisibility, Group.visibilityGroup);
    });

    test('an older API without user_visibility means the whole tenant', () {
      final group = Group.fromJson(<String, dynamic>{'group_id': 'g1', 'name': 'kasir'});
      expect(group.userVisibility, Group.visibilityTenant);
    });
  });

  group('GroupsRepository', () {
    test('create sends the user visibility', () async {
      final setup = _repository();
      await setup.repository.create(name: 'kasir', description: '', userVisibility: Group.visibilityGroup);
      final request = setup.adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/groups');
      expect(request.data, <String, dynamic>{'name': 'kasir', 'description': '', 'user_visibility': 'group'});
    });

    test('update sends the user visibility', () async {
      final setup = _repository();
      await setup.repository.update('g1', name: 'kasir', description: 'x', userVisibility: Group.visibilityTenant);
      final request = setup.adapter.requests.single;
      expect(request.method, 'PATCH');
      expect(request.path, '/groups/g1');
      expect(request.data, <String, dynamic>{'name': 'kasir', 'description': 'x', 'user_visibility': 'tenant'});
    });
  });
}
