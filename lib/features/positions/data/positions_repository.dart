import 'package:go_gin_tenant_mobile/core/api/api_client.dart';
import 'package:go_gin_tenant_mobile/core/api/parsing.dart';
import 'package:go_gin_tenant_mobile/features/positions/data/position.dart';

/// The positions of the tenant (docs/positions.md in the backend).
class PositionsRepository {
  PositionsRepository(this._api);

  final ApiClient _api;

  static const int perPage = 10;

  /// The first 100 positions, the most senior first (the API caps a page at 100), for the pickers.
  Future<List<Position>> list() async {
    final body = await _api.get(
      '/positions',
      query: <String, dynamic>{'per_page': 100, 'sort': '-level'},
    );
    return PagedResult<Position>.fromEnvelope(body, Position.fromJson).items;
  }

  /// One page of the management list, the most senior first.
  Future<PagedResult<Position>> page({int page = 1, int size = perPage}) async {
    final body = await _api.get(
      '/positions',
      query: <String, dynamic>{'page': page, 'per_page': size, 'sort': '-level'},
    );
    return PagedResult<Position>.fromEnvelope(body, Position.fromJson);
  }

  Future<void> create({
    required String name,
    required int level,
    required String description,
    required int maxPerUnit,
  }) async {
    await _api.post('/positions', data: <String, dynamic>{
      'name': name,
      'level': level,
      'description': description,
      'max_per_unit': maxPerUnit,
    });
  }

  Future<void> update(
    String id, {
    required String name,
    required int level,
    required String description,
    required int maxPerUnit,
  }) async {
    await _api.patch('/positions/$id', data: <String, dynamic>{
      'name': name,
      'level': level,
      'description': description,
      'max_per_unit': maxPerUnit,
    });
  }

  Future<void> delete(String id) async {
    await _api.delete('/positions/$id');
  }
}
