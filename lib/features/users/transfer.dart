/// One move of a user between units or groups (GET /users/:id/transfers). Names and codes are as they were at the
/// time of the move, so a rename later does not rewrite history. null means "none".
class Transfer {
  const Transfer({
    required this.id,
    required this.createdAt,
    this.fromUnitCode,
    this.fromUnitName,
    this.toUnitCode,
    this.toUnitName,
    this.fromGroupName,
    this.toGroupName,
  });

  factory Transfer.fromJson(Map<String, dynamic> json) {
    return Transfer(
      id: json['user_transfer_id'] as String,
      createdAt: DateTime.tryParse((json['created_at'] as String?) ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
      fromUnitCode: json['from_unit_code'] as String?,
      fromUnitName: json['from_unit_name'] as String?,
      toUnitCode: json['to_unit_code'] as String?,
      toUnitName: json['to_unit_name'] as String?,
      fromGroupName: json['from_group_name'] as String?,
      toGroupName: json['to_group_name'] as String?,
    );
  }

  final String id;
  final DateTime createdAt;
  final String? fromUnitCode;
  final String? fromUnitName;
  final String? toUnitCode;
  final String? toUnitName;
  final String? fromGroupName;
  final String? toGroupName;

  bool get unitMoved => fromUnitCode != toUnitCode;
  bool get groupMoved => fromGroupName != toGroupName;

  /// "12345 · Polres Bandung", or null for none.
  static String? unitLabel(String? code, String? name) {
    final parts = <String>[if (code != null && code.isNotEmpty) code, if (name != null && name.isNotEmpty) name];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  String? get fromUnit => unitLabel(fromUnitCode, fromUnitName);
  String? get toUnit => unitLabel(toUnitCode, toUnitName);
}
