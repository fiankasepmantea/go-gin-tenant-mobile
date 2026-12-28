/// A job of the organisation (GET /positions) with its level, 0-1000: higher is more senior. The level of a user is
/// the level of the position unless it was set by hand.
class Position {
  const Position({required this.id, required this.name, required this.level, this.maxPerUnit = 0});

  factory Position.fromJson(Map<String, dynamic> json) {
    return Position(
      id: json['position_id'] as String,
      name: (json['name'] as String?) ?? '',
      level: (json['level'] as num?)?.toInt() ?? 0,
      maxPerUnit: (json['max_per_unit'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final String name;
  final int level;

  /// The most holders of this position in one unit; 0 for no limit (1 for a head: one Kapolsek per Polsek).
  final int maxPerUnit;

  /// `Manager (50)`
  String get label => '$name ($level)';
}
