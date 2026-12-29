/// A job of the organisation (GET /positions) with its level, 0-1000: higher is more senior. The level of a user is
/// the level of the position unless it was set by hand.
class Position {
  const Position({
    required this.id,
    required this.name,
    required this.level,
    this.description = '',
    this.maxPerUnit = 0,
  });

  factory Position.fromJson(Map<String, dynamic> json) {
    return Position(
      id: json['position_id'] as String,
      name: (json['name'] as String?) ?? '',
      level: (json['level'] as num?)?.toInt() ?? 0,
      description: (json['description'] as String?) ?? '',
      maxPerUnit: (json['max_per_unit'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final String name;
  final int level;
  final String description;

  /// The most holders of this position in one unit; 0 for no limit (1 for a head: one Kapolsek per Polsek).
  final int maxPerUnit;

  /// True when a unit can have only so many holders of this position.
  bool get hasLimit => maxPerUnit > 0;

  /// `Manager (50)`
  String get label => '$name ($level)';
}
