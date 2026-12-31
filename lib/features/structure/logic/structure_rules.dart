import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';

/// Checks of the forms of units and positions that save a round trip. The API stays the authority.

/// A unit code is digits only, 1 to 30 of them (123 is below 1, and 12345 is below 123).
final RegExp unitCodePattern = RegExp(r'^[0-9]{1,30}$');

/// The rule (a key of `rule.*`) a unit code breaks, or null when it is fine.
String? unitCodeRule(String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty) return 'required';
  return unitCodePattern.hasMatch(text) ? null : 'format';
}

/// A whole number from [min] to [max], or null when [value] is not one.
int? boundedInt(String? value, {int min = 0, int max = 1000}) {
  final number = int.tryParse((value ?? '').trim());
  if (number == null || number < min || number > max) return null;
  return number;
}

/// The text key for a failed save or delete of a unit, or null when the general text of the API code fits.
/// 409: the code is already used. 400: the new code is related by prefix to the old one or to another unit.
String? unitErrorKey(Object error) {
  if (error is! ApiException) return null;
  switch (error.code) {
    case 'conflict':
      return 'units.codeTaken';
    case 'invalid_request':
      return 'units.codeRelated';
  }
  return null;
}

/// The text key for a failed save of a position: 409 means the name is taken.
String? positionErrorKey(Object error) {
  if (error is ApiException && error.code == 'conflict') return 'positions.nameTaken';
  return null;
}
