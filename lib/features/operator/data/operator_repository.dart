import 'package:go_gin_tenant_mobile/core/api/api_client.dart';
import 'package:go_gin_tenant_mobile/core/api/parsing.dart';
import 'package:go_gin_tenant_mobile/features/operator/data/operator_models.dart';

/// The operator API (`/operator/*`, docs/guides/operator.md in the backend). It is not a tenant API: the caller is
/// known by the operator key, sent as `Authorization: Bearer <key>`. The key is given by the caller for every
/// repository and lives in memory only; the calls are `authenticated: false` for [ApiClient], so no user token is
/// added and no refresh is tried.
class OperatorRepository {
  OperatorRepository(this._api, this._key);

  final ApiClient _api;
  final String _key;

  Map<String, String> get _headers => <String, String>{'Authorization': 'Bearer $_key'};

  Future<dynamic> _call(String method, String path, {Object? data, Map<String, dynamic>? query}) {
    return _api.request(method, path, data: data, query: query, headers: _headers, authenticated: false);
  }

  /// GET /operator/tenants: every tenant, the ones that need attention first.
  Future<List<OperatorTenant>> tenants() async {
    final body = await _call('GET', '/operator/tenants');
    return PagedResult<OperatorTenant>.fromEnvelope(body, OperatorTenant.fromJson).items;
  }

  /// GET /operator/tenants/due?within=N: active tenants whose contract ends within N days or already ended.
  Future<List<OperatorTenant>> due({int within = 30}) async {
    final body = await _call('GET', '/operator/tenants/due', query: <String, dynamic>{'within': within});
    return PagedResult<OperatorTenant>.fromEnvelope(body, OperatorTenant.fromJson).items;
  }

  /// PUT /operator/tenants/:code/contract. The server also syncs the status with the new contract.
  Future<OperatorTenant> setContract(String code, Map<String, dynamic> body) async {
    final answer = await _call('PUT', '/operator/tenants/${Uri.encodeComponent(code)}/contract', data: body);
    return parseBody<OperatorTenant>(() => OperatorTenant.fromJson(asMap(envelopeData(answer))));
  }

  Future<void> suspend(String code, {String reason = ''}) async {
    await _call('POST', '/operator/tenants/${Uri.encodeComponent(code)}/suspend', data: <String, dynamic>{'reason': reason});
  }

  Future<void> resume(String code) async {
    await _call('POST', '/operator/tenants/${Uri.encodeComponent(code)}/resume');
  }

  /// POST /operator/enforce: suspends every tenant whose contract and grace days ran out. Returns their codes.
  Future<List<String>> enforce() async {
    final body = await _call('POST', '/operator/enforce');
    return parseBody<List<String>>(() {
      final data = asMap(envelopeData(body));
      return <String>[for (final item in (data['suspended'] as List<dynamic>? ?? const <dynamic>[])) '$item'];
    });
  }

  /// POST /operator/tenants: a tenant with its first administrator.
  Future<OperatorTenant> create({
    required String code,
    required String name,
    required String adminUsername,
    required String adminEmail,
    required String adminName,
    required String adminPassword,
  }) async {
    final answer = await _call(
      'POST',
      '/operator/tenants',
      data: <String, dynamic>{
        'code': code,
        'name': name,
        'admin': <String, dynamic>{
          'username': adminUsername,
          'email': adminEmail,
          'name': adminName,
          'password': adminPassword,
        },
      },
    );
    return parseBody<OperatorTenant>(() => OperatorTenant.fromJson(asMap(envelopeData(answer))));
  }

  /// PATCH /operator/tenants/:code: rename.
  Future<OperatorTenant> rename(String code, String name) async {
    final answer = await _call('PATCH', '/operator/tenants/${Uri.encodeComponent(code)}', data: <String, dynamic>{'name': name});
    return parseBody<OperatorTenant>(() => OperatorTenant.fromJson(asMap(envelopeData(answer))));
  }
}
