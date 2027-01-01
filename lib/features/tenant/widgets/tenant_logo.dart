import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_gin_tenant_mobile/features/tenant/logic/tenant_providers.dart';

/// The logo of a tenant, or nothing when it has none (or cannot be loaded). Decorative: the name is written next
/// to it. [version] changes after a new logo is set, so an old one is never shown.
class TenantLogoImage extends ConsumerWidget {
  const TenantLogoImage({super.key, required this.code, this.version = 0, this.size = 56});

  final String code;
  final int version;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (code.isEmpty) return const SizedBox.shrink();
    final bytes = ref.watch(tenantLogoProvider(TenantLogoKey(code, version))).valueOrNull;
    if (bytes == null) return const SizedBox.shrink();
    return SizedBox(
      width: size,
      height: size,
      child: ExcludeSemantics(
        child: Image.memory(bytes, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
      ),
    );
  }
}
