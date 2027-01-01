import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/features/groups/data/group.dart';
import 'package:go_gin_tenant_mobile/features/positions/data/position.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/user_form_mode.dart';

/// The level of the user form: where the level comes from (the group or the position), the switch to type it by hand,
/// and the level input itself.
class UserRankFields extends StatelessWidget {
  const UserRankFields({
    super.key,
    required this.mode,
    required this.editing,
    required this.controller,
    required this.groups,
    required this.groupId,
    required this.chosenPosition,
    required this.ladder,
    required this.canReadGroups,
    required this.showField,
    required this.manual,
    required this.onManualChanged,
    required this.onTouched,
    required this.helper,
    required this.error,
  });

  final UserFormMode mode;
  final bool editing;
  final TextEditingController controller;
  final List<Group> groups;
  final String? groupId;
  final Position? chosenPosition;

  /// Where each role starts, for example "Staff 10 · Head 30"; empty when no group has a level.
  final String ladder;
  final bool canReadGroups;
  final bool showField;
  final bool manual;
  final ValueChanged<bool> onManualChanged;

  /// Called when the user types in the level input, so it is no longer filled in from the group or the position.
  final VoidCallback onTouched;
  final String helper;
  final Object? error;

  bool get _levelMode => mode == UserFormMode.promote || mode == UserFormMode.demote;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (mode == UserFormMode.add && canReadGroups) ...<Widget>[
          Text(
            chosenPosition != null
                ? s.t('users.rankFromPosition', <String, Object>{'n': chosenPosition!.level})
                : (groupId == null
                    ? s.t('users.rankPickGroup')
                    : s.t('users.rankFromGroup', <String, Object>{'n': groups.where((Group g) => g.id == groupId).firstOrNull?.defaultRank ?? 0})) +
                    (ladder.isEmpty ? '' : '\n${s.t('users.rankLadder', <String, Object>{'list': ladder})}'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(s.t('users.rankManual')),
            value: manual,
            onChanged: groupId == null ? null : onManualChanged,
          ),
        ],
        if (showField)
          TextFormField(
            controller: controller,
            enabled: !_levelMode && (editing || groupId != null || !canReadGroups),
            decoration: InputDecoration(
              labelText: s.t('users.rank'),
              helperText: helper,
              helperMaxLines: 4,
            ),
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            onChanged: (String _) => onTouched(),
            forceErrorText: s.fieldError(error, 'group_rank'),
            validator: (String? value) {
              final rank = int.tryParse((value ?? '').trim());
              return rank == null || rank < 0 || rank > 1000 ? s.t('users.rankInvalid') : null;
            },
          ),
      ],
    );
  }
}
