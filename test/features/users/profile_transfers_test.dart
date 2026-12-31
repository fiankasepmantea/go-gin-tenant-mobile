import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:go_gin_tenant_mobile/core/api/api_client.dart';
import 'package:go_gin_tenant_mobile/core/api/tokens.dart';
import 'package:go_gin_tenant_mobile/core/config/app_config.dart';
import 'package:go_gin_tenant_mobile/features/groups/data/group.dart';
import 'package:go_gin_tenant_mobile/features/groups/data/groups_repository.dart';
import 'package:go_gin_tenant_mobile/features/users/data/transfer.dart';
import 'package:go_gin_tenant_mobile/features/users/data/user.dart';
import 'package:go_gin_tenant_mobile/features/users/data/users_repository.dart';
import 'package:go_gin_tenant_mobile/features/users/screens/transfers_screen.dart';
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

Map<String, Object?> _userJson({String? avatar}) => <String, Object?>{
      'user_id': 'u1',
      'username': 'andi',
      'email': 'andi@x.test',
      'name': 'Andi',
      'is_active': true,
      'level': 'tenant',
      'group_rank': 30,
      'avatar_file_id': avatar,
    };

void main() {
  group('User', () {
    test('reads the picture and keeps every field when the status changes', () {
      final user = User.fromJson(<String, dynamic>{..._userJson(avatar: 'f1'), 'unit_name': 'Polres Bandung', 'group_name': 'polres'});
      expect(user.avatarFileId, 'f1');
      final off = user.withActive(active: false);
      expect(off.isActive, isFalse);
      expect(off.avatarFileId, 'f1');
      expect(off.groupRank, 30);
      expect(off.unitName, 'Polres Bandung');
      expect(off.groupName, 'polres');
    });

    test('an older API without a picture gives none', () {
      expect(User.fromJson(<String, dynamic>{..._userJson()}).avatarFileId, isNull);
    });
  });

  group('UsersFilters', () {
    test('sends the text filters only when they are filled', () {
      expect(const UsersFilters().toQuery(), isEmpty);
      expect(const UsersFilters(username: 'an', name: 'Satu').toQuery(), <String, dynamic>{'username': 'an', 'q': 'Satu'});
      expect(const UsersFilters(name: 'x').isEmpty, isFalse);
    });
  });

  group('Group', () {
    test('reads the default level, 0 for an older API', () {
      expect(Group.fromJson(<String, dynamic>{'group_id': 'g', 'name': 'n', 'default_rank': 30}).defaultRank, 30);
      expect(Group.fromJson(<String, dynamic>{'group_id': 'g', 'name': 'n'}).defaultRank, 0);
    });

    test('sends the default level with create and update', () async {
      final setup = _setup((RequestOptions o) => jsonResponse(200, _ok(<String, Object?>{})));
      final repository = GroupsRepository(setup.client);
      await repository.create(name: 'n', description: '', defaultRank: 30);
      await repository.update('g1', name: 'n', description: '', defaultRank: 10);
      expect(setup.adapter.requests[0].data, containsPair('default_rank', 30));
      expect(setup.adapter.requests[1].data, containsPair('default_rank', 10));
    });
  });

  group('Transfer', () {
    test('tells what moved and labels the unit with the name first', () {
      final t = Transfer.fromJson(<String, dynamic>{
        'user_transfer_id': 't1',
        'created_at': '2026-12-17T07:05:00Z',
        'from_unit_code': '12345',
        'from_unit_name': 'Polres Bandung',
        'to_unit_code': '1245678',
        'to_unit_name': 'Polsek Banyumanik',
        'from_group_name': 'polres',
        'to_group_name': 'polres',
      });
      expect(t.unitMoved, isTrue);
      expect(t.groupMoved, isFalse);
      expect(t.positionOrLevelMoved, isFalse);
      expect(t.fromUnit, 'Polres Bandung (12345)');
      expect(t.toUnit, 'Polsek Banyumanik (1245678)');
      // An older API sends no kind: it is a move.
      expect(t.effectiveKind, Transfer.kindTransfer);
      expect(t.changedByName, isNull);
    });

    test('reads the kind, the position, the level and who did it', () {
      final t = Transfer.fromJson(<String, dynamic>{
        'user_transfer_id': 't2',
        'created_at': '2026-12-25T06:51:00Z',
        'kind': 'promotion',
        'from_position_name': 'Wakapolsek',
        'to_position_name': 'Kapolsek',
        'from_rank': 40,
        'to_rank': 50,
        'changed_by_name': 'Org Admin',
      });
      expect(t.effectiveKind, Transfer.kindPromotion);
      expect(t.positionOrLevelMoved, isTrue);
      expect(t.unitMoved, isFalse);
      expect(t.fromPosition, 'Wakapolsek (40)');
      expect(t.toPosition, 'Kapolsek (50)');
      expect(t.changedByName, 'Org Admin');
    });

    test('a level change without a position name still shows the level', () {
      final t = Transfer.fromJson(<String, dynamic>{
        'user_transfer_id': 't3',
        'created_at': '2026-12-25T06:51:00Z',
        'kind': 'demotion',
        'from_rank': 50,
        'to_rank': 40,
      });
      expect(t.fromPosition, '50');
      expect(t.toPosition, '40');
      expect(Transfer.positionLabel(null, null), isNull);
    });

    test('a user without a unit has none to show', () {
      expect(Transfer.unitLabel(null, null), isNull);
      expect(Transfer.unitLabel('', ''), isNull);
      expect(Transfer.unitLabel('1', null), '1');
      expect(Transfer.unitLabel(null, 'Mabes'), 'Mabes');
    });

    test('formats the time with two digits', () {
      expect(formatTransferTime(DateTime.utc(2026, 1, 2, 3, 4)).length, 16);
    });
  });

  group('UsersRepository', () {
    test('loads the transfers, the profile and creates a user with its id', () async {
      final setup = _setup((RequestOptions o) {
        switch (o.path) {
          case '/users/u1/transfers':
            return jsonResponse(200, _ok(<Object?>[
              <String, Object?>{'user_transfer_id': 't1', 'created_at': '2026-12-17T07:05:00Z', 'to_group_name': 'polsek'},
            ]));
          case '/auth/profile':
            return jsonResponse(200, _ok(_userJson(avatar: 'f9')));
          default:
            return jsonResponse(201, _ok(_userJson()));
        }
      });
      final repository = UsersRepository(setup.client);

      final moves = await repository.transfers('u1');
      expect(moves.single.toGroupName, 'polsek');
      expect(moves.single.fromGroupName, isNull);

      expect((await repository.profile()).avatarFileId, 'f9');

      final id = await repository.create(name: 'Andi', username: 'andi', email: 'andi@x.test', password: 'password-123456', isActive: true);
      expect(id, 'u1');
    });

    test('uploads the picture as multipart and removes it', () async {
      final setup = _setup((RequestOptions o) => jsonResponse(200, _ok(_userJson(avatar: 'f2'))));
      final repository = UsersRepository(setup.client);
      await repository.setAvatar('u1', Uint8List.fromList(<int>[1, 2, 3]), filename: 'me.jpg');
      await repository.removeAvatar('u1');
      final put = setup.adapter.requests[0];
      expect(put.method, 'PUT');
      expect(put.path, '/users/u1/avatar');
      expect(put.data, isA<FormData>());
      expect((put.data as FormData).files.single.key, 'file');
      expect(setup.adapter.requests[1].method, 'DELETE');
    });

    test('reads the bytes of a picture', () async {
      final setup = _setup((RequestOptions o) => ResponseBody.fromBytes(<int>[9, 8, 7], 200));
      final bytes = await UsersRepository(setup.client).avatar('u1');
      expect(bytes, <int>[9, 8, 7]);
      expect(setup.adapter.requests.single.responseType, ResponseType.bytes);
    });
  });
}
