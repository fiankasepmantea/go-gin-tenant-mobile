import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';

/// The answer of `POST /users/import`: `{"rows": 120, "created": 120, "dry_run": false}`. With `dry_run` nothing was
/// created: `created` is 0.
class ImportResult {
  const ImportResult({required this.rows, required this.created, required this.dryRun});

  factory ImportResult.fromJson(Map<String, dynamic> json) {
    return ImportResult(
      rows: (json['rows'] as num?)?.toInt() ?? 0,
      created: (json['created'] as num?)?.toInt() ?? 0,
      dryRun: (json['dry_run'] as bool?) ?? false,
    );
  }

  final int rows;
  final int created;
  final bool dryRun;
}

/// One problem of the file, read from a detail of the 422 answer: field `row 3 password`, rule `min`. The row is the
/// row of the spreadsheet (the header is row 1); the column is empty for a problem of the whole row or file.
class ImportProblem {
  const ImportProblem({this.row, this.column, required this.rule});

  /// Reads a detail of the API. A field that is not `row N [column]` keeps the whole text as the column.
  factory ImportProblem.fromDetail(FieldDetail detail) {
    final match = _pattern.firstMatch(detail.field.trim());
    if (match == null) {
      return ImportProblem(column: detail.field.isEmpty ? null : detail.field, rule: detail.rule);
    }
    final column = match.group(2);
    return ImportProblem(
      row: int.tryParse(match.group(1)!),
      column: column == null || column.isEmpty ? null : column,
      rule: detail.rule,
    );
  }

  static final RegExp _pattern = RegExp(r'^row (\d+)(?: (.+))?$');

  final int? row;
  final String? column;

  /// `required`, `min`, `max`, `format`, `duplicate`, `taken`, `unknown` or `outside`.
  final String rule;

  /// The problems of a failed import, in the order of the API. Empty for an error that is not about the file.
  static List<ImportProblem> fromError(Object? error) {
    if (error is! ApiException || error.code != 'validation_failed') return const <ImportProblem>[];
    return <ImportProblem>[for (final detail in error.details) ImportProblem.fromDetail(detail)];
  }
}
