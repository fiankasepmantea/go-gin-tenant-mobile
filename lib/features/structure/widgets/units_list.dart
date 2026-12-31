import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/features/structure/logic/paged_controller.dart';
import 'package:go_gin_tenant_mobile/features/structure/widgets/confirm_and_delete.dart';
import 'package:go_gin_tenant_mobile/features/structure/widgets/paged_body.dart';
import 'package:go_gin_tenant_mobile/features/structure/widgets/unit_dialog.dart';
import 'package:go_gin_tenant_mobile/features/units/data/unit.dart';
import 'package:go_gin_tenant_mobile/features/units/logic/units_providers.dart';
import 'package:go_gin_tenant_mobile/features/users/data/my_permissions.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/users_providers.dart';

class UnitsList extends ConsumerWidget {
  const UnitsList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final state = ref.watch(unitsControllerProvider);
    final controller = ref.read(unitsControllerProvider.notifier);
    final perms = ref.watch(permissionsProvider).valueOrNull ?? const MyPermissions(<String>{});
    final canEdit = perms.can('PATCH', 'units/:id');
    final canDelete = perms.can('DELETE', 'units/:id');

    Future<void> delete(Unit unit) => confirmAndDelete(
          context,
          title: s.t('units.deleteTitle'),
          body: s.t('units.deleteBody', <String, Object>{'name': unit.label}),
          blockedTitle: s.t('units.deleteBlockedTitle'),
          blockedBody: s.t('units.deleteBlockedBody', <String, Object>{'name': unit.label}),
          delete: () => controller.change(() => ref.read(unitsRepositoryProvider).delete(unit.id)),
        );

    return Scaffold(
      body: PagedBody<Unit>(
        state: state,
        onRefresh: () => controller.refresh(silent: true),
        onLoadMore: controller.loadMore,
        countText: s.t('units.count', <String, Object>{'n': state.total}),
        emptyText: s.t('units.empty'),
        emptyIcon: Icons.account_tree_outlined,
        rowBuilder: (BuildContext context, Unit unit) => ListTile(
          leading: const CircleAvatar(child: Icon(Icons.account_tree_outlined)),
          title: Text(unit.name),
          subtitle: Text(unit.code),
          trailing: !(canEdit || canDelete)
              ? null
              : PopupMenuButton<String>(
                  tooltip: s.t('structure.actions'),
                  onSelected: (String value) async {
                    if (value == 'edit') {
                      await showUnitDialog(context, unit: unit);
                    } else if (value == 'delete') {
                      await delete(unit);
                    }
                  },
                  itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                    if (canEdit) PopupMenuItem<String>(value: 'edit', child: Text(s.t('structure.edit'))),
                    if (canDelete) PopupMenuItem<String>(value: 'delete', child: Text(s.t('structure.delete'))),
                  ],
                ),
        ),
      ),
      floatingActionButton: perms.can('POST', 'units')
          ? FloatingActionButton.extended(
              onPressed: () => showUnitDialog(context),
              icon: const Icon(Icons.add),
              label: Text(s.t('units.add')),
            )
          : null,
    );
  }
}
