/// A group of a user, with its name (an extra group).
class GroupRef {
  const GroupRef({required this.id, required this.name});

  factory GroupRef.fromJson(Map<String, dynamic> json) {
    return GroupRef(id: json['group_id'] as String, name: (json['name'] as String?) ?? '');
  }

  final String id;
  final String name;
}

/// A user of the signed-in tenant (GET /users).
class User {
  const User({
    required this.id,
    required this.username,
    required this.email,
    required this.name,
    required this.groupId,
    required this.isActive,
    required this.level,
    this.groupName,
    this.groupRank = 0,
    this.unitId,
    this.unitCode,
    this.unitName,
    this.extraGroups = const <GroupRef>[],
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['user_id'] as String,
      username: json['username'] as String,
      email: (json['email'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      groupId: json['group_id'] as String?,
      isActive: (json['is_active'] as bool?) ?? true,
      level: (json['level'] as String?) ?? 'tenant',
      groupName: json['group_name'] as String?,
      groupRank: (json['group_rank'] as num?)?.toInt() ?? 0,
      unitId: json['unit_id'] as String?,
      unitCode: json['unit_code'] as String?,
      unitName: json['unit_name'] as String?,
      extraGroups: <GroupRef>[
        for (final Object? item in (json['extra_groups'] as List<dynamic>?) ?? const <dynamic>[])
          GroupRef.fromJson(item! as Map<String, dynamic>),
      ],
    );
  }

  final String id;
  final String username;
  final String email;
  final String name;
  final String? groupId;
  final bool isActive;
  final String level;

  /// The name of the group, sent by the API with every user (null: no group).
  final String? groupName;

  /// The level in the group, 0-1000. In a group whose members see only their own group, a user sees the users
  /// of lower or equal level, so a manager sees the staff and the staff does not see the manager.
  final int groupRank;

  /// More groups of a person with two roles ([groupId] is the primary group). Their permissions add up.
  final List<GroupRef> extraGroups;

  /// The unit of the organisation tree (null: none) with its code and name, sent by the API with every user.
  final String? unitId;
  final String? unitCode;
  final String? unitName;

  /// What to show as the headline of a row.
  String get displayName => name.isEmpty ? username : name;
}

/// The filters of the user list. The API only supports exact filters, so `username` is an exact match.
class UsersFilters {
  const UsersFilters({this.username = '', this.groupId, this.isActive});

  final String username;
  final String? groupId;
  final bool? isActive;

  bool get isEmpty => username.isEmpty && groupId == null && isActive == null;

  Map<String, dynamic> toQuery() {
    return <String, dynamic>{
      if (isActive != null) 'is_active': isActive.toString(),
      if (groupId != null) 'group_id': groupId,
      if (username.isNotEmpty) 'username': username,
    };
  }
}
