import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/widgets/labeled_dropdown.dart';
import 'package:go_gin_tenant_mobile/features/groups/data/group.dart';
import 'package:go_gin_tenant_mobile/features/users/data/user.dart';

class UsersFiltersSheet extends StatefulWidget {
  const UsersFiltersSheet({super.key, required this.initial, required this.groups});

  final UsersFilters initial;
  final List<Group> groups;

  @override
  State<UsersFiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<UsersFiltersSheet> {
  late final TextEditingController _username;
  late final TextEditingController _name;
  String? _groupId;
  bool? _isActive;

  @override
  void initState() {
    super.initState();
    _username = TextEditingController(text: widget.initial.username);
    _name = TextEditingController(text: widget.initial.name);
    final known = widget.groups.any((Group g) => g.id == widget.initial.groupId);
    _groupId = known ? widget.initial.groupId : null;
    _isActive = widget.initial.isActive;
  }

  @override
  void dispose() {
    _username.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: s.t('users.filterName')),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _username,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(labelText: s.t('users.filterUsername')),
            ),
            // Without the list of groups (the viewer may not read them) there is nothing to filter by.
            if (widget.groups.isNotEmpty) ...<Widget>[
              const SizedBox(height: 16),
              LabeledDropdown<String?>(
                label: s.t('users.group'),
                value: _groupId,
                items: <DropdownMenuItem<String?>>[
                  DropdownMenuItem<String?>(value: null, child: Text(s.t('users.allGroups'))),
                  for (final group in widget.groups)
                    DropdownMenuItem<String?>(value: group.id, child: Text(group.name, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (String? value) => setState(() => _groupId = value),
              ),
            ],
            const SizedBox(height: 16),
            LabeledDropdown<bool?>(
              label: s.t('users.status'),
              value: _isActive,
              items: <DropdownMenuItem<bool?>>[
                DropdownMenuItem<bool?>(value: null, child: Text(s.t('users.allStatus'))),
                DropdownMenuItem<bool?>(value: true, child: Text(s.t('users.active'))),
                DropdownMenuItem<bool?>(value: false, child: Text(s.t('users.inactive'))),
              ],
              onChanged: (bool? value) => setState(() => _isActive = value),
            ),
            const SizedBox(height: 24),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(const UsersFilters()),
                    child: Text(s.t('users.filterClear')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(
                      UsersFilters(username: _username.text.trim(), name: _name.text.trim(), groupId: _groupId, isActive: _isActive),
                    ),
                    child: Text(s.t('users.filterApply')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
