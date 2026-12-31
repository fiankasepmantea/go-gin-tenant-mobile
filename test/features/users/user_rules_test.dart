import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:go_gin_tenant_mobile/core/api/api_client.dart';
import 'package:go_gin_tenant_mobile/core/api/tokens.dart';
import 'package:go_gin_tenant_mobile/core/config/app_config.dart';
import 'package:go_gin_tenant_mobile/features/groups/data/group.dart';
import 'package:go_gin_tenant_mobile/features/positions/data/position.dart';
import 'package:go_gin_tenant_mobile/features/units/data/unit.dart';
import 'package:go_gin_tenant_mobile/features/users/data/users_repository.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/user_rules.dart';
import '../../support/fake_adapter.dart';
import '../../support/memory_token_store.dart';

Group _group(String id, int rank) => Group(id: id, name: id, description: '', defaultRank: rank);

void main() {
  const kapolsek = MyStanding(rank: 50, unitCode: '1234568');
  final groups = <Group>[
    _group('komando', 100),
    _group('kapolsek', 50),
    _group('wakapolsek', 40),
    _group('anggota', 10),
    _group('admin', 0),
  ];

  group('pickers', () {
    test('a head sees only the groups strictly below the own level', () {
      final ids = selectableGroups(groups, tenantWide: false, me: kapolsek).map((Group g) => g.id).toList();
      expect(ids, <String>['wakapolsek', 'anggota']);
    });

    test('somebody who decides permissions sees everything, and an unknown level filters nothing', () {
      expect(selectableGroups(groups, tenantWide: true, me: kapolsek), hasLength(5));
      expect(selectableGroups(groups, tenantWide: false, me: MyStanding.unknown), hasLength(5));
    });

    test('a tenant without a ladder keeps the whole list: the API decides', () {
      final flat = <Group>[_group('a', 0), _group('b', 0)];
      expect(selectableGroups(flat, tenantWide: false, me: kapolsek), hasLength(2));
    });

    test('positions below the own level only', () {
      const positions = <Position>[
        Position(id: 'p1', name: 'Kapolri', level: 100),
        Position(id: 'p2', name: 'Kapolsek', level: 50),
        Position(id: 'p3', name: 'Wakapolsek', level: 40),
        Position(id: 'p4', name: 'Anggota', level: 10),
      ];
      final names = selectablePositions(positions, tenantWide: false, me: kapolsek).map((Position p) => p.name).toList();
      expect(names, <String>['Wakapolsek', 'Anggota']);
      expect(selectablePositions(positions, tenantWide: true, me: kapolsek), hasLength(4));
    });

    test('units: the own unit and the units below it', () {
      const units = <Unit>[
        Unit(id: '1', code: '1', name: 'Mabes'),
        Unit(id: '2', code: '123', name: 'Polda Jabar'),
        Unit(id: '3', code: '1234568', name: 'Polsek Buahbatu'),
        Unit(id: '4', code: '1234567', name: 'Polsek Cibiru'),
        Unit(id: '5', code: '12345681', name: 'Pos jaga'),
      ];
      final codes = selectableUnits(units, tenantWide: false, me: kapolsek).map((Unit u) => u.code).toList();
      expect(codes, <String>['1234568', '12345681']);
      expect(selectableUnits(units, tenantWide: true, me: kapolsek), hasLength(5));
      expect(selectableUnits(units, tenantWide: false, me: const MyStanding(rank: 50)), hasLength(5));
    });

    test('the group that starts at a level', () {
      expect(groupForLevel(groups, 40)?.id, 'wakapolsek');
      expect(groupForLevel(groups, 41), isNull);
      expect(groupForLevel(groups, 0), isNull);
    });
  });

  group('levelProblem', () {
    LevelProblem check({required int level, required int current, required bool promote, bool wide = false}) =>
        levelProblem(level: level, current: current, promote: promote, me: kapolsek, tenantWide: wide);

    test('a promotion goes up, a demotion goes down', () {
      expect(check(level: 45, current: 40, promote: true), LevelProblem.none);
      expect(check(level: 40, current: 40, promote: true), LevelProblem.notHigher);
      expect(check(level: 30, current: 40, promote: true), LevelProblem.notHigher);
      expect(check(level: 10, current: 40, promote: false), LevelProblem.none);
      expect(check(level: 40, current: 40, promote: false), LevelProblem.notLower);
    });

    test('never to the level of the one who changes it, unless they decide permissions', () {
      expect(check(level: 50, current: 40, promote: true), LevelProblem.notBelowMine);
      expect(check(level: 60, current: 40, promote: true), LevelProblem.notBelowMine);
      expect(check(level: 60, current: 40, promote: true, wide: true), LevelProblem.none);
    });
  });

  group('UsersRepository changes', () {
    test('the edit form sends the profile only, the transfer sends what it changes', () async {
      final adapter = FakeAdapter((RequestOptions o) => jsonResponse(200, <String, Object?>{'success': true, 'code': 'ok', 'data': <String, Object?>{}}));
      const config = AppConfig(apiBaseUrl: 'http://test');
      final dio = Dio(BaseOptions(baseUrl: config.apiUrl))..httpClientAdapter = adapter;
      final now = DateTime.utc(2026, 1, 1, 12);
      final client = ApiClient(
        config: config,
        tokenStore: MemoryTokenStore(Tokens(accessToken: 'a', refreshToken: 'r', accessExpiresAt: now.add(const Duration(minutes: 15)))),
        onSessionExpired: () {},
        dio: dio,
        refreshDio: dio,
        clock: () => now,
      );
      final repository = UsersRepository(client);
      await repository.updateProfile('u1', name: 'A', email: 'a@x.test', isActive: true);
      await repository.change('u1', <String, dynamic>{'unit_id': 'n2'});
      final profile = adapter.requests[0].data as Map<String, dynamic>;
      expect(profile.keys.toSet(), <String>{'name', 'email', 'is_active'});
      expect(adapter.requests[1].data, <String, dynamic>{'unit_id': 'n2'});
      expect(jsonEncode(adapter.requests[1].data), '{"unit_id":"n2"}');
    });

    test('ten users per page', () {
      expect(UsersRepository.perPage, 10);
    });
  });

  group('Position', () {
    test('reads the one-holder-per-unit flag, false for an older API', () {
      expect(Position.fromJson(<String, dynamic>{'position_id': 'p', 'name': 'Kapolsek', 'level': 50, 'max_per_unit': 2}).maxPerUnit, 2);
      expect(Position.fromJson(<String, dynamic>{'position_id': 'p', 'name': 'Anggota', 'level': 10}).maxPerUnit, 0);
    });
  });
}
