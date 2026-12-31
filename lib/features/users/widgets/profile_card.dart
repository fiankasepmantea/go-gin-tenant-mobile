import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/features/users/data/user.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/users_providers.dart';
import 'package:go_gin_tenant_mobile/features/users/widgets/user_avatar.dart';

/// "Group · Unit · Level 30" of a user, whatever is known.
String profileSummary(AppStrings s, User user) {
  return <String>[
    if (user.groupName != null && user.groupName!.isNotEmpty) user.groupName!,
    if (user.unitName != null && user.unitName!.isNotEmpty) user.unitName!,
    if (user.groupRank > 0) '${s.t('users.rankShort')} ${user.groupRank}',
  ].join('  ·  ');
}

/// Who is signed in: the picture, the name and where the person is in the organisation. Shown at the top of the
/// account screen; [compact] is the one-line version above the user list. Nothing is shown while the profile is
/// loading or when it cannot be read.
class ProfileCard extends ConsumerWidget {
  const ProfileCard({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final user = ref.watch(profileProvider).valueOrNull;
    if (user == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final summary = profileSummary(s, user);
    final avatar = UserAvatar(userId: user.id, name: user.displayName, fileId: user.avatarFileId, radius: compact ? 20 : 36);
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          user.displayName,
          style: compact ? theme.textTheme.titleSmall : theme.textTheme.titleLarge,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (!compact) Text(user.username, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline)),
        if (summary.isNotEmpty)
          Text(summary, style: theme.textTheme.bodySmall, maxLines: compact ? 1 : 3, overflow: TextOverflow.ellipsis),
      ],
    );
    final row = Row(
      children: <Widget>[avatar, SizedBox(width: compact ? 12 : 16), Expanded(child: texts)],
    );
    if (compact) {
      return Semantics(
        label: s.t('profile.signedInAs', <String, Object>{'name': user.displayName}),
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 8), child: row),
      );
    }
    return Card(child: Padding(padding: const EdgeInsets.all(16), child: row));
  }
}
