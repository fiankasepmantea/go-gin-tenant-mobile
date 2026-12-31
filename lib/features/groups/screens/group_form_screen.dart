import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/validation/validators.dart';
import 'package:go_gin_tenant_mobile/core/widgets/empty_view.dart';
import 'package:go_gin_tenant_mobile/core/widgets/error_view.dart';
import 'package:go_gin_tenant_mobile/core/widgets/feedback.dart';
import 'package:go_gin_tenant_mobile/core/widgets/labeled_dropdown.dart';
import 'package:go_gin_tenant_mobile/core/widgets/notice_banner.dart';
import 'package:go_gin_tenant_mobile/features/groups/data/group.dart';
import 'package:go_gin_tenant_mobile/features/groups/logic/groups_providers.dart';

/// Creates a group, or edits one when [groupId] is given.
class GroupFormScreen extends ConsumerStatefulWidget {
  const GroupFormScreen({super.key, this.groupId});

  final String? groupId;

  @override
  ConsumerState<GroupFormScreen> createState() => _GroupFormScreenState();
}

class _GroupFormScreenState extends ConsumerState<GroupFormScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _description = TextEditingController();
  final TextEditingController _defaultRank = TextEditingController();

  bool get _editing => widget.groupId != null;

  String _visibility = Group.visibilityTenant;
  bool _filled = false;
  bool _submitting = false;
  Object? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _defaultRank.dispose();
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
    final repository = ref.read(groupsRepositoryProvider);
    try {
      if (_editing) {
        await repository.update(
          widget.groupId!,
          name: _name.text.trim(),
          description: _description.text.trim(),
          userVisibility: _visibility,
          defaultRank: int.tryParse(_defaultRank.text.trim()) ?? 0,
        );
      } else {
        await repository.create(
          name: _name.text.trim(),
          description: _description.text.trim(),
          userVisibility: _visibility,
          defaultRank: int.tryParse(_defaultRank.text.trim()) ?? 0,
        );
      }
      ref.invalidate(groupsProvider);
      if (!mounted) return;
      showMessage(context, context.s.t('form.saved'));
      context.pop();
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
    final title = _editing ? s.t('groups.editTitle') : s.t('groups.addTitle');

    if (_editing && !_filled) {
      final groups = ref.watch(groupsProvider);
      return groups.when(
        loading: () => Scaffold(appBar: AppBar(title: Text(title)), body: const Center(child: CircularProgressIndicator())),
        error: (Object error, StackTrace stack) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: ErrorView(error: error, onRetry: () => ref.invalidate(groupsProvider)),
        ),
        data: (List<Group> items) {
          Group? found;
          for (final group in items) {
            if (group.id == widget.groupId) found = group;
          }
          if (found == null) {
            return Scaffold(
              appBar: AppBar(title: Text(title)),
              body: EmptyView(message: s.t('error.not_found'), icon: Icons.group_off_outlined),
            );
          }
          // Fill the fields once; later rebuilds keep what the user typed.
          _name.text = found.name;
          _description.text = found.description;
          _visibility = found.userVisibility;
          _defaultRank.text = '${found.defaultRank}';
          _filled = true;
          return _buildForm(context, title);
        },
      );
    }
    return _buildForm(context, title);
  }

  Widget _buildForm(BuildContext context, String title) {
    final s = context.s;
    final v = Validators(s);
    final ladderGroups = (ref.watch(groupsProvider).valueOrNull ?? const <Group>[])
        .where((Group g) => g.defaultRank > 0 && g.id != widget.groupId)
        .toList()
      ..sort((Group a, Group b) => b.defaultRank.compareTo(a.defaultRank));
    final ladder = ladderGroups.map((Group g) => '${g.name} ${g.defaultRank}').join(' · ');

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (_error != null) ...<Widget>[
                      NoticeBanner(text: s.errorText(_error!), isError: true),
                      const SizedBox(height: 16),
                    ],
                    TextFormField(
                      controller: _name,
                      decoration: InputDecoration(labelText: s.t('groups.name')),
                      textInputAction: TextInputAction.next,
                      forceErrorText: s.fieldError(_error, 'name'),
                      validator: v.name,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _description,
                      decoration: InputDecoration(labelText: s.t('groups.description')),
                      minLines: 2,
                      maxLines: 4,
                      maxLength: 500,
                      forceErrorText: s.fieldError(_error, 'description'),
                    ),
                    const SizedBox(height: 8),
                    LabeledDropdown<String>(
                      label: s.t('groups.visibility'),
                      value: _visibility,
                      items: <DropdownMenuItem<String>>[
                        DropdownMenuItem<String>(
                          value: Group.visibilityTenant,
                          child: Text(s.t('groups.visibilityTenant'), overflow: TextOverflow.ellipsis),
                        ),
                        DropdownMenuItem<String>(
                          value: Group.visibilityGroup,
                          child: Text(s.t('groups.visibilityGroup'), overflow: TextOverflow.ellipsis),
                        ),
                        DropdownMenuItem<String>(
                          value: Group.visibilityUnit,
                          child: Text(s.t('groups.visibilityUnit'), overflow: TextOverflow.ellipsis),
                        ),
                      ],
                      onChanged: (String? value) => setState(() => _visibility = value ?? Group.visibilityTenant),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 4),
                      child: Text(
                        s.t(switch (_visibility) {
          Group.visibilityGroup => 'groups.visibilityGroupHelp',
          Group.visibilityUnit => 'groups.visibilityUnitHelp',
          _ => 'groups.visibilityTenantHelp',
        }),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _defaultRank,
                      decoration: InputDecoration(
                        labelText: s.t('groups.defaultRank'),
                        helperText: s.t('groups.defaultRankHelp') +
                            (ladder.isEmpty ? '' : '\n${s.t('groups.levelLadder', <String, Object>{'list': ladder})}'),
                        helperMaxLines: 8,
                      ),
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      forceErrorText: s.fieldError(_error, 'default_rank'),
                      validator: (String? value) {
                        final rank = int.tryParse((value ?? '').trim());
                        return rank == null || rank < 0 || rank > 1000 ? s.t('users.rankInvalid') : null;
                      },
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _submitting ? null : _submit,
                      child: _submitting
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(s.t('form.save')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
