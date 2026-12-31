import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:go_gin_tenant_mobile/core/api/api_client.dart';
import 'package:go_gin_tenant_mobile/core/api/tokens.dart';
import 'package:go_gin_tenant_mobile/core/config/app_config.dart';
import 'package:go_gin_tenant_mobile/features/positions/data/position.dart';
import 'package:go_gin_tenant_mobile/features/positions/data/positions_repository.dart';
import 'package:go_gin_tenant_mobile/features/users/data/user.dart';
import 'package:go_gin_tenant_mobile/features/users/data/users_repository.dart';
import '../../support/fake_adapter.dart';
import '../../support/memory_token_store.dart';

final DateTime _now = DateTime.utc(2026, 1, 1, 12);

Map<String, Object?> _ok(Object? data) => <String, Object?>{'success': true, 'code': 'ok', 'data': data};

({ApiClient client, FakeAdapter adapter}) _setup(ResponseBody Function(RequestOptions o) handler) {
  final adapter = FakeAdapter(handler);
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

void main() {
  test('Position reads the level and builds its label', () {
    final p = Position.fromJson(<String, dynamic>{'position_id': 'p1', 'name': 'Manager', 'level': 50});
    expect((p.id, p.name, p.level, p.label), ('p1', 'Manager', 50, 'Manager (50)'));
  });

  test('User reads the position, none for an older API', () {
    final user = User.fromJson(<String, dynamic>{'user_id': 'u1', 'username': 'a', 'position_id': 'p1', 'position_name': 'Manager'});
    expect((user.positionId, user.positionName), ('p1', 'Manager'));
    expect(User.fromJson(<String, dynamic>{'user_id': 'u1', 'username': 'a'}).positionId, isNull);
  });

  test('the repository lists the positions, most senior first', () async {
    final setup = _setup(
      (RequestOptions o) => jsonResponse(
        200,
        _ok(<String, Object?>{
          'data': <Object?>[
            <String, Object?>{'position_id': 'p1', 'name': 'Manager', 'level': 50},
            <String, Object?>{'position_id': 'p2', 'name': 'Staff', 'level': 10},
          ],
          'page': 1,
          'per_page': 100,
          'total_data': 2,
          'total_page': 1,
        }),
      ),
    );
    final items = await PositionsRepository(setup.client).list();
    expect(items.map((Position p) => p.name), <String>['Manager', 'Staff']);
    expect(setup.adapter.requests.single.path, '/positions');
    expect(setup.adapter.requests.single.queryParameters['sort'], '-level');
  });

  test('the position is sent on create and update only when asked', () async {
    final sent = <Map<String, dynamic>>[];
    final setup = _setup((RequestOptions o) {
      sent.add(Map<String, dynamic>.from(o.data as Map));
      return jsonResponse(200, _ok(<String, Object?>{'user_id': 'u1'}));
    });
    final repository = UsersRepository(setup.client);
    await repository.create(name: 'A', username: 'a', email: 'a@example.com', password: 'a-long-enough-password', isActive: true, positionId: 'p1');
    await repository.create(name: 'A', username: 'a', email: 'a@example.com', password: 'a-long-enough-password', isActive: true);
    await repository.update('u1', name: 'A', email: 'a@example.com', groupId: null, positionId: 'p1', includePosition: true);
    await repository.update('u1', name: 'A', email: 'a@example.com', groupId: null, positionId: null, includePosition: true);
    await repository.update('u1', name: 'A', email: 'a@example.com', groupId: null, positionId: 'p1');
    expect(sent[0]['position_id'], 'p1');
    expect(sent[1].containsKey('position_id'), isFalse);
    expect(sent[2]['position_id'], 'p1');
    expect(sent[3]['position_id'], '', reason: 'an empty id removes the position');
    expect(sent[4].containsKey('position_id'), isFalse, reason: 'the picker could not show it: the position stays');
    expect(sent[2].containsKey('group_rank'), isFalse, reason: 'the position sets the level');
  });
}
