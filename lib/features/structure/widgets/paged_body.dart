import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/widgets/empty_view.dart';
import 'package:go_gin_tenant_mobile/core/widgets/error_view.dart';
import 'package:go_gin_tenant_mobile/features/structure/logic/paged_controller.dart';

/// The list part shared by the two tabs: loading, error, empty, the rows, the footer of the next page, and pull to
/// refresh. [rowBuilder] makes the row of an item.
class PagedBody<T> extends StatefulWidget {
  const PagedBody({
    super.key,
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
  State<PagedBody<T>> createState() => _PagedBodyState<T>();
}

class _PagedBodyState<T> extends State<PagedBody<T>> {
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
