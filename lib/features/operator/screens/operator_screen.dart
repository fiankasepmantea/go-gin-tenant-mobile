import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/features/operator/logic/operator_providers.dart';
import 'package:go_gin_tenant_mobile/features/operator/screens/operator_console_screen.dart';
import 'package:go_gin_tenant_mobile/features/operator/screens/operator_key_screen.dart';

/// The operator console: asks for the operator key first, then shows the tenants. The key lives in memory only.
class OperatorScreen extends ConsumerWidget {
  const OperatorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasKey = ref.watch(operatorKeyProvider) != null;
    return hasKey ? const OperatorConsoleScreen() : const OperatorKeyScreen();
  }
}
