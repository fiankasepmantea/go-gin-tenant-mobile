/// What the operator should see first about a tenant (same order as the web console).
enum OperatorState { suspended, overdue, grace, soon, ok, open }

/// A tenant with its contract, as the operator API sends it (GET /operator/tenants).
class OperatorTenant {
  const OperatorTenant({
    required this.code,
    required this.name,
    required this.status,
    this.amount,
    this.startsOn,
    this.endsOn,
    this.graceDays = 0,
    this.note,
    this.daysLeft,
    this.inGrace = false,
    this.overdue = false,
    this.suspendedReason,
  });

  factory OperatorTenant.fromJson(Map<String, dynamic> json) {
    return OperatorTenant(
      code: json['code'] as String,
      name: (json['name'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'active',
      amount: (json['contract_amount'] as num?)?.toInt(),
      startsOn: _date(json['contract_starts_on']),
      endsOn: _date(json['contract_ends_on']),
      graceDays: (json['grace_days'] as num?)?.toInt() ?? 0,
      note: json['contract_note'] as String?,
      daysLeft: (json['days_left'] as num?)?.toInt(),
      inGrace: (json['in_grace'] as bool?) ?? false,
      overdue: (json['overdue'] as bool?) ?? false,
      suspendedReason: json['suspended_reason'] as String?,
    );
  }

  final String code;
  final String name;

  /// `active` or `suspended`.
  final String status;
  final int? amount;

  /// `YYYY-MM-DD` or null.
  final String? startsOn;
  final String? endsOn;
  final int graceDays;
  final String? note;
  final int? daysLeft;
  final bool inGrace;
  final bool overdue;
  final String? suspendedReason;

  bool get isSuspended => status == 'suspended';

  /// The state to show first. "soon" is a contract that ends within 30 days.
  OperatorState get state {
    if (isSuspended) return OperatorState.suspended;
    if (overdue) return OperatorState.overdue;
    if (inGrace) return OperatorState.grace;
    final left = daysLeft;
    if (left == null) return OperatorState.open;
    return left <= 30 ? OperatorState.soon : OperatorState.ok;
  }

  /// Needs the operator's attention: suspended, overdue, in grace or ending soon.
  bool get needsAttention {
    final s = state;
    return s == OperatorState.suspended || s == OperatorState.overdue || s == OperatorState.grace || s == OperatorState.soon;
  }

  static String? _date(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return value.length >= 10 ? value.substring(0, 10) : value;
  }
}

/// `1000000` -> `1.000.000` (Indonesian grouping, no currency sign).
String formatAmount(int value) {
  final digits = value.abs().toString();
  final out = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write('.');
    out.write(digits[i]);
  }
  return out.toString();
}

/// The text of the contract form turned into the body of PUT /operator/tenants/:code/contract. An amount left empty is
/// left out (the stored amount is kept); an empty date clears the date.
Map<String, dynamic> contractBody({
  required String amount,
  required String startsOn,
  required String endsOn,
  required String graceDays,
  required String note,
}) {
  final trimmed = amount.trim();
  return <String, dynamic>{
    if (trimmed.isNotEmpty) 'amount': int.tryParse(trimmed) ?? 0,
    'starts_on': startsOn,
    'ends_on': endsOn,
    'grace_days': int.tryParse(graceDays.trim()) ?? 0,
    'note': note.trim(),
  };
}
