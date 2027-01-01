import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/widgets/confirm_dialog.dart';
import 'package:go_gin_tenant_mobile/core/widgets/empty_view.dart';
import 'package:go_gin_tenant_mobile/core/widgets/error_view.dart';
import 'package:go_gin_tenant_mobile/core/widgets/feedback.dart';
import 'package:go_gin_tenant_mobile/features/auth/logic/auth_providers.dart';
import 'package:go_gin_tenant_mobile/features/groups/data/group.dart';
import 'package:go_gin_tenant_mobile/features/groups/logic/groups_providers.dart';
import 'package:go_gin_tenant_mobile/features/users/data/my_permissions.dart';
import 'package:go_gin_tenant_mobile/features/users/data/user.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/users_controller.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/users_providers.dart';
import 'package:go_gin_tenant_mobile/features/users/widgets/profile_card.dart';
import 'package:go_gin_tenant_mobile/features/users/widgets/user_tile.dart';
import 'package:go_gin_tenant_mobile/features/users/widgets/users_filters_sheet.dart';

class UsersScreen extends ConsumerStatefulWidget {
  const UsersScreen({super.key});

  @override
  ConsumerState<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends ConsumerState<UsersScreen> {
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 300) {
      ref.read(usersControllerProvider.notifier).loadMore();
    }
  }

  Future<void> _openFilters() async {
    final current = ref.read(usersControllerProvider).filters;
    final groups = ref.read(groupsProvider).valueOrNull ?? const <Group>[];
    final result = await showModalBottomSheet<UsersFilters>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext context) => UsersFiltersSheet(initial: current, groups: groups),
    );
    if (result != null) {
      await ref.read(usersControllerProvider.notifier).setFilters(result);
    }
  }

  Future<void> _toggleActive(User user) async {
    final s = context.s;
    final activate = !user.isActive;
    if (!activate) {
      final ok = await confirmDialog(
        context,
        title: s.t('users.deactivateTitle'),
        body: s.t('users.deactivateBody', <String, Object>{'name': user.displayName, 'username': user.username}),
        confirmLabel: s.t('users.deactivate'),
        destructive: true,
      );
      if (!ok || !mounted) return;
    }
    try {
      await ref.read(usersControllerProvider.notifier).setActive(user, active: activate);
    } catch (error) {
      if (mounted) showMessage(context, context.s.errorText(error));
    }
  }

  Future<void> _delete(User user) async {
    final s = context.s;
    final ok = await confirmDialog(
      context,
      title: s.t('users.deleteTitle'),
      body: s.t('users.deleteBody', <String, Object>{'name': user.displayName, 'username': user.username}),
      confirmLabel: s.t('users.delete'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(usersControllerProvider.notifier).remove(user);
    } catch (error) {
      if (mounted) showMessage(context, context.s.errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final state = ref.watch(usersControllerProvider);
    final myId = ref.watch(meProvider).valueOrNull?.userId;
    final perms = ref.watch(permissionsProvider).valueOrNull ?? const MyPermissions(<String>{});
    final groups = ref.watch(groupsProvider).valueOrNull ?? const <Group>[];
    final groupNames = <String, String>{for (final g in groups) g.id: g.name};
    final controller = ref.read(usersControllerProvider.notifier);

    Widget body;
    if (state.loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (state.error != null && state.items.isEmpty) {
      body = ErrorView(error: state.error!, onRetry: controller.refresh);
    } else if (state.items.isEmpty) {
      body = RefreshIndicator(
        onRefresh: () => controller.refresh(silent: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: <Widget>[
            SizedBox(height: MediaQuery.of(context).size.height * 0.2),
            EmptyView(message: s.t('users.empty')),
          ],
        ),
      );
    } else {
      final extra = (state.loadingMore || state.loadMoreError != null) ? 1 : 0;
      body = RefreshIndicator(
        onRefresh: () => controller.refresh(silent: true),
        child: ListView.separated(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 88),
          itemCount: state.items.length + 1 + extra,
          separatorBuilder: (BuildContext context, int index) => const Divider(height: 1),
          itemBuilder: (BuildContext context, int index) {
            if (index == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const ProfileCard(compact: true),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Text(s.t('users.count', <String, Object>{'n': state.total})),
                  ),
                ],
              );
            }
            final position = index - 1;
            if (position >= state.items.length) {
              if (state.loadMoreError != null) {
                return Padding(
                  padding: const EdgeInsets.all(8),
                  child: Center(
                    child: TextButton(onPressed: controller.loadMore, child: Text(s.t('common.retry'))),
                  ),
                );
              }
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final user = state.items[position];
            return UserTile(
              user: user,
              groupName: user.groupId == null ? null : groupNames[user.groupId],
              isMe: user.id == myId,
              // A user the viewer may not manage (a peer, or above) is shown, never changed.
              canEdit: user.canManage && perms.can('PATCH', 'users/:id'),
              canHistory: user.canManage && perms.can('GET', 'users/:id/transfers'),
              canToggle: user.canManage && perms.can('PATCH', 'users/:id'),
              canDelete: user.canManage && perms.can('DELETE', 'users/:id'),
              canTransfer: user.canManage && perms.can('POST', 'users/:id/transfer'),
              canPromote: user.canManage && perms.can('POST', 'users/:id/promote'),
              canDemote: user.canManage && perms.can('POST', 'users/:id/demote'),
              onEdit: () => context.push('/users/edit/${user.id}'),
              onTransfer: () => context.push('/users/transfer/${user.id}'),
              onPromote: () => context.push('/users/promote/${user.id}'),
              onDemote: () => context.push('/users/demote/${user.id}'),
              onHistory: () => context.push('/users/history/${user.id}'),
              onToggleActive: () => _toggleActive(user),
              onDelete: () => _delete(user),
            );
          },
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('users.title')),
        actions: <Widget>[
          if (perms.can('POST', 'users/import'))
            IconButton(
              tooltip: s.t('import.title'),
              onPressed: () => context.push('/users/import'),
              icon: const Icon(Icons.upload_file),
            ),
          IconButton(
            tooltip: s.t('users.filters'),
            onPressed: _openFilters,
            icon: Badge(
              isLabelVisible: !state.filters.isEmpty,
              smallSize: 8,
              child: const Icon(Icons.filter_list),
            ),
          ),
        ],
      ),
      body: body,
      floatingActionButton: perms.can('POST', 'users')
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/users/new'),
              icon: const Icon(Icons.person_add_alt_1),
              label: Text(s.t('users.add')),
            )
          : null,
    );
  }
}
