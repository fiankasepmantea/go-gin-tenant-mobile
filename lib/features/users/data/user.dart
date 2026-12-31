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
    this.phone,
    this.groupRank = 0,
    this.unitId,
    this.unitCode,
    this.unitName,
    this.positionId,
    this.positionName,
    this.avatarFileId,
    this.extraGroups = const <GroupRef>[],
    this.canManage = true,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['user_id'] as String,
      username: json['username'] as String,
      email: (json['email'] as String?) ?? '',
      phone: json['phone'] as String?,
      name: (json['name'] as String?) ?? '',
      groupId: json['group_id'] as String?,
      isActive: (json['is_active'] as bool?) ?? true,
      level: (json['level'] as String?) ?? 'tenant',
      groupName: json['group_name'] as String?,
      groupRank: (json['group_rank'] as num?)?.toInt() ?? 0,
      unitId: json['unit_id'] as String?,
      unitCode: json['unit_code'] as String?,
      unitName: json['unit_name'] as String?,
      positionId: json['position_id'] as String?,
      positionName: json['position_name'] as String?,
      avatarFileId: json['avatar_file_id'] as String?,
      canManage: (json['can_manage'] as bool?) ?? true,
      extraGroups: <GroupRef>[
        for (final Object? item in (json['extra_groups'] as List<dynamic>?) ?? const <dynamic>[])
          GroupRef.fromJson(item! as Map<String, dynamic>),
      ],
    );
  }

  final String id;
  final String username;
  final String email;

  /// The WhatsApp number in `+62…` form, or null when none is set.
  final String? phone;
  final String name;
  final String? groupId;
  final bool isActive;
  final String level;

  /// The name of the group, sent by the API with every user (null: no group).
  final String? groupName;

  /// The level in the group, 0-1000. In a group whose members see only their own group, a user sees the users
  /// of lower or equal level, so a manager sees the staff and the staff does not see the manager.
  final int groupRank;

  /// Whether the viewer may change this user (edit, deactivate, delete, history). The API says false for peers
  /// and for users above the viewer; it is true when the API does not send the field.
  final bool canManage;

  /// More groups of a person with two roles ([groupId] is the primary group). Their permissions add up.
  final List<GroupRef> extraGroups;

  /// The unit of the organisation tree (null: none) with its code and name, sent by the API with every user.
  final String? unitId;
  final String? unitCode;
  final String? unitName;

  /// The job of the user (null: none) and its name; the level [groupRank] follows it unless set by hand.
  final String? positionId;
  final String? positionName;

  /// The file id of the picture (null: none). It changes with every new picture, so it is also the cache key.
  final String? avatarFileId;

  /// The same user with another status (the list updates a row after activating or deactivating it).
  User withActive({required bool active}) {
    return User(
      id: id,
      username: username,
      email: email,
      name: name,
      groupId: groupId,
      isActive: active,
      level: level,
      groupName: groupName,
      groupRank: groupRank,
      unitId: unitId,
      unitCode: unitCode,
      unitName: unitName,
      positionId: positionId,
      positionName: positionName,
      avatarFileId: avatarFileId,
      extraGroups: extraGroups,
      canManage: canManage,
    );
  }

  /// What to show as the headline of a row.
  String get displayName => name.isEmpty ? username : name;
}

/// The filters of the user list. The text filters contain the text, ignoring case.
class UsersFilters {
  const UsersFilters({this.username = '', this.name = '', this.groupId, this.isActive});

  final String username;
  final String name;
  final String? groupId;
  final bool? isActive;

  bool get isEmpty => username.isEmpty && name.isEmpty && groupId == null && isActive == null;

  Map<String, dynamic> toQuery() {
    return <String, dynamic>{
      if (isActive != null) 'is_active': isActive.toString(),
      if (groupId != null) 'group_id': groupId,
      if (username.isNotEmpty) 'username': username,
      if (name.isNotEmpty) 'q': name,
    };
  }
}
