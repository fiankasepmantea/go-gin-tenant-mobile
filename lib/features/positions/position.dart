/// A job of the organisation (GET /positions) with its level, 0-1000: higher is more senior. The level of a user is
/// the level of the position unless it was set by hand.
class Position {
  const Position({required this.id, required this.name, required this.level});

  factory Position.fromJson(Map<String, dynamic> json) {
    return Position(
      id: json['position_id'] as String,
      name: (json['name'] as String?) ?? '',
      level: (json['level'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final String name;
  final int level;

  /// `Manager (50)`
  String get label => '$name ($level)';
}
