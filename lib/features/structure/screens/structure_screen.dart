import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/widgets/empty_view.dart';
import 'package:go_gin_tenant_mobile/features/structure/logic/structure_access.dart';
import 'package:go_gin_tenant_mobile/features/structure/widgets/positions_list.dart';
import 'package:go_gin_tenant_mobile/features/structure/widgets/units_list.dart';
import 'package:go_gin_tenant_mobile/features/users/data/my_permissions.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/users_providers.dart';

/// The structure of the organisation: the units tree and the positions. One area with a tab for each part the user
/// may read; with only one part there are no tabs.
class StructureScreen extends ConsumerWidget {
  const StructureScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final perms = ref.watch(permissionsProvider).valueOrNull ?? const MyPermissions(<String>{});
    final units = mayReadUnits(perms);
    final positions = mayReadPositions(perms);
    final tabs = <_Part>[
      if (units) _Part(s.t('structure.units'), const UnitsList()),
      if (positions) _Part(s.t('structure.positions'), const PositionsList()),
    ];
    if (tabs.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(s.t('structure.title'))),
        body: EmptyView(message: s.t('error.forbiddenPage'), icon: Icons.lock_outline),
      );
    }
    if (tabs.length == 1) {
      return Scaffold(appBar: AppBar(title: Text(tabs.single.title)), body: tabs.single.body);
    }
    // The key makes the controller start over when a part appears or goes away.
    return DefaultTabController(
      key: ValueKey<int>(tabs.length),
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.t('structure.title')),
          bottom: TabBar(tabs: <Widget>[for (final tab in tabs) Tab(text: tab.title)]),
        ),
        body: TabBarView(children: <Widget>[for (final tab in tabs) tab.body]),
      ),
    );
  }
}

class _Part {
  const _Part(this.title, this.body);

  final String title;
  final Widget body;
}
