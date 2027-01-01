import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/app/home_shell.dart';
import 'package:go_gin_tenant_mobile/app/session.dart';
import 'package:go_gin_tenant_mobile/app/splash_screen.dart';
import 'package:go_gin_tenant_mobile/features/account/screens/account_screen.dart';
import 'package:go_gin_tenant_mobile/features/auth/screens/forgot_password_screen.dart';
import 'package:go_gin_tenant_mobile/features/auth/screens/login_screen.dart';
import 'package:go_gin_tenant_mobile/features/auth/screens/reset_code_screen.dart';
import 'package:go_gin_tenant_mobile/features/auth/screens/reset_password_screen.dart';
import 'package:go_gin_tenant_mobile/features/groups/screens/group_form_screen.dart';
import 'package:go_gin_tenant_mobile/features/groups/screens/groups_screen.dart';
import 'package:go_gin_tenant_mobile/features/groups/screens/permissions_screen.dart';
import 'package:go_gin_tenant_mobile/features/operator/screens/operator_screen.dart';
import 'package:go_gin_tenant_mobile/features/structure/screens/structure_screen.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/user_form_mode.dart';
import 'package:go_gin_tenant_mobile/features/users/screens/import_screen.dart';
import 'package:go_gin_tenant_mobile/features/users/screens/transfers_screen.dart';
import 'package:go_gin_tenant_mobile/features/users/screens/user_form_screen.dart';
import 'package:go_gin_tenant_mobile/features/users/screens/users_screen.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

const Set<String> _publicPaths = <String>{'/login', '/forgot-password', '/reset-password', '/reset-code', '/operator'};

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
      GoRoute(path: '/splash', builder: (BuildContext context, GoRouterState state) => const SplashScreen()),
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
      GoRoute(
        path: '/reset-code',
        builder: (BuildContext context, GoRouterState state) => ResetCodeScreen(
          tenant: state.uri.queryParameters['tenant'],
          identifier: state.uri.queryParameters['identifier'],
          channel: state.uri.queryParameters['channel'] ?? 'email',
        ),
      ),
      GoRoute(path: '/operator', builder: (BuildContext context, GoRouterState state) => const OperatorScreen()),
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
