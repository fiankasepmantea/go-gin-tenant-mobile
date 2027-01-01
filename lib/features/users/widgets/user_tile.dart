import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/features/users/data/user.dart';
import 'package:go_gin_tenant_mobile/features/users/widgets/user_avatar.dart';

class UserTile extends StatelessWidget {
  const UserTile({
    super.key,
    required this.user,
    required this.groupName,
    required this.isMe,
    required this.canEdit,
    required this.canTransfer,
    required this.canPromote,
    required this.canDemote,
    required this.canHistory,
    required this.canToggle,
    required this.canDelete,
    required this.onEdit,
    required this.onTransfer,
    required this.onPromote,
    required this.onDemote,
    required this.onHistory,
    required this.onToggleActive,
    required this.onDelete,
  });

  final User user;
  final String? groupName;
  final bool isMe;
  final bool canEdit;
  final bool canTransfer;
  final bool canPromote;
  final bool canDemote;
  final bool canHistory;
  final bool canToggle;
  final bool canDelete;
  final VoidCallback onEdit;
  final VoidCallback onTransfer;
  final VoidCallback onPromote;
  final VoidCallback onDemote;
  final VoidCallback onHistory;
  final VoidCallback onToggleActive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    // A user with a group whose name is not known (the viewer may not read groups) shows no group at all: saying
    // "No group" there would be wrong.
    final groupLabel = user.groupId == null ? s.t('users.noGroup') : (user.groupName ?? groupName);
    final subtitle = <String>[
      user.username,
      if (groupLabel != null) groupLabel,
      for (final extra in user.extraGroups) '+ ${extra.name}',
      if (user.positionName != null) user.positionName!,
      if (user.groupRank > 0) '${s.t('users.rankShort')} ${user.groupRank}',
      if (user.unitName != null) user.unitName!,
      if (!user.isActive) s.t('users.inactive'),
      if (!user.canManage) s.t('users.viewOnly'),
    ].join('  ·  ');
    final hasActions = canEdit || canTransfer || canPromote || canDemote || canHistory || (!isMe && (canToggle || canDelete));
    return ListTile(
      onTap: canEdit ? onEdit : null,
      leading: UserAvatar(userId: user.id, name: user.displayName, fileId: user.avatarFileId, active: user.isActive),
      title: Text(isMe ? '${user.displayName} (${s.t('users.you')})' : user.displayName),
      subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: !hasActions
          ? null
          : PopupMenuButton<String>(
        tooltip: s.t('users.actions'),
        onSelected: (String value) {
          switch (value) {
            case 'edit':
              onEdit();
            case 'transfer':
              onTransfer();
            case 'promote':
              onPromote();
            case 'demote':
              onDemote();
            case 'history':
              onHistory();
            case 'toggle':
              onToggleActive();
            case 'delete':
              onDelete();
          }
        },
        itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
          if (canEdit) PopupMenuItem<String>(value: 'edit', child: Text(s.t('users.edit'))),
          // The changes of the structure are kept apart from editing, so the history tells what happened. Nobody
          // moves or promotes themselves.
          if (!isMe && canTransfer) PopupMenuItem<String>(value: 'transfer', child: Text(s.t('users.transfer'))),
          if (!isMe && canPromote) PopupMenuItem<String>(value: 'promote', child: Text(s.t('users.promote'))),
          if (!isMe && canDemote) PopupMenuItem<String>(value: 'demote', child: Text(s.t('users.demote'))),
          if (canHistory) PopupMenuItem<String>(value: 'history', child: Text(s.t('users.history'))),
          // A user cannot deactivate or delete their own account (the API answers 403).
          if (!isMe && canToggle)
            PopupMenuItem<String>(
              value: 'toggle',
              child: Text(user.isActive ? s.t('users.deactivate') : s.t('users.activate')),
            ),
          if (!isMe && canDelete) PopupMenuItem<String>(value: 'delete', child: Text(s.t('users.delete'))),
        ],
      ),
    );
  }
}
