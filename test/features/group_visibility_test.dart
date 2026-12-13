import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_gin_tenant_mobile/core/api/api_client.dart';
import 'package:go_gin_tenant_mobile/core/api/tokens.dart';
import 'package:go_gin_tenant_mobile/core/config/app_config.dart';
import 'package:go_gin_tenant_mobile/features/groups/group.dart';
import 'package:go_gin_tenant_mobile/features/groups/groups_repository.dart';
import 'package:go_gin_tenant_mobile/features/users/user.dart';
import 'package:go_gin_tenant_mobile/features/users/users_repository.dart';

import '../support/fake_adapter.dart';
import '../support/memory_token_store.dart';

final DateTime _now = DateTime.utc(2026, 1, 1, 12);

({ApiClient client, FakeAdapter adapter}) _setup() {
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
  return (client: client, adapter: adapter);
}

({GroupsRepository repository, FakeAdapter adapter}) _repository() {
  final setup = _setup();
  return (repository: GroupsRepository(setup.client), adapter: setup.adapter);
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

    test('reads group_rank, 0 when the API does not send it', () {
      expect(User.fromJson(<String, dynamic>{'user_id': 'u1', 'username': 'budi', 'group_rank': 10}).groupRank, 10);
      expect(User.fromJson(<String, dynamic>{'user_id': 'u1', 'username': 'dedi'}).groupRank, 0);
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

  group('UsersRepository', () {
    test('create and update send the level in the group', () async {
      final setup = _setup();
      final repository = UsersRepository(setup.client);
      await repository.create(
        name: 'Dedi',
        username: 'dedi',
        email: 'dedi@example.com',
        password: 'a-long-enough-password',
        isActive: true,
        groupRank: 1,
      );
      await repository.update('u1', name: 'Dedi', email: 'dedi@example.com', groupId: 'g1', groupRank: 1);
      final create = setup.adapter.requests[0].data as Map<String, dynamic>;
      final update = setup.adapter.requests[1].data as Map<String, dynamic>;
      expect(create['group_rank'], 1);
      expect(update['group_rank'], 1);
      expect(update['group_id'], 'g1');
    });
  });
}
