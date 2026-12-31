/// A unit of the organisation tree of the tenant (GET /units). The code is digits only and builds the tree:
/// 123 is below 1, and 12345 is below 123.
class Unit {
  const Unit({required this.id, required this.code, required this.name});

  factory Unit.fromJson(Map<String, dynamic> json) {
    return Unit(
      id: json['unit_id'] as String,
      code: (json['code'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
    );
  }

  final String id;
  final String code;
  final String name;

  /// `123 · Polda Jabar`
  String get label => '$code · $name';
}
