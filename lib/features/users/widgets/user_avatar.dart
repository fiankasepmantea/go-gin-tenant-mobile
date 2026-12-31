import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/features/users/logic/users_providers.dart';

/// The picture of a user, or the first letter of the name when there is none (or it cannot be loaded).
/// Decorative: the name is always written next to it.
class UserAvatar extends ConsumerWidget {
  const UserAvatar({
    super.key,
    required this.userId,
    required this.name,
    this.fileId,
    this.radius = 20,
    this.active = true,
  });

  final String userId;
  final String name;
  final String? fileId;
  final double radius;
  final bool active;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final id = fileId;
    final bytes = (id == null || id.isEmpty) ? null : ref.watch(avatarBytesProvider(AvatarKey(userId, id))).valueOrNull;
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? '?' : String.fromCharCodes(trimmed.runes.take(1)).toUpperCase();
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: radius,
        backgroundColor: active ? scheme.primaryContainer : scheme.surfaceContainerHighest,
        foregroundColor: active ? scheme.onPrimaryContainer : scheme.outline,
        backgroundImage: bytes == null ? null : MemoryImage(bytes),
        child: bytes == null ? Text(initial, style: TextStyle(fontSize: radius * 0.8)) : null,
      ),
    );
  }
}
