import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:go_gin_tenant_mobile/core/api/api_client.dart';
import 'package:go_gin_tenant_mobile/core/api/tokens.dart';
import 'package:go_gin_tenant_mobile/core/config/app_config.dart';
import 'package:go_gin_tenant_mobile/features/groups/data/group.dart';
import 'package:go_gin_tenant_mobile/features/groups/data/groups_repository.dart';
import 'package:go_gin_tenant_mobile/features/units/data/unit.dart';
import 'package:go_gin_tenant_mobile/features/units/data/units_repository.dart';
import 'package:go_gin_tenant_mobile/features/users/data/user.dart';
import 'package:go_gin_tenant_mobile/features/users/data/users_repository.dart';
import '../../support/fake_adapter.dart';
import '../../support/memory_token_store.dart';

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

    test('reads the unit, none when the API does not send it', () {
      final user = User.fromJson(<String, dynamic>{
        'user_id': 'u1',
        'username': 'poldajabar',
        'unit_id': 'n1',
        'unit_code': '123',
        'unit_name': 'Polda Jabar',
      });
      expect((user.unitId, user.unitCode, user.unitName), ('n1', '123', 'Polda Jabar'));
      expect(User.fromJson(<String, dynamic>{'user_id': 'u1', 'username': 'old'}).unitId, isNull);
    });

    test('reads the extra groups, none when the API does not send them', () {
      final user = User.fromJson(<String, dynamic>{
        'user_id': 'u1',
        'username': 'duahat',
        'extra_groups': <Object?>[
          <String, Object?>{'group_id': 'g2', 'name': 'gudang'},
        ],
      });
      expect(user.extraGroups.map((GroupRef g) => (g.id, g.name)), <(String, String)>[('g2', 'gudang')]);
      expect(User.fromJson(<String, dynamic>{'user_id': 'u1', 'username': 'old'}).extraGroups, isEmpty);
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

    test('reads the unit visibility', () {
      final group = Group.fromJson(<String, dynamic>{'group_id': 'g1', 'name': 'komando', 'user_visibility': 'unit'});
      expect(group.userVisibility, Group.visibilityUnit);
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
      expect(request.data, <String, dynamic>{'name': 'kasir', 'description': '', 'user_visibility': 'group', 'default_rank': 0});
    });

    test('update sends the user visibility', () async {
      final setup = _repository();
      await setup.repository.update('g1', name: 'kasir', description: 'x', userVisibility: Group.visibilityTenant);
      final request = setup.adapter.requests.single;
      expect(request.method, 'PATCH');
      expect(request.path, '/groups/g1');
      expect(request.data, <String, dynamic>{'name': 'kasir', 'description': 'x', 'user_visibility': 'tenant', 'default_rank': 0});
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

    test('the unit is sent on create when chosen, and on update only when the form could show it', () async {
      final setup = _setup();
      final repository = UsersRepository(setup.client);
      await repository.create(
        name: 'A',
        username: 'anggota',
        email: 'a@example.com',
        password: 'a-long-enough-password',
        isActive: true,
        unitId: 'n1',
      );
      await repository.create(
        name: 'B',
        username: 'bbb',
        email: 'b@example.com',
        password: 'a-long-enough-password',
        isActive: true,
      );
      await repository.update('u1', name: 'A', email: 'a@example.com', groupId: null, unitId: 'n1', includeUnit: true);
      await repository.update('u1', name: 'A', email: 'a@example.com', groupId: null, unitId: null, includeUnit: true);
      await repository.update('u1', name: 'A', email: 'a@example.com', groupId: null, unitId: 'n1');
      final sent = <Map<String, dynamic>>[for (final r in setup.adapter.requests) r.data as Map<String, dynamic>];
      expect(sent[0]['unit_id'], 'n1');
      expect(sent[1].containsKey('unit_id'), isFalse, reason: 'no unit chosen: the API uses the creator\'s unit');
      expect(sent[2]['unit_id'], 'n1');
      expect(sent[3]['unit_id'], '', reason: 'an empty unit removes the user from the unit');
      expect(sent[4].containsKey('unit_id'), isFalse, reason: 'the picker could not show the unit: leave it as it is');
    });
  });

  group('UsersRepository extra groups', () {
    test('are sent on create when given, and on update when the form could show them', () async {
      final setup = _setup();
      final repository = UsersRepository(setup.client);
      await repository.create(
        name: 'A',
        username: 'duahat',
        email: 'a@example.com',
        password: 'a-long-enough-password',
        isActive: true,
        extraGroupIds: <String>['g2'],
      );
      await repository.update('u1', name: 'A', email: 'a@example.com', groupId: 'g1', extraGroupIds: <String>['g2']);
      await repository.update('u1', name: 'A', email: 'a@example.com', groupId: 'g1', extraGroupIds: <String>[]);
      await repository.update('u1', name: 'A', email: 'a@example.com', groupId: 'g1');
      final sent = <Map<String, dynamic>>[for (final r in setup.adapter.requests) r.data as Map<String, dynamic>];
      expect(sent[0]['extra_group_ids'], <String>['g2']);
      expect(sent[1]['extra_group_ids'], <String>['g2']);
      expect(sent[2]['extra_group_ids'], <String>[], reason: 'an empty list removes them all');
      expect(sent[3].containsKey('extra_group_ids'), isFalse, reason: 'the form could not show them: leave as is');
    });
  });

  group('UnitsRepository', () {
    test('lists the units by code', () async {
      final adapter = FakeAdapter(
        (RequestOptions o) => jsonResponse(200, <String, Object?>{
          'success': true,
          'code': 'ok',
          'data': <String, Object?>{
            'data': <Object?>[
              <String, Object?>{'unit_id': 'n1', 'code': '1', 'name': 'Mabes'},
              <String, Object?>{'unit_id': 'n2', 'code': '123', 'name': 'Polda Jabar'},
            ],
            'total_data': 2,
            'total_pages': 1,
            'curr_page': 1,
            'data_per_page': 100,
          },
        }),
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
      final units = await UnitsRepository(client).list();
      expect(adapter.requests.single.path, '/units');
      expect(units.map((Unit u) => u.label), <String>['1 · Mabes', '123 · Polda Jabar']);
    });
  });
}
