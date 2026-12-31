import 'dart:typed_data';

import 'package:dio/dio.dart' show FormData, MultipartFile;

import 'package:go_gin_tenant_mobile/core/api/api_client.dart';
import 'package:go_gin_tenant_mobile/core/api/parsing.dart';
import 'package:go_gin_tenant_mobile/features/tenant/data/tenant_info.dart';

/// docs/branding.md in the backend: the name and the logo of a tenant.
class TenantRepository {
  TenantRepository(this._api);

  final ApiClient _api;

  /// GET /tenant: the own tenant. Needs the permission of the administrator (403 otherwise).
  Future<TenantInfo> info() async {
    final body = await _api.get('/tenant');
    return parseBody<TenantInfo>(() => TenantInfo.fromJson(asMap(envelopeData(body))));
  }

  /// GET /public/tenants/:code/logo: the logo of a tenant, readable without signing in. Empty when there is none.
  Future<Uint8List> logo(String code) => _api.getBytes('/public/tenants/${Uri.encodeComponent(code)}/logo');

  /// PUT /tenant/logo: an image of at most 2 MiB. The old logo goes.
  Future<TenantInfo> setLogo(Uint8List bytes, {String filename = 'logo.jpg'}) async {
    final body = await _api.put(
      '/tenant/logo',
      data: FormData.fromMap(<String, dynamic>{'file': MultipartFile.fromBytes(bytes, filename: filename)}),
    );
    return parseBody<TenantInfo>(() => TenantInfo.fromJson(asMap(envelopeData(body))));
  }

  Future<TenantInfo> removeLogo() async {
    final body = await _api.delete('/tenant/logo');
    return parseBody<TenantInfo>(() => TenantInfo.fromJson(asMap(envelopeData(body))));
  }
}
