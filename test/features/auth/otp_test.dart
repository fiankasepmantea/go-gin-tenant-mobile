import 'dart:ui' show Locale;

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:go_gin_tenant_mobile/core/api/api_client.dart';
import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/api/tokens.dart';
import 'package:go_gin_tenant_mobile/core/config/app_config.dart';
import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/features/auth/data/auth_repository.dart';
import 'package:go_gin_tenant_mobile/features/auth/logic/otp_errors.dart';
import '../../support/fake_adapter.dart';
import '../../support/memory_token_store.dart';

final DateTime _now = DateTime.utc(2026, 1, 1, 12);

({AuthRepository repo, FakeAdapter adapter, MemoryTokenStore store}) _setup(ResponseBody Function(RequestOptions o) handler) {
  final adapter = FakeAdapter(handler);
  const config = AppConfig(apiBaseUrl: 'http://test');
  final dio = Dio(BaseOptions(baseUrl: config.apiUrl))..httpClientAdapter = adapter;
  final store = MemoryTokenStore(
    Tokens(accessToken: 'a', refreshToken: 'r', accessExpiresAt: _now.add(const Duration(minutes: 15))),
  );
  final client = ApiClient(
    config: config,
    tokenStore: store,
    onSessionExpired: () {},
    dio: dio,
    refreshDio: dio,
    clock: () => _now,
  );
  return (repo: AuthRepository(client, store), adapter: adapter, store: store);
}

ResponseBody _accepted(RequestOptions o) => jsonResponse(202, <String, Object?>{'success': true, 'code': 'accepted'});

ApiException _fieldError(String field) => ApiException(
      status: 422,
      code: 'validation_failed',
      message: 'invalid',
      details: <FieldDetail>[FieldDetail(field, 'invalid')],
    );

void main() {
  group('AuthRepository reset link check', () {
    test('asks the API whether the link can still be used, without a session', () async {
      final s = _setup((RequestOptions o) => jsonResponse(204, null));
      await s.repo.checkResetToken('tenant.token');
      final r = s.adapter.requests.single;
      expect(r.path, '/auth/password/reset/check');
      expect(r.data, <String, dynamic>{'token': 'tenant.token'});
      expect(r.headers.containsKey('Authorization'), isFalse);
    });

    test('a used or expired link is a 400 invalid_request', () async {
      final s = _setup((RequestOptions o) => jsonResponse(400, <String, Object?>{'success': false, 'code': 'invalid_request', 'message': 'invalid'}));
      await expectLater(
        s.repo.checkResetToken('used.token'),
        throwsA(isA<ApiException>().having((ApiException e) => e.code, 'code', 'invalid_request')),
      );
    });
  });

  group('AuthRepository one-time codes', () {
    test('asks for a reset code without a token', () async {
      final s = _setup(_accepted);
      await s.repo.requestResetCode(tenantCode: 'demo', identifier: 'admin', channel: 'whatsapp');
      final r = s.adapter.requests.single;
      expect(r.path, '/auth/password/otp/request');
      expect(r.data, <String, dynamic>{'tenant_code': 'demo', 'identifier': 'admin', 'channel': 'whatsapp'});
      expect(r.headers.containsKey('Authorization'), isFalse);
    });

    test('resets the password with the code', () async {
      final s = _setup(_accepted);
      await s.repo.resetPasswordWithCode(tenantCode: 'demo', identifier: 'admin', code: '123456', newPassword: 'a-long-password');
      final r = s.adapter.requests.single;
      expect(r.path, '/auth/password/otp/reset');
      expect((r.data as Map<String, dynamic>)['code'], '123456');
      expect((r.data as Map<String, dynamic>)['new_password'], 'a-long-password');
    });

    test('a password change sends the code only when there is one', () async {
      final s = _setup(_accepted);
      await s.repo.changePassword(currentPassword: 'old', newPassword: 'new-long-password');
      expect((s.adapter.requests.last.data as Map<String, dynamic>).containsKey('otp'), isFalse);
      final s2 = _setup(_accepted);
      await s2.repo.changePassword(currentPassword: 'old', newPassword: 'new-long-password', otp: '654321');
      expect((s2.adapter.requests.last.data as Map<String, dynamic>)['otp'], '654321');
      expect(await s2.store.read(), isNull);
    });

    test('asks for the change code and for the contact code with the channel', () async {
      final s = _setup(_accepted);
      await s.repo.requestChangeCode('email');
      await s.repo.requestContactCode(channel: 'whatsapp', contact: '0812');
      expect(s.adapter.requests[0].path, '/auth/password/change/otp');
      expect(s.adapter.requests[1].path, '/auth/account/contact/otp');
      expect(s.adapter.requests[1].data, <String, dynamic>{'channel': 'whatsapp', 'contact': '0812'});
    });

    test('changes the contact with PUT', () async {
      final s = _setup((RequestOptions o) => jsonResponse(200, <String, Object?>{'success': true, 'code': 'ok'}));
      await s.repo.changeContact(channel: 'email', contact: 'a@b.co', code: '111111');
      final r = s.adapter.requests.single;
      expect(r.method, 'PUT');
      expect(r.path, '/auth/account/contact');
    });
  });

  group('otpErrorText', () {
    final s = AppStrings(const Locale('en'));

    test('names what went wrong by the field of the answer', () {
      expect(otpErrorText(s, _fieldError('code')), s.t('otp.invalid'));
      expect(otpErrorText(s, _fieldError('channel')), s.t('otp.noDestination'));
      expect(otpErrorText(s, _fieldError('contact')), s.t('contact.invalid'));
    });

    test('a number or address of someone else is a conflict', () {
      const error = ApiException(status: 409, code: 'conflict', message: 'taken');
      expect(otpErrorText(s, error), s.t('contact.taken'));
    });

    test('hasFieldError looks only at the named field', () {
      expect(hasFieldError(_fieldError('code'), 'code'), isTrue);
      expect(hasFieldError(_fieldError('code'), 'channel'), isFalse);
      expect(hasFieldError(null, 'code'), isFalse);
    });
  });
}
