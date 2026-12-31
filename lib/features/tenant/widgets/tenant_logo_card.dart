import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/widgets/feedback.dart';
import 'package:go_gin_tenant_mobile/features/tenant/logic/tenant_providers.dart';
import 'package:go_gin_tenant_mobile/features/tenant/widgets/tenant_logo.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/users_providers.dart';

/// Lets the administrator change the logo that the login page and the apps show. A person whose group is not
/// granted the endpoint does not see this card (the call answers 403 and [tenantInfoProvider] is null).
class TenantLogoCard extends ConsumerStatefulWidget {
  const TenantLogoCard({super.key});

  @override
  ConsumerState<TenantLogoCard> createState() => _TenantLogoCardState();
}

class _TenantLogoCardState extends ConsumerState<TenantLogoCard> {
  bool _busy = false;
  int _version = 0;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(tenantInfoProvider);
      if (mounted) setState(() => _version++);
    } catch (error) {
      if (mounted) showMessage(context, context.s.errorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _change() async {
    final picked = await ref.read(avatarPickerProvider)();
    if (picked == null || !mounted) return;
    await _run(() => ref.read(tenantRepositoryProvider).setLogo(picked.bytes, filename: picked.name));
  }

  @override
  Widget build(BuildContext context) {
    final info = ref.watch(tenantInfoProvider).valueOrNull;
    if (info == null) return const SizedBox.shrink();
    final s = context.s;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(s.t('logo.title'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            if (info.hasLogo)
              TenantLogoImage(code: info.code, version: _version, size: 96)
            else
              Text(s.t('logo.none')),
            const SizedBox(height: 8),
            Text(s.t('logo.help'), style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: <Widget>[
                TextButton.icon(
                  onPressed: _busy ? null : _change,
                  icon: const Icon(Icons.image_outlined),
                  label: Text(s.t(info.hasLogo ? 'logo.change' : 'logo.choose')),
                ),
                if (info.hasLogo)
                  TextButton.icon(
                    onPressed: _busy ? null : () => _run(() => ref.read(tenantRepositoryProvider).removeLogo()),
                    icon: const Icon(Icons.delete_outline),
                    label: Text(s.t('logo.remove')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
