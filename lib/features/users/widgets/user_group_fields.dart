import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/widgets/labeled_dropdown.dart';
import 'package:go_gin_tenant_mobile/features/groups/data/group.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/user_form_mode.dart';
import 'package:go_gin_tenant_mobile/features/users/widgets/picker_items.dart';

/// The group picker of the user form, and the optional extra groups (more groups mean more permissions: only the
/// users who decide permissions get that switch).
class UserGroupFields extends StatelessWidget {
  const UserGroupFields({
    super.key,
    required this.mode,
    required this.groups,
    required this.groupChoices,
    required this.groupId,
    required this.canReadGroups,
    required this.canExtra,
    required this.extraOn,
    required this.extraGroupIds,
    required this.onGroupChanged,
    required this.onExtraToggled,
    required this.onExtraSelected,
  });

  final UserFormMode mode;
  final List<Group> groups;

  /// The groups the signed-in user may hand out.
  final List<Group> groupChoices;
  final String? groupId;
  final bool canReadGroups;
  final bool canExtra;
  final bool extraOn;
  final Set<String> extraGroupIds;
  final ValueChanged<String?> onGroupChanged;
  final ValueChanged<bool> onExtraToggled;
  final void Function(String groupId, bool selected) onExtraSelected;

  bool get _profileFields => mode == UserFormMode.add || mode == UserFormMode.edit;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final selectable = groups.any((Group g) => g.id == groupId) ? groupId : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Without permission to read groups there is no list to choose from; the group the user already
        // has stays as it is (it is sent back unchanged).
        if (canReadGroups && mode != UserFormMode.edit) ...<Widget>[
          const SizedBox(height: 16),
          LabeledDropdown<String?>(
            label: s.t('users.group'),
            value: selectable,
            hint: mode == UserFormMode.transfer ? null : s.t('users.chooseGroup'),
            items: pickerItems(
              <PickerChoice>[for (final group in groupChoices) PickerChoice(group.id, group.name)],
              <PickerChoice>[for (final group in groups) PickerChoice(group.id, group.name)],
              groupId,
              // A transfer may still remove the group; a new user must have one.
              noneText: mode == UserFormMode.transfer ? s.t('users.noGroup') : null,
            ),
            onChanged: onGroupChanged,
          ),
        ],
        if (canExtra && canReadGroups && groups.length > 1 && _profileFields) ...<Widget>[
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(s.t('users.extraGroups')),
            subtitle: Text(s.t('users.extraGroupsHelp')),
            value: extraOn,
            onChanged: onExtraToggled,
          ),
          if (extraOn)
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: <Widget>[
                for (final group in groups)
                  if (group.id != groupId)
                    FilterChip(
                      label: Text(group.name),
                      selected: extraGroupIds.contains(group.id),
                      onSelected: (bool on) => onExtraSelected(group.id, on),
                    ),
              ],
            ),
        ],
      ],
    );
  }
}
