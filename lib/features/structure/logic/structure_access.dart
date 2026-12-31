import 'package:go_gin_tenant_mobile/features/users/data/my_permissions.dart';

/// Whether the signed-in user may see the Units area / the Positions area (the list is granted to them).
bool mayReadUnits(MyPermissions perms) => perms.can('GET', 'units');

bool mayReadPositions(MyPermissions perms) => perms.can('GET', 'positions');
