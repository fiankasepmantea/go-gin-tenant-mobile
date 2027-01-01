import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/media/sheet_picker.dart';
import 'package:go_gin_tenant_mobile/core/widgets/notice_banner.dart';
import 'package:go_gin_tenant_mobile/features/users/data/import_result.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/users_controller.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/users_providers.dart';

/// The largest file the API accepts (5 MiB): a bigger one is refused here without sending it.
const int maxImportBytes = 5 * 1024 * 1024;

/// Creates many users from an Excel file: choose the file, check it, import it. The file is all or nothing, so a file
/// with problems creates nobody and the screen lists every problem with its row.
class ImportUsersScreen extends ConsumerStatefulWidget {
  const ImportUsersScreen({super.key});

  @override
  ConsumerState<ImportUsersScreen> createState() => _ImportUsersScreenState();
}

class _ImportUsersScreenState extends ConsumerState<ImportUsersScreen> {
  PickedSheet? _file;
  ImportResult? _result;
  Object? _error;
  bool _busy = false;

  Future<void> _choose() async {
    final picked = await ref.read(spreadsheetPickerProvider)();
    if (picked == null || !mounted) return;
    setState(() {
      _file = picked;
      _result = null;
      _error = null;
    });
  }

  Future<void> _send({required bool dryRun}) async {
    final file = _file;
    if (file == null || _busy) return;
    if (file.bytes.length > maxImportBytes) {
      setState(() {
        _result = null;
        _error = const ApiException(status: 413, code: 'payload_too_large', message: 'The file is too large.');
      });
      return;
    }
    setState(() {
      _busy = true;
      _result = null;
      _error = null;
    });
    try {
      final result = await ref.read(usersRepositoryProvider).importUsers(file.bytes, file.name, dryRun: dryRun);
      if (!mounted) return;
      setState(() => _result = result);
      if (!dryRun) {
        await ref.read(usersControllerProvider.notifier).refresh(silent: true);
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final file = _file;
    final result = _result;
    final error = _error;
    final problems = ImportProblem.fromError(error);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('import.title'))),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(s.t('import.help')),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _choose,
                    icon: const Icon(Icons.upload_file),
                    label: Text(file == null ? s.t('import.choose') : s.t('import.chooseOther')),
                  ),
                  if (file != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      s.t('import.chosen', <String, Object>{'name': file.name, 'kb': (file.bytes.length / 1024).ceil()}),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.tonal(
                      onPressed: _busy ? null : () => _send(dryRun: true),
                      child: Text(s.t('import.check')),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: _busy ? null : () => _send(dryRun: false),
                      child: _busy
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(s.t('import.run')),
                    ),
                  ],
                  if (result != null) ...<Widget>[
                    const SizedBox(height: 16),
                    NoticeBanner(
                      text: result.dryRun
                          ? s.t('import.checked', <String, Object>{'rows': result.rows})
                          : s.t('import.done', <String, Object>{'created': result.created, 'rows': result.rows}),
                    ),
                  ],
                  if (error != null) ...<Widget>[
                    const SizedBox(height: 16),
                    NoticeBanner(
                      text: problems.isEmpty
                          ? s.errorText(error)
                          : s.t('import.problems', <String, Object>{'n': problems.length}),
                      isError: true,
                    ),
                    for (final problem in problems) _ProblemTile(problem: problem),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProblemTile extends StatelessWidget {
  const _ProblemTile({required this.problem});

  final ImportProblem problem;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final where = <String>[
      if (problem.row != null) s.t('import.row', <String, Object>{'n': problem.row!}),
      if (problem.column != null) problem.column!,
    ].join(' · ');
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.error_outline, size: 20),
      title: Text(s.ruleText(problem.rule)),
      subtitle: where.isEmpty ? null : Text(where),
    );
  }
}
