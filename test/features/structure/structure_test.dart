import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:go_gin_tenant_mobile/core/api/api_client.dart';
import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/api/tokens.dart';
import 'package:go_gin_tenant_mobile/core/config/app_config.dart';
import 'package:go_gin_tenant_mobile/features/positions/data/position.dart';
import 'package:go_gin_tenant_mobile/features/positions/data/positions_repository.dart';
import 'package:go_gin_tenant_mobile/features/structure/logic/structure_rules.dart';
import 'package:go_gin_tenant_mobile/features/units/data/unit.dart';
import 'package:go_gin_tenant_mobile/features/units/data/units_repository.dart';
import 'package:go_gin_tenant_mobile/features/users/data/import_result.dart';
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

ApiException _error(String code, {int status = 400}) => ApiException(status: status, code: code, message: 'x');

void main() {
  group('structure rules', () {
    test('unitCodeRule', () {
      expect(unitCodeRule(null), 'required');
      expect(unitCodeRule('  '), 'required');
      expect(unitCodeRule('12a'), 'format');
      expect(unitCodeRule('1' * 31), 'format');
      expect(unitCodeRule('123'), isNull);
      expect(unitCodeRule(' 1234567 '), isNull);
    });

    test('boundedInt', () {
      expect(boundedInt('0'), 0);
      expect(boundedInt(' 1000 '), 1000);
      expect(boundedInt('1001'), isNull);
      expect(boundedInt('-1'), isNull);
      expect(boundedInt('x'), isNull);
      expect(boundedInt(null), isNull);
    });

    test('error keys follow the API code', () {
      expect(unitErrorKey(_error('conflict', status: 409)), 'units.codeTaken');
      expect(unitErrorKey(_error('invalid_request')), 'units.codeRelated');
      expect(unitErrorKey(_error('internal')), isNull);
      expect(unitErrorKey(StateError('x')), isNull);
      expect(positionErrorKey(_error('conflict', status: 409)), 'positions.nameTaken');
      expect(positionErrorKey(_error('invalid_request')), isNull);
    });
  });

  group('Position', () {
    test('reads description and max_per_unit', () {
      final p = Position.fromJson(<String, dynamic>{
        'position_id': 'p1',
        'name': 'Kapolsek',
        'level': 50,
        'description': 'Head',
        'max_per_unit': 1,
      });
      expect((p.description, p.maxPerUnit, p.hasLimit), ('Head', 1, true));
    });

    test('no limit when max_per_unit is 0 or missing', () {
      final p = Position.fromJson(<String, dynamic>{'position_id': 'p1', 'name': 'Anggota', 'level': 10});
      expect((p.description, p.maxPerUnit, p.hasLimit), ('', 0, false));
    });
  });

  group('repositories', () {
    Map<String, Object?> page(List<Object?> items) => _ok(<String, Object?>{
          'data': items,
          'curr_page': 2,
          'total_pages': 3,
          'total_data': 25,
        });

    test('units page, create, update and delete', () async {
      final setup = _setup((RequestOptions o) {
        if (o.method == 'GET') {
          return jsonResponse(200, page(<Object?>[
            <String, Object?>{'unit_id': 'u1', 'code': '123', 'name': 'Polda'},
          ]));
        }
        return jsonResponse(200, _ok(<String, Object?>{}));
      });
      final repository = UnitsRepository(setup.client);
      final result = await repository.page(page: 2);
      expect(result.items.map((Unit u) => u.code), <String>['123']);
      expect((result.currentPage, result.totalPages, result.totalData), (2, 3, 25));
      final query = setup.adapter.requests.first.queryParameters;
      expect((query['page'], query['per_page'], query['sort']), (2, 10, 'code'));

      await repository.create(code: '1234', name: 'Polres');
      await repository.update('u1', code: '12345', name: 'Polsek');
      await repository.delete('u1');
      final sent = setup.adapter.requests.skip(1).toList();
      expect(sent.map((RequestOptions r) => '${r.method} ${r.path}'), <String>['POST /units', 'PATCH /units/u1', 'DELETE /units/u1']);
      expect(sent[0].data, <String, dynamic>{'code': '1234', 'name': 'Polres'});
      expect(sent[1].data, <String, dynamic>{'code': '12345', 'name': 'Polsek'});
    });

    test('positions page, create and update send max_per_unit', () async {
      final setup = _setup((RequestOptions o) {
        if (o.method == 'GET') {
          return jsonResponse(200, page(<Object?>[
            <String, Object?>{'position_id': 'p1', 'name': 'Kapolda', 'level': 90, 'max_per_unit': 1},
          ]));
        }
        return jsonResponse(200, _ok(<String, Object?>{}));
      });
      final repository = PositionsRepository(setup.client);
      final result = await repository.page();
      expect(result.items.single.maxPerUnit, 1);
      expect(setup.adapter.requests.first.queryParameters['sort'], '-level');

      await repository.create(name: 'Waka', level: 80, description: 'd', maxPerUnit: 2);
      await repository.update('p1', name: 'Waka', level: 81, description: '', maxPerUnit: 0);
      await repository.delete('p1');
      final sent = setup.adapter.requests.skip(1).toList();
      expect(sent[0].data, <String, dynamic>{'name': 'Waka', 'level': 80, 'description': 'd', 'max_per_unit': 2});
      expect(sent[1].path, '/positions/p1');
      expect((sent[1].data as Map)['max_per_unit'], 0);
      expect(sent[2].method, 'DELETE');
    });
  });

  group('import', () {
    test('ImportResult reads the answer', () {
      final r = ImportResult.fromJson(<String, dynamic>{'rows': 3, 'created': 0, 'dry_run': true});
      expect((r.rows, r.created, r.dryRun), (3, 0, true));
      final empty = ImportResult.fromJson(<String, dynamic>{});
      expect((empty.rows, empty.created, empty.dryRun), (0, 0, false));
    });

    test('ImportProblem reads row and column from the field', () {
      final a = ImportProblem.fromDetail(const FieldDetail('row 3 password', 'min'));
      expect((a.row, a.column, a.rule), (3, 'password', 'min'));
      final b = ImportProblem.fromDetail(const FieldDetail('row 7', 'outside'));
      expect((b.row, b.column, b.rule), (7, null, 'outside'));
      final c = ImportProblem.fromDetail(const FieldDetail('file', 'format'));
      expect((c.row, c.column, c.rule), (null, 'file', 'format'));
    });

    test('ImportProblem.fromError only reads validation_failed', () {
      final failed = ApiException(
        status: 422,
        code: 'validation_failed',
        message: 'x',
        details: const <FieldDetail>[FieldDetail('row 2 email', 'taken'), FieldDetail('row 4 username', 'duplicate')],
      );
      expect(ImportProblem.fromError(failed).map((ImportProblem p) => p.row), <int?>[2, 4]);
      expect(ImportProblem.fromError(_error('payload_too_large', status: 413)), isEmpty);
      expect(ImportProblem.fromError(null), isEmpty);
    });

    test('importUsers sends the file as multipart and dry_run only when asked', () async {
      final setup = _setup(
        (RequestOptions o) => jsonResponse(200, _ok(<String, Object?>{'rows': 2, 'created': 2, 'dry_run': false})),
      );
      final repository = UsersRepository(setup.client);
      final bytes = Uint8List.fromList(<int>[1, 2, 3]);
      final done = await repository.importUsers(bytes, 'users.xlsx');
      final checked = await repository.importUsers(bytes, 'users.xlsx', dryRun: true);
      expect(done.created, 2);
      expect(checked.rows, 2);
      final first = setup.adapter.requests[0];
      final second = setup.adapter.requests[1];
      expect((first.method, first.path), ('POST', '/users/import'));
      expect(first.queryParameters.containsKey('dry_run'), isFalse);
      expect(second.queryParameters['dry_run'], true);
      expect(first.data, isA<FormData>());
      expect((first.data as FormData).files.single.key, 'file');
      expect((first.data as FormData).files.single.value.filename, 'users.xlsx');
    });
  });
}
