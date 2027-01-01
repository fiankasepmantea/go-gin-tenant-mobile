import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/features/groups/data/group.dart';
import 'package:go_gin_tenant_mobile/features/groups/logic/groups_providers.dart';

ProviderContainer _container(Future<List<Group>> Function() groups) {
  final container = ProviderContainer(
    overrides: <Override>[groupsProvider.overrideWith((Ref ref) => groups())],
  );
  addTearDown(container.dispose);
  return container;
}

Future<void> _settle(ProviderContainer container) async {
  try {
    await container.read(groupsProvider.future);
  } catch (_) {
    // The failure is the point of the test; it is read back through canReadGroupsProvider.
  }
}

void main() {
  const forbidden = ApiException(status: 403, code: 'forbidden', message: 'Forbidden.');

  test('a 403 on the group list means the user may not read groups', () async {
    final container = _container(() async => throw forbidden);
    await _settle(container);

    expect(container.read(canReadGroupsProvider), isFalse);
  });

  test('a user who may read groups is allowed', () async {
    final container = _container(() async => const <Group>[Group(id: 'g1', name: 'admin', description: '')]);
    await _settle(container);

    expect(container.read(canReadGroupsProvider), isTrue);
  });

  test('a network failure does not hide anything', () async {
    final container = _container(() async => throw const ApiException.network());
    await _settle(container);

    expect(container.read(canReadGroupsProvider), isTrue);
  });

  test('while the list is loading the answer is yes', () {
    final container = _container(() => Completer<List<Group>>().future); // never completes

    expect(container.read(canReadGroupsProvider), isTrue);
  });
}
