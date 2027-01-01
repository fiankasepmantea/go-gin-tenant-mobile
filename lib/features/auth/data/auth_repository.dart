import 'package:go_gin_tenant_mobile/core/api/api_client.dart';
import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/api/parsing.dart';
import 'package:go_gin_tenant_mobile/core/api/tokens.dart';
import 'package:go_gin_tenant_mobile/features/auth/data/me.dart';

/// Login, logout and the password flows (docs/authentication.md in the backend).
class AuthRepository {
  AuthRepository(this._api, this._tokens);

  final ApiClient _api;
  final TokenStore _tokens;

  /// POST /auth/login. The tenant travels in the `X-Tenant-Code` header; after login it comes from the token.
  Future<void> login({
    required String tenantCode,
    required String username,
    required String password,
  }) async {
    final body = await _api.post(
      '/auth/login',
      authenticated: false,
      headers: <String, String>{'X-Tenant-Code': tenantCode},
      data: <String, dynamic>{'username': username, 'password': password},
    );
    final tokens = parseBody<Tokens>(() => Tokens.fromResponse(body, DateTime.now()));
    await _tokens.write(tokens);
  }

  /// POST /auth/logout is idempotent. A failure (offline) must not keep the user signed in on this device.
  Future<void> logout() async {
    final tokens = await _tokens.read();
    if (tokens != null) {
      try {
        await _api.post(
          '/auth/logout',
          authenticated: false,
          data: <String, dynamic>{'refresh_token': tokens.refreshToken},
        );
      } on ApiException {
        // The refresh token expires on the server by itself.
      }
    }
    await _tokens.clear();
  }

  /// POST /auth/password/forgot answers 202 whether or not the account exists.
  Future<void> forgotPassword({required String tenantCode, required String identifier}) async {
    await _api.post(
      '/auth/password/forgot',
      authenticated: false,
      data: <String, dynamic>{'tenant_code': tenantCode, 'identifier': identifier},
    );
  }

  /// POST /auth/password/reset with the token from the e-mail.
  Future<void> resetPassword({required String token, required String newPassword}) async {
    await _api.post(
      '/auth/password/reset',
      authenticated: false,
      data: <String, dynamic>{'token': token, 'new_password': newPassword},
    );
  }

  /// POST /auth/password/reset/check: whether the link of the e-mail can still be used. It does not use the link up.
  /// A link that was used, has expired or is unknown is a 400 (`invalid_request`) and throws an [ApiException].
  Future<void> checkResetToken(String token) async {
    await _api.post(
      '/auth/password/reset/check',
      authenticated: false,
      data: <String, dynamic>{'token': token},
    );
  }

  /// POST /auth/password/otp/request sends a one-time code by [channel] (`email` or `whatsapp`). Like the link, it
  /// answers 202 whether or not the account exists.
  Future<void> requestResetCode({required String tenantCode, required String identifier, required String channel}) async {
    await _api.post(
      '/auth/password/otp/request',
      authenticated: false,
      data: <String, dynamic>{'tenant_code': tenantCode, 'identifier': identifier, 'channel': channel},
    );
  }

  /// POST /auth/password/otp/reset sets the new password with the code. A wrong or expired code is `validation_failed`
  /// with the field `code`.
  Future<void> resetPasswordWithCode({
    required String tenantCode,
    required String identifier,
    required String code,
    required String newPassword,
  }) async {
    await _api.post(
      '/auth/password/otp/reset',
      authenticated: false,
      data: <String, dynamic>{
        'tenant_code': tenantCode,
        'identifier': identifier,
        'code': code,
        'new_password': newPassword,
      },
    );
  }

  /// POST /auth/password/change/otp sends a code to the own e-mail address or WhatsApp number.
  Future<void> requestChangeCode(String channel) async {
    await _api.post('/auth/password/change/otp', data: <String, dynamic>{'channel': channel});
  }

  /// POST /auth/password/change. The server ends every session of the user, including this one, so the stored
  /// tokens are dropped and the user signs in again. [otp] is the code of [requestChangeCode], needed when the
  /// server asks for one (a `validation_failed` on the field `code`).
  Future<void> changePassword({required String currentPassword, required String newPassword, String? otp}) async {
    await _api.post(
      '/auth/password/change',
      data: <String, dynamic>{
        'current_password': currentPassword,
        'new_password': newPassword,
        if (otp != null && otp.isNotEmpty) 'otp': otp,
      },
    );
    await _tokens.clear();
  }

  /// POST /auth/account/contact/otp sends a code to the NEW e-mail address or number, so only its owner can add it.
  Future<void> requestContactCode({required String channel, required String contact}) async {
    await _api.post('/auth/account/contact/otp', data: <String, dynamic>{'channel': channel, 'contact': contact});
  }

  /// PUT /auth/account/contact changes the e-mail address or number with the code sent to it. 409 `conflict` when
  /// another account has it.
  Future<void> changeContact({required String channel, required String contact, required String code}) async {
    await _api.put('/auth/account/contact', data: <String, dynamic>{'channel': channel, 'contact': contact, 'code': code});
  }

  /// GET /auth/me
  Future<Me> me() async {
    final body = await _api.get('/auth/me');
    return parseBody<Me>(() => Me.fromJson(asMap(body)));
  }
}
