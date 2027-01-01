import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/widgets/notice_banner.dart';
import 'package:go_gin_tenant_mobile/features/operator/data/operator_models.dart';
import 'package:go_gin_tenant_mobile/features/operator/logic/operator_providers.dart';

/// The contract of one tenant: amount, start and end date, grace days and a note. Saving also syncs the status of
/// the tenant on the server (see `operator.autoHelp`). Closes with true when saved, so the console reloads.
class ContractDialog extends ConsumerStatefulWidget {
  const ContractDialog({super.key, required this.tenant});

  final OperatorTenant tenant;

  @override
  ConsumerState<ContractDialog> createState() => _ContractDialogState();
}

class _ContractDialogState extends ConsumerState<ContractDialog> {
  late final TextEditingController _amount;
  late final TextEditingController _starts;
  late final TextEditingController _ends;
  late final TextEditingController _grace;
  late final TextEditingController _note;

  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    final t = widget.tenant;
    _amount = TextEditingController(text: t.amount == null ? '' : '${t.amount}');
    _starts = TextEditingController(text: t.startsOn ?? '');
    _ends = TextEditingController(text: t.endsOn ?? '');
    _grace = TextEditingController(text: '${t.graceDays}');
    _note = TextEditingController(text: t.note ?? '');
  }

  @override
  void dispose() {
    _amount.dispose();
    _starts.dispose();
    _ends.dispose();
    _grace.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick(TextEditingController controller) async {
    final now = DateTime.now();
    final current = DateTime.tryParse(controller.text);
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    final month = picked.month.toString().padLeft(2, '0');
    final day = picked.day.toString().padLeft(2, '0');
    setState(() => controller.text = '${picked.year}-$month-$day');
  }

  Future<void> _save() async {
    final repository = ref.read(operatorRepositoryProvider);
    if (_busy || repository == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await repository.setContract(
        widget.tenant.code,
        contractBody(
          amount: _amount.text,
          startsOn: _starts.text,
          endsOn: _ends.text,
          graceDays: _grace.text,
          note: _note.text,
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _busy = false;
      });
    }
  }

  Widget _dateField(AppStrings s, TextEditingController controller, String label, {String? helper}) {
    return TextField(
      controller: controller,
      readOnly: true,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 2,
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (controller.text.isNotEmpty)
              IconButton(
                tooltip: s.t('operator.clearDate'),
                icon: const Icon(Icons.clear),
                onPressed: () => setState(controller.clear),
              ),
            IconButton(
              tooltip: s.t('operator.pickDate'),
              icon: const Icon(Icons.calendar_today_outlined),
              onPressed: _busy ? null : () => _pick(controller),
            ),
          ],
        ),
      ),
      onTap: _busy ? null : () => _pick(controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final name = widget.tenant.name.isEmpty ? widget.tenant.code : widget.tenant.name;
    return AlertDialog(
      title: Text(s.t('operator.contractTitle', <String, Object>{'name': name})),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (_error != null) ...<Widget>[
              NoticeBanner(text: s.errorText(_error!), isError: true),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _amount,
              decoration: InputDecoration(labelText: s.t('operator.amount')),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),
            _dateField(s, _starts, s.t('operator.starts')),
            const SizedBox(height: 12),
            _dateField(s, _ends, s.t('operator.ends'), helper: s.t('operator.endsHelp')),
            const SizedBox(height: 12),
            TextField(
              controller: _grace,
              decoration: InputDecoration(labelText: s.t('operator.grace'), helperText: s.t('operator.graceHelp'), helperMaxLines: 2),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),
            TextField(controller: _note, decoration: InputDecoration(labelText: s.t('operator.note')), maxLines: 2),
            const SizedBox(height: 12),
            Text(s.t('operator.autoHelp'), style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(false), child: Text(s.t('form.cancel'))),
        FilledButton(onPressed: _busy ? null : _save, child: Text(s.t('form.save'))),
      ],
    );
  }
}
