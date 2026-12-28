import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/i18n/app_strings.dart';
import '../features/account/account_screen.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/reset_password_screen.dart';
import '../features/groups/group_form_screen.dart';
import '../features/groups/groups_screen.dart';
import '../features/groups/permissions_screen.dart';
import '../features/structure/structure_screen.dart';
import '../features/users/import_screen.dart';
import '../features/users/my_permissions.dart';
import '../features/users/transfers_screen.dart';
import '../features/users/user_form_screen.dart';
import '../features/users/users_screen.dart';
import 'providers.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

const Set<String> _publicPaths = <String>{'/login', '/forgot-password', '/reset-password'};

/// Where a user should be, given the session. Null means "stay". Kept out of the router so it can be tested.
String? redirectFor(SessionStatus status, String location) {
  final path = Uri.parse(location).path;
  switch (status) {
    case SessionStatus.loading:
      return path == '/splash' ? null : '/splash';
    case SessionStatus.signedOut:
      return _publicPaths.contains(path) ? null : '/login';
    case SessionStatus.signedIn:
      if (path == '/splash' || _publicPaths.contains(path) || path == '/') return '/users';
      return null;
  }
}

final Provider<GoRouter> routerProvider = Provider<GoRouter>((Ref ref) {
  // go_router re-runs `redirect` when this notifies.
  final refresh = ValueNotifier<SessionStatus>(ref.read(sessionProvider).status);
  ref.listen<SessionState>(sessionProvider, (SessionState? previous, SessionState next) {
    refresh.value = next.status;
  });
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (BuildContext context, GoRouterState state) {
      return redirectFor(ref.read(sessionProvider).status, state.uri.toString());
    },
    routes: <RouteBase>[
      GoRoute(path: '/splash', builder: (BuildContext context, GoRouterState state) => const _Splash()),
      GoRoute(path: '/login', builder: (BuildContext context, GoRouterState state) => const LoginScreen()),
      GoRoute(
        path: '/forgot-password',
        builder: (BuildContext context, GoRouterState state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (BuildContext context, GoRouterState state) =>
            ResetPasswordScreen(initialToken: state.uri.queryParameters['token']),
      ),
      StatefulShellRoute.indexedStack(
        builder: (BuildContext context, GoRouterState state, StatefulNavigationShell shell) =>
            HomeShell(shell: shell),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/users',
                builder: (BuildContext context, GoRouterState state) => const UsersScreen(),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (BuildContext context, GoRouterState state) => const UserFormScreen(),
                  ),
                  GoRoute(
                    path: 'import',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (BuildContext context, GoRouterState state) => const ImportUsersScreen(),
                  ),
                  GoRoute(
                    path: 'edit/:id',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (BuildContext context, GoRouterState state) =>
                        UserFormScreen(userId: state.pathParameters['id'], mode: UserFormMode.edit),
                  ),
                  GoRoute(
                    path: 'transfer/:id',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (BuildContext context, GoRouterState state) =>
                        UserFormScreen(userId: state.pathParameters['id'], mode: UserFormMode.transfer),
                  ),
                  GoRoute(
                    path: 'promote/:id',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (BuildContext context, GoRouterState state) =>
                        UserFormScreen(userId: state.pathParameters['id'], mode: UserFormMode.promote),
                  ),
                  GoRoute(
                    path: 'demote/:id',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (BuildContext context, GoRouterState state) =>
                        UserFormScreen(userId: state.pathParameters['id'], mode: UserFormMode.demote),
                  ),
                  GoRoute(
                    path: 'history/:id',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (BuildContext context, GoRouterState state) =>
                        TransfersScreen(userId: state.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/groups',
                builder: (BuildContext context, GoRouterState state) => const GroupsScreen(),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (BuildContext context, GoRouterState state) => const GroupFormScreen(),
                  ),
                  GoRoute(
                    path: 'edit/:id',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (BuildContext context, GoRouterState state) =>
                        GroupFormScreen(groupId: state.pathParameters['id']),
                  ),
                  GoRoute(
                    path: ':id/permissions',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (BuildContext context, GoRouterState state) =>
                        PermissionsScreen(groupId: state.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(path: '/account', builder: (BuildContext context, GoRouterState state) => const AccountScreen()),
            ],
          ),
          // Added last so the indexes of the other branches stay what they were.
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(path: '/structure', builder: (BuildContext context, GoRouterState state) => const StructureScreen()),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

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
