/// A group of the signed-in tenant (GET /groups).
class Group {
  const Group({
    required this.id,
    required this.name,
    required this.description,
    this.userVisibility = Group.visibilityTenant,
    this.defaultRank = 0,
    this.canManage = true,
  });

  factory Group.fromJson(Map<String, dynamic> json) {
    return Group(
      id: json['group_id'] as String,
      name: json['name'] as String,
      description: (json['description'] as String?) ?? '',
      userVisibility: (json['user_visibility'] as String?) ?? visibilityTenant,
      defaultRank: (json['default_rank'] as num?)?.toInt() ?? 0,
      canManage: (json['can_manage'] as bool?) ?? true,
    );
  }

  final String id;
  final String name;
  final String description;

  /// What the members of the group see in the user list: [visibilityTenant] (every user of the tenant) or
  /// [visibilityGroup] (only the users of their own group) or [visibilityUnit] (their own unit and the units
  /// below it).
  final String userVisibility;

  /// The level a new member of the group starts with (0-1000). It only orders people, it is not a head count.
  final int defaultRank;

  /// Whether the viewer may change this group (the API says false for a limited user). True when not sent.
  final bool canManage;

  static const String visibilityTenant = 'tenant';
  static const String visibilityGroup = 'group';
  static const String visibilityUnit = 'unit';
}

/// One grantable endpoint (GET /rbac/endpoints).
class EndpointInfo {
  const EndpointInfo({required this.id, required this.method, required this.path});

  factory EndpointInfo.fromJson(Map<String, dynamic> json) {
    return EndpointInfo(
      id: json['endpoint_id'] as String,
      method: json['method'] as String,
      path: json['path'] as String,
    );
  }

  final String id;
  final String method;
  final String path;

  /// `GET /api/v1/users/:id`
  String get label => '$method $path';

  /// `/api/v1/users/:id` belongs to the resource `users`.
  String get resource {
    final rest = path.replaceFirst(RegExp(r'^/api/v\d+/'), '');
    final first = rest.split('/').first;
    return first.isEmpty ? '/' : first;
  }
}
