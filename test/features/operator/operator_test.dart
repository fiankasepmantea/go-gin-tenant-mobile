import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:go_gin_tenant_mobile/core/api/api_client.dart';
import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/api/tokens.dart';
import 'package:go_gin_tenant_mobile/core/config/app_config.dart';
import 'package:go_gin_tenant_mobile/features/operator/data/operator_models.dart';
import 'package:go_gin_tenant_mobile/features/operator/data/operator_repository.dart';
import 'package:go_gin_tenant_mobile/features/operator/logic/operator_filter.dart';
import '../../support/fake_adapter.dart';
import '../../support/memory_token_store.dart';

final DateTime _now = DateTime.utc(2026, 1, 1, 12);

Map<String, Object?> _ok(Object? data) => <String, Object?>{'success': true, 'code': 'ok', 'data': data};

Map<String, Object?> _page(List<Object?> items) => _ok(<String, Object?>{
      'total_data': items.length,
      'total_pages': 1,
      'curr_page': 1,
      'data': items,
    });

Map<String, Object?> _tenant(String code, {String name = '', String status = 'active', int? daysLeft, bool overdue = false, bool inGrace = false}) =>
    <String, Object?>{
      'code': code,
      'name': name.isEmpty ? code : name,
      'status': status,
      'days_left': daysLeft,
      'overdue': overdue,
      'in_grace': inGrace,
    };

({ApiClient client, FakeAdapter adapter}) _setup(ResponseBody Function(RequestOptions o) handler) {
  final adapter = FakeAdapter(handler);
  const config = AppConfig(apiBaseUrl: 'http://test');
  final dio = Dio(BaseOptions(baseUrl: config.apiUrl))..httpClientAdapter = adapter;
  final client = ApiClient(
    config: config,
    tokenStore: MemoryTokenStore(
      Tokens(accessToken: 'user-token', refreshToken: 'r', accessExpiresAt: _now.add(const Duration(minutes: 15))),
    ),
    onSessionExpired: () {},
    dio: dio,
    refreshDio: dio,
    clock: () => _now,
  );
  return (client: client, adapter: adapter);
}

OperatorTenant _t(String code, {String status = 'active', int? daysLeft, bool overdue = false, bool inGrace = false, String name = ''}) =>
    OperatorTenant.fromJson(_tenant(code, name: name, status: status, daysLeft: daysLeft, overdue: overdue, inGrace: inGrace));

