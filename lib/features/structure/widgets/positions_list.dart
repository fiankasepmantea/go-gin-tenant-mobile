import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/features/positions/data/position.dart';
import 'package:go_gin_tenant_mobile/features/positions/logic/positions_providers.dart';
import 'package:go_gin_tenant_mobile/features/structure/logic/paged_controller.dart';
import 'package:go_gin_tenant_mobile/features/structure/widgets/confirm_and_delete.dart';
import 'package:go_gin_tenant_mobile/features/structure/widgets/paged_body.dart';
import 'package:go_gin_tenant_mobile/features/structure/widgets/position_dialog.dart';
import 'package:go_gin_tenant_mobile/features/users/data/my_permissions.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/users_providers.dart';

class PositionsList extends ConsumerWidget {
  const PositionsList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final state = ref.watch(positionsControllerProvider);
    final controller = ref.read(positionsControllerProvider.notifier);
    final perms = ref.watch(permissionsProvider).valueOrNull ?? const MyPermissions(<String>{});
    final canEdit = perms.can('PATCH', 'positions/:id');
    final canDelete = perms.can('DELETE', 'positions/:id');

    Future<void> delete(Position position) => confirmAndDelete(
          context,
          title: s.t('positions.deleteTitle'),
          body: s.t('positions.deleteBody', <String, Object>{'name': position.name}),
          blockedTitle: s.t('positions.deleteBlockedTitle'),
          blockedBody: s.t('positions.deleteBlockedBody', <String, Object>{'name': position.name}),
          delete: () => controller.change(() => ref.read(positionsRepositoryProvider).delete(position.id)),
        );

    return Scaffold(
      body: PagedBody<Position>(
        state: state,
        onRefresh: () => controller.refresh(silent: true),
        onLoadMore: controller.loadMore,
        countText: s.t('positions.count', <String, Object>{'n': state.total}),
        emptyText: s.t('positions.empty'),
        emptyIcon: Icons.badge_outlined,
        rowBuilder: (BuildContext context, Position position) => ListTile(
          leading: const CircleAvatar(child: Icon(Icons.badge_outlined)),
          title: Text(position.name),
          subtitle: Text(
            <String>[
              s.t('positions.levelValue', <String, Object>{'n': position.level}),
              position.hasLimit
                  ? s.t('positions.maxValue', <String, Object>{'n': position.maxPerUnit})
                  : s.t('positions.noLimit'),
              if (position.description.isNotEmpty) position.description,
            ].join('\n'),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          isThreeLine: position.description.isNotEmpty,
          trailing: !(canEdit || canDelete)
              ? null
              : PopupMenuButton<String>(
                  tooltip: s.t('structure.actions'),
                  onSelected: (String value) async {
                    if (value == 'edit') {
                      await showPositionDialog(context, position: position);
                    } else if (value == 'delete') {
                      await delete(position);
                    }
                  },
                  itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                    if (canEdit) PopupMenuItem<String>(value: 'edit', child: Text(s.t('structure.edit'))),
                    if (canDelete) PopupMenuItem<String>(value: 'delete', child: Text(s.t('structure.delete'))),
                  ],
                ),
        ),
      ),
      floatingActionButton: perms.can('POST', 'positions')
          ? FloatingActionButton.extended(
              onPressed: () => showPositionDialog(context),
              icon: const Icon(Icons.add),
              label: Text(s.t('positions.add')),
            )
          : null,
    );
  }
}
