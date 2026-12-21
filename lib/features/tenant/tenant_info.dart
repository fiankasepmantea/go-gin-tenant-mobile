/// The own tenant (GET /tenant, backend docs/branding.md): who it is and whether it has a logo.
class TenantInfo {
  const TenantInfo({required this.code, required this.name, required this.hasLogo});

  factory TenantInfo.fromJson(Map<String, dynamic> json) => TenantInfo(
        code: (json['code'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        hasLogo: json['has_logo'] == true,
      );

  final String code;
  final String name;
  final bool hasLogo;
}