void main() {
  group('OperatorTenant', () {
    test('the state follows the order suspended, ended, grace, soon, active', () {
      expect(_t('a', status: 'suspended', daysLeft: 100).state, OperatorState.suspended);
      expect(_t('a', overdue: true, daysLeft: -3).state, OperatorState.overdue);
      expect(_t('a', inGrace: true, daysLeft: -1).state, OperatorState.grace);
      expect(_t('a', daysLeft: 30).state, OperatorState.soon);
      expect(_t('a', daysLeft: 31).state, OperatorState.ok);
      expect(_t('a').state, OperatorState.open);
    });

    test('only suspended, ended, grace and soon need attention', () {
      expect(_t('a', daysLeft: 5).needsAttention, isTrue);
      expect(_t('a', daysLeft: 200).needsAttention, isFalse);
      expect(_t('a').needsAttention, isFalse);
    });

    test('dates are cut to the day', () {
      final t = OperatorTenant.fromJson(<String, dynamic>{'code': 'a', 'contract_ends_on': '2026-03-01T00:00:00Z'});
      expect(t.endsOn, '2026-03-01');
    });

    test('an amount is grouped by thousands', () {
      expect(formatAmount(0), '0');
      expect(formatAmount(1500000), '1.500.000');
      expect(formatAmount(-2500), '-2.500');
    });

    test('an empty amount is left out of the contract body, an empty date clears it', () {
      final body = contractBody(amount: ' ', startsOn: '', endsOn: '2026-12-31', graceDays: 'x', note: ' hi ');
      expect(body.containsKey('amount'), isFalse);
      expect(body['starts_on'], '');
      expect(body['ends_on'], '2026-12-31');
      expect(body['grace_days'], 0);
      expect(body['note'], 'hi');
      expect(contractBody(amount: '1000', startsOn: '', endsOn: '', graceDays: '7', note: '')['amount'], 1000);
    });
  });

  group('filterTenants', () {
    final all = <OperatorTenant>[
      _t('alpha', name: 'Alpha Corp', daysLeft: 400),
      _t('beta', name: 'Beta', daysLeft: 10),
      _t('gamma', status: 'suspended'),
      _t('delta', overdue: true, daysLeft: -2),
    ];

    List<String> codes(OperatorFilter f, [String q = '']) => filterTenants(all, f, q).map((OperatorTenant t) => t.code).toList();

    test('filters by need', () {
      expect(codes(OperatorFilter.all), <String>['alpha', 'beta', 'gamma', 'delta']);
      expect(codes(OperatorFilter.attention), <String>['beta', 'gamma', 'delta']);
      expect(codes(OperatorFilter.suspended), <String>['gamma']);
      expect(codes(OperatorFilter.due), <String>['beta', 'delta']);
    });

    test('searches name and code in any case, together with the filter', () {
      expect(codes(OperatorFilter.all, 'ALPHA'), <String>['alpha']);
      expect(codes(OperatorFilter.all, 'corp'), <String>['alpha']);
      expect(codes(OperatorFilter.attention, 'alpha'), isEmpty);
    });

    test('counts what needs attention', () {
      expect(attentionCount(all), 3);
    });
  });

  group('OperatorRepository', () {
    test('sends the operator key, never the user token, and reads the list', () async {
      final setup = _setup((RequestOptions o) => jsonResponse(200, _page(<Object?>[_tenant('a'), _tenant('b')])));
      final list = await OperatorRepository(setup.client, 'op-key').tenants();
      expect(list.map((OperatorTenant t) => t.code), <String>['a', 'b']);
      final request = setup.adapter.requests.single;
      expect(request.path, '/operator/tenants');
      expect(request.headers['Authorization'], 'Bearer op-key');
    });

    test('a wrong key is an unauthorized error and is not refreshed', () async {
      final setup = _setup((RequestOptions o) => jsonResponse(401, <String, Object?>{'success': false, 'code': 'unauthorized', 'message': 'no'}));
      await expectLater(
        OperatorRepository(setup.client, 'bad').tenants(),
        throwsA(isA<ApiException>().having((ApiException e) => e.status, 'status', 401)),
      );
      expect(setup.adapter.requests.length, 1);
    });

    test('creates a tenant with its first administrator', () async {
      final setup = _setup((RequestOptions o) => jsonResponse(201, _ok(_tenant('new', name: 'New'))));
      final tenant = await OperatorRepository(setup.client, 'k').create(
        code: 'new',
        name: 'New',
        adminUsername: 'boss',
        adminEmail: 'boss@example.com',
        adminName: 'Boss',
        adminPassword: 'a-long-password',
      );
      expect(tenant.name, 'New');
      final request = setup.adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/operator/tenants');
      final data = request.data as Map<String, dynamic>;
      expect(data['code'], 'new');
      expect((data['admin'] as Map<String, dynamic>)['username'], 'boss');
    });

    test('renames a tenant with PATCH', () async {
      final setup = _setup((RequestOptions o) => jsonResponse(200, _ok(_tenant('a', name: 'Renamed'))));
      final tenant = await OperatorRepository(setup.client, 'k').rename('a', 'Renamed');
      expect(tenant.name, 'Renamed');
      final request = setup.adapter.requests.single;
      expect(request.method, 'PATCH');
      expect(request.path, '/operator/tenants/a');
      expect(request.data, <String, dynamic>{'name': 'Renamed'});
    });

    test('saves a contract with PUT', () async {
      final setup = _setup((RequestOptions o) => jsonResponse(200, _ok(_tenant('a'))));
      await OperatorRepository(setup.client, 'k').setContract('a', <String, dynamic>{'grace_days': 5});
      final request = setup.adapter.requests.single;
      expect(request.method, 'PUT');
      expect(request.path, '/operator/tenants/a/contract');
    });

    test('the contract check returns the suspended codes', () async {
      final setup = _setup((RequestOptions o) => jsonResponse(200, _ok(<String, Object?>{'suspended': <String>['x', 'y']})));
      expect(await OperatorRepository(setup.client, 'k').enforce(), <String>['x', 'y']);
    });
  });
}
