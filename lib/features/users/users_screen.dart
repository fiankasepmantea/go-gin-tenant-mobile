import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/ui/user_avatar.dart';
import '../../core/ui/widgets.dart';
import '../groups/group.dart';
import 'my_permissions.dart';
import 'profile_card.dart';
import 'user.dart';
import 'users_controller.dart';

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
      builder: (BuildContext context) => _FiltersSheet(initial: current, groups: groups),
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
            return _UserTile(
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

class _UserTile extends StatelessWidget {
  const _UserTile({
    required this.user,
    required this.groupName,
    required this.isMe,
    required this.canEdit,
    required this.canTransfer,
    required this.canPromote,
    required this.canDemote,
    required this.canHistory,
    required this.canToggle,
    required this.canDelete,
    required this.onEdit,
    required this.onTransfer,
    required this.onPromote,
    required this.onDemote,
    required this.onHistory,
    required this.onToggleActive,
    required this.onDelete,
  });

  final User user;
  final String? groupName;
  final bool isMe;
  final bool canEdit;
  final bool canTransfer;
  final bool canPromote;
  final bool canDemote;
  final bool canHistory;
  final bool canToggle;
  final bool canDelete;
  final VoidCallback onEdit;
  final VoidCallback onTransfer;
  final VoidCallback onPromote;
  final VoidCallback onDemote;
  final VoidCallback onHistory;
  final VoidCallback onToggleActive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    // A user with a group whose name is not known (the viewer may not read groups) shows no group at all: saying
    // "No group" there would be wrong.
    final groupLabel = user.groupId == null ? s.t('users.noGroup') : (user.groupName ?? groupName);
    final subtitle = <String>[
      user.username,
      if (groupLabel != null) groupLabel,
      for (final extra in user.extraGroups) '+ ${extra.name}',
      if (user.positionName != null) user.positionName!,
      if (user.groupRank > 0) '${s.t('users.rankShort')} ${user.groupRank}',
      if (user.unitName != null) user.unitName!,
      if (!user.isActive) s.t('users.inactive'),
      if (!user.canManage) s.t('users.viewOnly'),
    ].join('  ·  ');
    final hasActions = canEdit || canTransfer || canPromote || canDemote || canHistory || (!isMe && (canToggle || canDelete));
    return ListTile(
      onTap: canEdit ? onEdit : null,
      leading: UserAvatar(userId: user.id, name: user.displayName, fileId: user.avatarFileId, active: user.isActive),
      title: Text(isMe ? '${user.displayName} (${s.t('users.you')})' : user.displayName),
      subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: !hasActions
          ? null
          : PopupMenuButton<String>(
        tooltip: s.t('users.actions'),
        onSelected: (String value) {
          switch (value) {
            case 'edit':
              onEdit();
            case 'transfer':
              onTransfer();
            case 'promote':
              onPromote();
            case 'demote':
              onDemote();
            case 'history':
              onHistory();
            case 'toggle':
              onToggleActive();
            case 'delete':
              onDelete();
          }
        },
        itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
          if (canEdit) PopupMenuItem<String>(value: 'edit', child: Text(s.t('users.edit'))),
          // The changes of the structure are kept apart from editing, so the history tells what happened. Nobody
          // moves or promotes themselves.
          if (!isMe && canTransfer) PopupMenuItem<String>(value: 'transfer', child: Text(s.t('users.transfer'))),
          if (!isMe && canPromote) PopupMenuItem<String>(value: 'promote', child: Text(s.t('users.promote'))),
          if (!isMe && canDemote) PopupMenuItem<String>(value: 'demote', child: Text(s.t('users.demote'))),
          if (canHistory) PopupMenuItem<String>(value: 'history', child: Text(s.t('users.history'))),
          // A user cannot deactivate or delete their own account (the API answers 403).
          if (!isMe && canToggle)
            PopupMenuItem<String>(
              value: 'toggle',
              child: Text(user.isActive ? s.t('users.deactivate') : s.t('users.activate')),
            ),
          if (!isMe && canDelete) PopupMenuItem<String>(value: 'delete', child: Text(s.t('users.delete'))),
        ],
      ),
    );
  }
}

class _FiltersSheet extends StatefulWidget {
  const _FiltersSheet({required this.initial, required this.groups});

  final UsersFilters initial;
  final List<Group> groups;

  @override
  State<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<_FiltersSheet> {
  late final TextEditingController _username;
  late final TextEditingController _name;
  String? _groupId;
  bool? _isActive;

  @override
  void initState() {
    super.initState();
    _username = TextEditingController(text: widget.initial.username);
    _name = TextEditingController(text: widget.initial.name);
    final known = widget.groups.any((Group g) => g.id == widget.initial.groupId);
    _groupId = known ? widget.initial.groupId : null;
    _isActive = widget.initial.isActive;
  }

  @override
  void dispose() {
    _username.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: s.t('users.filterName')),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _username,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(labelText: s.t('users.filterUsername')),
            ),
            // Without the list of groups (the viewer may not read them) there is nothing to filter by.
            if (widget.groups.isNotEmpty) ...<Widget>[
              const SizedBox(height: 16),
              LabeledDropdown<String?>(
                label: s.t('users.group'),
                value: _groupId,
                items: <DropdownMenuItem<String?>>[
                  DropdownMenuItem<String?>(value: null, child: Text(s.t('users.allGroups'))),
                  for (final group in widget.groups)
                    DropdownMenuItem<String?>(value: group.id, child: Text(group.name, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (String? value) => setState(() => _groupId = value),
              ),
            ],
            const SizedBox(height: 16),
            LabeledDropdown<bool?>(
              label: s.t('users.status'),
              value: _isActive,
              items: <DropdownMenuItem<bool?>>[
                DropdownMenuItem<bool?>(value: null, child: Text(s.t('users.allStatus'))),
                DropdownMenuItem<bool?>(value: true, child: Text(s.t('users.active'))),
                DropdownMenuItem<bool?>(value: false, child: Text(s.t('users.inactive'))),
              ],
              onChanged: (bool? value) => setState(() => _isActive = value),
            ),
            const SizedBox(height: 24),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(const UsersFilters()),
                    child: Text(s.t('users.filterClear')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(
                      UsersFilters(username: _username.text.trim(), name: _name.text.trim(), groupId: _groupId, isActive: _isActive),
                    ),
                    child: Text(s.t('users.filterApply')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

