import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/api/api_exception.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/ui/widgets.dart';
import '../positions/position.dart';
import '../units/unit.dart';
import '../users/my_permissions.dart';
import 'paged_controller.dart';
import 'position_dialog.dart';
import 'unit_dialog.dart';

/// Whether the signed-in user may see the Units area / the Positions area (the list is granted to them).
bool mayReadUnits(MyPermissions perms) => perms.can('GET', 'units');
bool mayReadPositions(MyPermissions perms) => perms.can('GET', 'positions');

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

/// The list part shared by the two tabs: loading, error, empty, the rows, the footer of the next page, and pull to
/// refresh. [rowBuilder] makes the row of an item.
class _PagedBody<T> extends StatefulWidget {
  const _PagedBody({
    required this.state,
    required this.onRefresh,
    required this.onLoadMore,
    required this.rowBuilder,
    required this.countText,
    required this.emptyText,
    required this.emptyIcon,
  });

  final PagedState<T> state;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onLoadMore;
  final Widget Function(BuildContext context, T item) rowBuilder;
  final String countText;
  final String emptyText;
  final IconData emptyIcon;

  @override
  State<_PagedBody<T>> createState() => _PagedBodyState<T>();
}

class _PagedBodyState<T> extends State<_PagedBody<T>> {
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
    if (_scroll.position.extentAfter < 300) widget.onLoadMore();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final state = widget.state;
    if (state.loading) return const Center(child: CircularProgressIndicator());
    if (state.error != null && state.items.isEmpty) {
      return ErrorView(error: state.error!, onRetry: widget.onRefresh);
    }
    if (state.items.isEmpty) {
      return RefreshIndicator(
        onRefresh: widget.onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: <Widget>[
            SizedBox(height: MediaQuery.of(context).size.height * 0.2),
            EmptyView(message: widget.emptyText, icon: widget.emptyIcon),
          ],
        ),
      );
    }
    // A short first page can leave no room to scroll: ask for the next one until the screen is full.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (state.loadMoreError == null && _scroll.hasClients && _scroll.position.maxScrollExtent == 0) {
        widget.onLoadMore();
      }
    });
    final extra = (state.loadingMore || state.loadMoreError != null) ? 1 : 0;
    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView.separated(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 88),
        itemCount: state.items.length + 1 + extra,
        separatorBuilder: (BuildContext context, int index) => const Divider(height: 1),
        itemBuilder: (BuildContext context, int index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Text(widget.countText),
            );
          }
          final position = index - 1;
          if (position >= state.items.length) {
            if (state.loadMoreError != null) {
              return Padding(
                padding: const EdgeInsets.all(8),
                child: Center(
                  child: TextButton(onPressed: widget.onLoadMore, child: Text(s.t('common.retry'))),
                ),
              );
            }
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))),
            );
          }
          return widget.rowBuilder(context, state.items[position]);
        },
      ),
    );
  }
}

/// A delete that the API may refuse (409): a unit with users or units below, a position still in use.
Future<void> _confirmAndDelete(
  BuildContext context, {
  required String title,
  required String body,
  required String blockedTitle,
  required String blockedBody,
  required Future<void> Function() delete,
}) async {
  final s = context.s;
  final ok = await confirmDialog(context, title: title, body: body, confirmLabel: s.t('structure.delete'), destructive: true);
  if (!ok || !context.mounted) return;
  try {
    await delete();
  } on ApiException catch (error) {
    if (!context.mounted) return;
    if (error.code == 'conflict') {
      await infoDialog(context, title: blockedTitle, body: blockedBody);
    } else {
      showMessage(context, s.errorText(error));
    }
  }
}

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

    Future<void> delete(Unit unit) => _confirmAndDelete(
          context,
          title: s.t('units.deleteTitle'),
          body: s.t('units.deleteBody', <String, Object>{'name': unit.label}),
          blockedTitle: s.t('units.deleteBlockedTitle'),
          blockedBody: s.t('units.deleteBlockedBody', <String, Object>{'name': unit.label}),
          delete: () => controller.change(() => ref.read(unitsRepositoryProvider).delete(unit.id)),
        );

    return Scaffold(
      body: _PagedBody<Unit>(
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

    Future<void> delete(Position position) => _confirmAndDelete(
          context,
          title: s.t('positions.deleteTitle'),
          body: s.t('positions.deleteBody', <String, Object>{'name': position.name}),
          blockedTitle: s.t('positions.deleteBlockedTitle'),
          blockedBody: s.t('positions.deleteBlockedBody', <String, Object>{'name': position.name}),
          delete: () => controller.change(() => ref.read(positionsRepositoryProvider).delete(position.id)),
        );

    return Scaffold(
      body: _PagedBody<Position>(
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
