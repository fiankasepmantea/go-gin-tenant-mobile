import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/widgets/notice_banner.dart';
import 'package:go_gin_tenant_mobile/features/positions/data/position.dart';
import 'package:go_gin_tenant_mobile/features/positions/logic/positions_providers.dart';
import 'package:go_gin_tenant_mobile/features/structure/logic/paged_controller.dart';
import 'package:go_gin_tenant_mobile/features/structure/logic/structure_rules.dart';

/// Adds a position, or edits [position]. Returns true when it was saved.
Future<bool> showPositionDialog(BuildContext context, {Position? position}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) => PositionDialog(position: position),
  );
  return saved ?? false;
}

class PositionDialog extends ConsumerStatefulWidget {
  const PositionDialog({super.key, this.position});

  final Position? position;

  @override
  ConsumerState<PositionDialog> createState() => _PositionDialogState();
}

class _PositionDialogState extends ConsumerState<PositionDialog> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(text: widget.position?.name ?? '');
  late final TextEditingController _level = TextEditingController(text: '${widget.position?.level ?? 0}');
  late final TextEditingController _description = TextEditingController(text: widget.position?.description ?? '');
  late final TextEditingController _max = TextEditingController(text: '${widget.position?.maxPerUnit ?? 0}');
  bool _submitting = false;
  Object? _error;

  bool get _editing => widget.position != null;

  @override
  void dispose() {
    _name.dispose();
    _level.dispose();
    _description.dispose();
    _max.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_error != null) {
      setState(() => _error = null);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _submitting = true);
    final repository = ref.read(positionsRepositoryProvider);
    final name = _name.text.trim();
    final level = boundedInt(_level.text) ?? 0;
    final description = _description.text.trim();
    final most = boundedInt(_max.text) ?? 0;
    try {
      await ref.read(positionsControllerProvider.notifier).change(() {
        final position = widget.position;
        return position == null
            ? repository.create(name: name, level: level, description: description, maxPerUnit: most)
            : repository.update(position.id, name: name, level: level, description: description, maxPerUnit: most);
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
    final t = context.s;
    final error = _error;
    final key = error == null ? null : positionErrorKey(error);
    return AlertDialog(
      title: Text(_editing ? t.t('positions.editTitle') : t.t('positions.addTitle')),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (error != null) ...<Widget>[
                NoticeBanner(text: key != null ? t.t(key) : t.errorText(error), isError: true),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _name,
                decoration: InputDecoration(labelText: t.t('positions.name')),
                textInputAction: TextInputAction.next,
                maxLength: 100,
                forceErrorText: t.fieldError(error, 'name'),
                validator: (String? value) {
                  final text = (value ?? '').trim();
                  if (text.isEmpty) return t.ruleText('required');
                  return text.length > 100 ? t.ruleText('max') : null;
                },
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _level,
                decoration: InputDecoration(
                  labelText: t.t('positions.level'),
                  helperText: t.t('positions.levelHelp'),
                  helperMaxLines: 3,
                ),
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                forceErrorText: t.fieldError(error, 'level'),
                validator: (String? value) => boundedInt(value) == null ? t.t('users.rankInvalid') : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _max,
                decoration: InputDecoration(
                  labelText: t.t('positions.maxPerUnit'),
                  helperText: t.t('positions.maxPerUnitHelp'),
                  helperMaxLines: 4,
                ),
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                forceErrorText: t.fieldError(error, 'max_per_unit'),
                validator: (String? value) => boundedInt(value) == null ? t.t('users.rankInvalid') : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _description,
                decoration: InputDecoration(labelText: t.t('positions.description')),
                minLines: 2,
                maxLines: 4,
                maxLength: 300,
                forceErrorText: t.fieldError(error, 'description'),
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
          child: Text(t.t('form.cancel')),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(t.t('form.save')),
        ),
      ],
    );
  }
}
