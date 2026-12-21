import '../../core/api/api_client.dart';
import '../../core/api/parsing.dart';
import 'position.dart';

/// The positions of the tenant, for the picker of the user form. Managing them is done in the web console.
class PositionsRepository {
  PositionsRepository(this._api);

  final ApiClient _api;

  /// The first 100 positions, the most senior first (the API caps a page at 100).
  Future<List<Position>> list() async {
    final body = await _api.get(
      '/positions',
      query: <String, dynamic>{'per_page': 100, 'sort': '-level'},
    );
    return PagedResult<Position>.fromEnvelope(body, Position.fromJson).items;
  }
}
