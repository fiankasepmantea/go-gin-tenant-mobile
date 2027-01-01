import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:go_gin_tenant_mobile/core/api/api_client.dart';
import 'package:go_gin_tenant_mobile/core/api/tokens.dart';
import 'package:go_gin_tenant_mobile/core/config/app_config.dart';
import 'package:go_gin_tenant_mobile/features/tenant/data/tenant_info.dart';
import 'package:go_gin_tenant_mobile/features/tenant/data/tenant_repository.dart';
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
  group('TenantInfo', () {
    test('reads the name and whether there is a logo, none for an older API', () {
      final t = TenantInfo.fromJson(<String, dynamic>{'code': 'demo', 'name': 'Demo', 'has_logo': true});
      expect(t.code, 'demo');
      expect(t.hasLogo, isTrue);
      expect(TenantInfo.fromJson(<String, dynamic>{'code': 'demo', 'name': 'Demo'}).hasLogo, isFalse);
    });
  });

  group('TenantRepository', () {
    test('reads the own tenant', () async {
      final setup = _setup((RequestOptions o) => jsonResponse(200, _ok(<String, Object?>{'code': 'demo', 'name': 'Demo', 'has_logo': false})));
      final info = await TenantRepository(setup.client).info();
      expect(info.name, 'Demo');
      expect(setup.adapter.requests.single.path, '/tenant');
    });

    test('sends the logo as a file field and removes it', () async {
      final setup = _setup((RequestOptions o) => jsonResponse(200, _ok(<String, Object?>{'code': 'demo', 'name': 'Demo', 'has_logo': o.method == 'PUT'})));
      final repository = TenantRepository(setup.client);
      final set = await repository.setLogo(Uint8List.fromList(<int>[1, 2, 3]), filename: 'logo.jpg');
      expect(set.hasLogo, isTrue);
      expect(setup.adapter.requests[0].method, 'PUT');
      expect(setup.adapter.requests[0].path, '/tenant/logo');
      expect((setup.adapter.requests[0].data as FormData).files.single.key, 'file');
      final removed = await repository.removeLogo();
      expect(removed.hasLogo, isFalse);
      expect(setup.adapter.requests[1].method, 'DELETE');
    });

    test('reads the public logo of a tenant by its code', () async {
      final setup = _setup((RequestOptions o) => ResponseBody.fromBytes(<int>[9, 8, 7], 200));
      final bytes = await TenantRepository(setup.client).logo('demo-mabes');
      expect(bytes, <int>[9, 8, 7]);
      expect(setup.adapter.requests.single.path, '/public/tenants/demo-mabes/logo');
    });
  });
}
