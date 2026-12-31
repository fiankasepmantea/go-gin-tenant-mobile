import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/media/avatar_picker.dart';
import 'package:go_gin_tenant_mobile/features/users/widgets/user_avatar.dart';

/// The picture of the user with the buttons to choose or remove it.
class UserPictureRow extends StatelessWidget {
  const UserPictureRow({
    super.key,
    required this.userId,
    required this.name,
    required this.fileId,
    required this.picked,
    required this.busy,
    required this.onChoose,
    required this.onRemove,
  });

  final String userId;
  final String name;
  final String? fileId;
  final PickedImage? picked;
  final bool busy;
  final VoidCallback onChoose;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final chosen = picked;
    final has = chosen != null || (fileId != null && fileId!.isNotEmpty);
    return Row(
      children: <Widget>[
        if (chosen != null)
          CircleAvatar(radius: 36, backgroundImage: MemoryImage(chosen.bytes))
        else
          UserAvatar(userId: userId, name: name, fileId: fileId, radius: 36),
        const SizedBox(width: 16),
        Expanded(
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: busy ? null : onChoose,
                icon: busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.photo_outlined),
                label: Text(has ? s.t('avatar.change') : s.t('avatar.choose')),
              ),
              if (onRemove != null)
                TextButton(onPressed: busy ? null : onRemove, child: Text(s.t('avatar.remove'))),
            ],
          ),
        ),
      ],
    );
  }
}
