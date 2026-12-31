import 'package:go_gin_tenant_mobile/core/api/api_client.dart';
import 'package:go_gin_tenant_mobile/core/api/parsing.dart';
import 'package:go_gin_tenant_mobile/features/units/data/unit.dart';

/// The units of the tenant (docs/users-api.md and docs/hierarchy.md in the backend). Only administrators may read
/// them.
class UnitsRepository {
  UnitsRepository(this._api);

  final ApiClient _api;

  static const int perPage = 10;

  /// The first 100 units by code (the API caps a page at 100), for the pickers.
  Future<List<Unit>> list() async {
    final body = await _api.get(
      '/units',
      query: <String, dynamic>{'per_page': 100, 'sort': 'code'},
    );
    return PagedResult<Unit>.fromEnvelope(body, Unit.fromJson).items;
  }

  /// One page of the management list, by code.
  Future<PagedResult<Unit>> page({int page = 1, int size = perPage}) async {
    final body = await _api.get(
      '/units',
      query: <String, dynamic>{'page': page, 'per_page': size, 'sort': 'code'},
    );
    return PagedResult<Unit>.fromEnvelope(body, Unit.fromJson);
  }

  Future<void> create({required String code, required String name}) async {
    await _api.post('/units', data: <String, dynamic>{'code': code, 'name': name});
  }

  /// A new code also changes the codes of the units below (the API does it). 409: the code is taken, 400: the code
  /// is related by prefix to the old one or to another unit.
  Future<void> update(String id, {required String code, required String name}) async {
    await _api.patch('/units/$id', data: <String, dynamic>{'code': code, 'name': name});
  }

  Future<void> delete(String id) async {
    await _api.delete('/units/$id');
  }
}
