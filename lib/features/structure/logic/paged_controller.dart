import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_gin_tenant_mobile/app/api_providers.dart';
import 'package:go_gin_tenant_mobile/core/api/parsing.dart';
import 'package:go_gin_tenant_mobile/features/positions/data/position.dart';
import 'package:go_gin_tenant_mobile/features/positions/logic/positions_providers.dart';
import 'package:go_gin_tenant_mobile/features/units/data/unit.dart';
import 'package:go_gin_tenant_mobile/features/units/logic/units_providers.dart';

/// What a paged management list shows: one immutable value, replaced by the controller.
class PagedState<T> {
  PagedState({
    List<T>? items,
    this.total = 0,
    this.page = 0,
    this.hasMore = false,
    this.loading = false,
    this.loadingMore = false,
    this.error,
    this.loadMoreError,
  }) : items = items ?? <T>[];

  final List<T> items;
  final int total;

  /// The last page that was loaded (0 before the first answer).
  final int page;
  final bool hasMore;

  /// The first page is loading and there is nothing to show yet.
  final bool loading;
  final bool loadingMore;

  /// The first page failed.
  final Object? error;

  /// A later page failed; the list stays and the footer offers a retry.
  final Object? loadMoreError;

  PagedState<T> copyWith({
    List<T>? items,
    int? total,
    int? page,
    bool? hasMore,
    bool? loading,
    bool? loadingMore,
    Object? error,
    bool clearError = false,
    Object? loadMoreError,
    bool clearLoadMoreError = false,
  }) {
    return PagedState<T>(
      items: items ?? this.items,
      total: total ?? this.total,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      error: clearError ? null : (error ?? this.error),
      loadMoreError: clearLoadMoreError ? null : (loadMoreError ?? this.loadMoreError),
    );
  }
}

/// A list that loads page after page (infinite scroll), like the user list. Starts over when somebody signs in or
/// out. A subclass says how to fetch a page and how to tell rows apart.
abstract class PagedController<T> extends Notifier<PagedState<T>> {
  /// Every load takes a number; an answer that is no longer the latest is dropped.
  int _generation = 0;
  bool _alive = true;

  Future<PagedResult<T>> fetch(int page);

  String idOf(T item);

  /// Called after the list changed, so the pickers elsewhere (the user form) read the new data.
  void changed() {}

  @override
  PagedState<T> build() {
    _alive = true;
    ref.onDispose(() {
      _alive = false;
      _generation++;
    });
    if (!ref.watch(signedInProvider)) return PagedState<T>();
    unawaited(Future<void>.microtask(refresh));
    return PagedState<T>(loading: true);
  }

  /// Loads the first page again. [silent] keeps the current list on screen (pull to refresh, after a change).
  Future<void> refresh({bool silent = false}) async {
    if (!_alive) return;
    final generation = ++_generation;
    if (!silent) {
      state = state.copyWith(
        items: <T>[],
        total: 0,
        page: 0,
        hasMore: false,
        loading: true,
        loadingMore: false,
        clearError: true,
        clearLoadMoreError: true,
      );
    }
    try {
      final result = await fetch(1);
      if (!_alive || generation != _generation) return;
      state = state.copyWith(
        items: result.items,
        total: result.totalData,
        page: result.currentPage,
        hasMore: result.hasMore,
        loading: false,
        loadingMore: false,
        clearError: true,
        clearLoadMoreError: true,
      );
    } catch (error) {
      if (!_alive || generation != _generation) return;
      if (silent && state.items.isNotEmpty) {
        state = state.copyWith(loading: false);
      } else {
        state = state.copyWith(loading: false, error: error);
      }
    }
  }

  /// Appends the next page. Does nothing while a load is running or when there is no next page.
  Future<void> loadMore() async {
    if (!_alive) return;
    if (!state.hasMore || state.loading || state.loadingMore) return;
    final generation = _generation;
    state = state.copyWith(loadingMore: true, clearLoadMoreError: true);
    try {
      final result = await fetch(state.page + 1);
      if (!_alive || generation != _generation) return;
      final known = <String>{for (final item in state.items) idOf(item)};
      state = state.copyWith(
        items: <T>[
          ...state.items,
          for (final item in result.items)
            if (!known.contains(idOf(item))) item,
        ],
        total: result.totalData,
        page: result.currentPage,
        hasMore: result.hasMore,
        loadingMore: false,
      );
    } catch (error) {
      if (!_alive || generation != _generation) return;
      state = state.copyWith(loadingMore: false, loadMoreError: error);
    }
  }

  /// Runs [action] (a create, update or delete that throws the API error), then reloads the list.
  Future<void> change(Future<void> Function() action) async {
    await action();
    changed();
    await refresh(silent: true);
  }
}

class UnitsController extends PagedController<Unit> {
  @override
  Future<PagedResult<Unit>> fetch(int page) => ref.read(unitsRepositoryProvider).page(page: page);

  @override
  String idOf(Unit item) => item.id;

  @override
  void changed() => ref.invalidate(unitsProvider);
}

class PositionsController extends PagedController<Position> {
  @override
  Future<PagedResult<Position>> fetch(int page) => ref.read(positionsRepositoryProvider).page(page: page);

  @override
  String idOf(Position item) => item.id;

  @override
  void changed() => ref.invalidate(positionsProvider);
}

final NotifierProvider<UnitsController, PagedState<Unit>> unitsControllerProvider =
    NotifierProvider<UnitsController, PagedState<Unit>>(UnitsController.new);

final NotifierProvider<PositionsController, PagedState<Position>> positionsControllerProvider =
    NotifierProvider<PositionsController, PagedState<Position>>(PositionsController.new);
