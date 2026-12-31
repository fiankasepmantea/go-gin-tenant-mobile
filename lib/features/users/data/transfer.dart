/// One entry of the history of a user (GET /users/:id/transfers): a move between units or groups, a promotion, a
/// demotion or a change of position. Names and codes are as they were at the time, so a rename later does not
/// rewrite history. null means "none".
class Transfer {
  const Transfer({
    required this.id,
    required this.createdAt,
    this.kind,
    this.fromUnitCode,
    this.fromUnitName,
    this.toUnitCode,
    this.toUnitName,
    this.fromGroupName,
    this.toGroupName,
    this.fromPositionName,
    this.toPositionName,
    this.fromRank,
    this.toRank,
    this.changedByName,
  });

  factory Transfer.fromJson(Map<String, dynamic> json) {
    return Transfer(
      id: json['user_transfer_id'] as String,
      createdAt: DateTime.tryParse((json['created_at'] as String?) ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
      kind: json['kind'] as String?,
      fromUnitCode: json['from_unit_code'] as String?,
      fromUnitName: json['from_unit_name'] as String?,
      toUnitCode: json['to_unit_code'] as String?,
      toUnitName: json['to_unit_name'] as String?,
      fromGroupName: json['from_group_name'] as String?,
      toGroupName: json['to_group_name'] as String?,
      fromPositionName: json['from_position_name'] as String?,
      toPositionName: json['to_position_name'] as String?,
      fromRank: (json['from_rank'] as num?)?.toInt(),
      toRank: (json['to_rank'] as num?)?.toInt(),
      changedByName: json['changed_by_name'] as String?,
    );
  }

  static const String kindTransfer = 'transfer';
  static const String kindPromotion = 'promotion';
  static const String kindDemotion = 'demotion';
  static const String kindPosition = 'position';

  final String id;
  final DateTime createdAt;

  /// `transfer`, `promotion`, `demotion` or `position`; null for an API that does not send it.
  final String? kind;
  final String? fromUnitCode;
  final String? fromUnitName;
  final String? toUnitCode;
  final String? toUnitName;
  final String? fromGroupName;
  final String? toGroupName;
  final String? fromPositionName;
  final String? toPositionName;
  final int? fromRank;
  final int? toRank;
  final String? changedByName;

  bool get unitMoved => fromUnitCode != toUnitCode;
  bool get groupMoved => fromGroupName != toGroupName;
  bool get positionMoved => fromPositionName != toPositionName;
  bool get levelMoved => fromRank != toRank;

  /// What kind of entry this is; an older API without `kind` only knows moves.
  String get effectiveKind => kind ?? kindTransfer;

  /// `Polres Bandung (12345)`, or null for none. The name comes first: it is what people read.
  static String? unitLabel(String? code, String? name) {
    final hasCode = code != null && code.isNotEmpty;
    final hasName = name != null && name.isNotEmpty;
    if (hasName && hasCode) return '$name ($code)';
    if (hasName) return name;
    if (hasCode) return code;
    return null;
  }

  /// `Wakapolsek (40)`, `Wakapolsek` or `40`, or null for none.
  static String? positionLabel(String? name, int? rank) {
    final hasName = name != null && name.isNotEmpty;
    if (hasName && rank != null) return '$name ($rank)';
    if (hasName) return name;
    if (rank != null) return '$rank';
    return null;
  }

  String? get fromUnit => unitLabel(fromUnitCode, fromUnitName);
  String? get toUnit => unitLabel(toUnitCode, toUnitName);
  String? get fromPosition => positionLabel(fromPositionName, fromRank);
  String? get toPosition => positionLabel(toPositionName, toRank);

  /// Whether the position or the level changed (one line: `Wakapolsek (40) → Kapolsek (50)`).
  bool get positionOrLevelMoved => positionMoved || levelMoved;
}
