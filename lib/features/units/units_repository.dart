import '../../core/api/api_client.dart';
import '../../core/api/parsing.dart';
import 'unit.dart';

/// The units of the tenant. Only administrators may read them; managing units is done in the web console.
class UnitsRepository {
  UnitsRepository(this._api);

  final ApiClient _api;

  /// The first 100 units by code (the API caps a page at 100).
  Future<List<Unit>> list() async {
    final body = await _api.get(
      '/units',
      query: <String, dynamic>{'per_page': 100, 'sort': 'code'},
    );
    return PagedResult<Unit>.fromEnvelope(body, Unit.fromJson).items;
  }
}
