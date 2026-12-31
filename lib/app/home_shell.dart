import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/features/groups/logic/groups_providers.dart';
import 'package:go_gin_tenant_mobile/features/structure/logic/structure_access.dart';
import 'package:go_gin_tenant_mobile/features/users/data/my_permissions.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/users_providers.dart';

/// The bottom navigation around the main areas. The Groups area is left out for a user who may not read groups (see
/// [canReadGroupsProvider]), and the Structure area (units and positions) for a user who may read neither; the branch
/// indexes of the router stay the same.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.shell});

  static const int usersBranch = 0;
  static const int groupsBranch = 1;
  static const int accountBranch = 2;
  static const int structureBranch = 3;

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final canReadGroups = ref.watch(canReadGroupsProvider);
    final perms = ref.watch(permissionsProvider).valueOrNull ?? const MyPermissions(<String>{});
    final canSeeStructure = mayReadUnits(perms) || mayReadPositions(perms);

    // The router branch behind each visible destination.
    final branches = <int>[
      usersBranch,
      if (canReadGroups) groupsBranch,
      if (canSeeStructure) structureBranch,
      accountBranch,
    ];

    // The user is on an area the server says they may not use: move them to the first area.
    if ((!canReadGroups && shell.currentIndex == groupsBranch) ||
        (!canSeeStructure && shell.currentIndex == structureBranch)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => shell.goBranch(usersBranch));
    }

    final selected = branches.indexOf(shell.currentIndex);
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected < 0 ? 0 : selected,
        onDestinationSelected: (int index) {
          final branch = branches[index];
          shell.goBranch(branch, initialLocation: branch == shell.currentIndex);
        },
        destinations: <NavigationDestination>[
          for (final branch in branches) _destination(s, branch),
        ],
      ),
    );
  }

  NavigationDestination _destination(AppStrings s, int branch) {
    switch (branch) {
      case usersBranch:
        return NavigationDestination(
          icon: const Icon(Icons.people_outline),
          selectedIcon: const Icon(Icons.people),
          label: s.t('nav.users'),
        );
      case groupsBranch:
        return NavigationDestination(
          icon: const Icon(Icons.group_outlined),
          selectedIcon: const Icon(Icons.group),
          label: s.t('nav.groups'),
        );
      case structureBranch:
        return NavigationDestination(
          icon: const Icon(Icons.account_tree_outlined),
          selectedIcon: const Icon(Icons.account_tree),
          label: s.t('nav.structure'),
        );
      default:
        return NavigationDestination(
          icon: const Icon(Icons.person_outline),
          selectedIcon: const Icon(Icons.person),
          label: s.t('nav.account'),
        );
    }
  }
}
