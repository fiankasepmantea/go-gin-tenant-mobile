import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';

/// Whether the API reported a problem with [field] (a `validation_failed` answer).
bool hasFieldError(Object? error, String field) {
  return error is ApiException && error.details.any((FieldDetail d) => d.field == field);
}

/// The text for a failed one-time code step. The API names the field: `code` is a wrong or expired code, `channel` is
/// an account without an address or number for that channel, `contact` is an address or number that is not valid.
String otpErrorText(AppStrings s, Object error) {
  if (hasFieldError(error, 'code')) return s.t('otp.invalid');
  if (hasFieldError(error, 'channel')) return s.t('otp.noDestination');
  if (hasFieldError(error, 'contact')) return s.t('contact.invalid');
  if (error is ApiException && error.code == 'conflict') return s.t('contact.taken');
  return s.errorText(error);
}
