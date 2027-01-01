import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/widgets/notice_banner.dart';
import 'package:go_gin_tenant_mobile/features/structure/logic/paged_controller.dart';
import 'package:go_gin_tenant_mobile/features/structure/logic/structure_rules.dart';
import 'package:go_gin_tenant_mobile/features/units/data/unit.dart';
import 'package:go_gin_tenant_mobile/features/units/logic/units_providers.dart';

/// Adds a unit, or edits [unit]. Returns true when it was saved.
Future<bool> showUnitDialog(BuildContext context, {Unit? unit}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) => UnitDialog(unit: unit),
  );
  return saved ?? false;
}

class UnitDialog extends ConsumerStatefulWidget {
  const UnitDialog({super.key, this.unit});

  final Unit? unit;

  @override
  ConsumerState<UnitDialog> createState() => _UnitDialogState();
}

class _UnitDialogState extends ConsumerState<UnitDialog> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  late final TextEditingController _code = TextEditingController(text: widget.unit?.code ?? '');
  late final TextEditingController _name = TextEditingController(text: widget.unit?.name ?? '');
  bool _submitting = false;
  Object? _error;

  bool get _editing => widget.unit != null;

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_error != null) {
      // Drop the server's field messages first (forceErrorText would make validate() fail again).
      setState(() => _error = null);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _submitting = true);
    final repository = ref.read(unitsRepositoryProvider);
    final code = _code.text.trim();
    final name = _name.text.trim();
    try {
      await ref.read(unitsControllerProvider.notifier).change(() {
        final unit = widget.unit;
        return unit == null ? repository.create(code: code, name: name) : repository.update(unit.id, code: code, name: name);
      });
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final error = _error;
    final key = error == null ? null : unitErrorKey(error);
    return AlertDialog(
      title: Text(_editing ? s.t('units.editTitle') : s.t('units.addTitle')),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (error != null) ...<Widget>[
                NoticeBanner(text: key != null ? s.t(key) : s.errorText(error), isError: true),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _code,
                decoration: InputDecoration(
                  labelText: s.t('units.code'),
                  helperText: _editing ? s.t('units.codeEditHelp') : s.t('units.codeHelp'),
                  helperMaxLines: 4,
                ),
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                maxLength: 30,
                forceErrorText: s.fieldError(error, 'code'),
                validator: (String? value) {
                  final rule = unitCodeRule(value);
                  return rule == null ? null : s.ruleText(rule);
                },
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _name,
                decoration: InputDecoration(labelText: s.t('units.name')),
                textInputAction: TextInputAction.done,
                maxLength: 150,
                forceErrorText: s.fieldError(error, 'name'),
                validator: (String? value) {
                  final text = (value ?? '').trim();
                  if (text.isEmpty) return s.ruleText('required');
                  return text.length > 150 ? s.ruleText('max') : null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
          child: Text(s.t('form.cancel')),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(s.t('form.save')),
        ),
      ],
    );
  }
}
