import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/app/locale_provider.dart';
import 'package:go_gin_tenant_mobile/app/session.dart';
import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/widgets/feedback.dart';
import 'package:go_gin_tenant_mobile/features/account/widgets/change_password_form.dart';
import 'package:go_gin_tenant_mobile/features/account/widgets/contact_card.dart';
import 'package:go_gin_tenant_mobile/features/auth/logic/auth_providers.dart';
import 'package:go_gin_tenant_mobile/features/tenant/widgets/tenant_logo_card.dart';
import 'package:go_gin_tenant_mobile/features/update/logic/update_providers.dart';
import 'package:go_gin_tenant_mobile/features/update/widgets/update_gate.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/users_providers.dart';
import 'package:go_gin_tenant_mobile/features/users/widgets/profile_card.dart';

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  bool _signingOut = false;

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
      await ref.read(authRepositoryProvider).logout();
    } finally {
      // Whatever happened on the network, this device is signed out.
      ref.read(sessionProvider.notifier).signedOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final session = ref.watch(sessionProvider);
    final locale = ref.watch(localeProvider);
    final info = ref.watch(updateProvider).valueOrNull;
    final version = ref.watch(packageInfoProvider).valueOrNull?.version;

    return Scaffold(
      appBar: AppBar(title: Text(s.t('account.title'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            const ProfileCard(),
            const ContactCard(),
            const _ChangePictureButton(),
            const SizedBox(height: 8),
            const TenantLogoCard(),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.apartment_outlined),
                title: Text(s.t('login.tenantLabel')),
                subtitle: Text(session.tenant.isEmpty ? '-' : session.tenant),
              ),
            ),
            if (info != null && info.updateAvailable && !info.forceUpdate) ...<Widget>[
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.system_update),
                  title: Text(s.t('update.availableTitle')),
                  subtitle: Text(s.t('update.availableBody', <String, Object>{'version': info.latestVersion})),
                  trailing: TextButton(
                    onPressed: () async {
                      final opened = await openUpdate(ref, info);
                      if (!opened && context.mounted) showMessage(context, s.t('update.openFailed'));
                    },
                    child: Text(s.t('update.action')),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            Text(s.t('lang.label'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: <ButtonSegment<String>>[
                ButtonSegment<String>(value: 'id', label: Text(s.t('lang.id'))),
                ButtonSegment<String>(value: 'en', label: Text(s.t('lang.en'))),
              ],
              selected: <String>{locale.languageCode},
              onSelectionChanged: (Set<String> value) => ref.read(localeProvider.notifier).set(Locale(value.first)),
            ),
            const SizedBox(height: 24),
            Text(s.t('account.changeTitle'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(s.t('account.subtitle')),
            const SizedBox(height: 16),
            const ChangePasswordForm(),
            const SizedBox(height: 32),
            OutlinedButton.icon(
              onPressed: _signingOut ? null : _signOut,
              icon: const Icon(Icons.logout),
              label: Text(s.t('nav.signOut')),
            ),
            if (version != null) ...<Widget>[
              const SizedBox(height: 16),
              Center(child: Text(s.t('account.version', <String, Object>{'version': version}))),
            ],
          ],
        ),
      ),
    );
  }
}

/// Lets the signed-in user change their own picture. Needs the permission to change users: without it the API says
/// so and the message is shown.
class _ChangePictureButton extends ConsumerStatefulWidget {
  const _ChangePictureButton();

  @override
  ConsumerState<_ChangePictureButton> createState() => _ChangePictureButtonState();
}

class _ChangePictureButtonState extends ConsumerState<_ChangePictureButton> {
  bool _busy = false;

  Future<void> _change() async {
    final user = ref.read(profileProvider).valueOrNull;
    if (user == null || _busy) return;
    final picked = await ref.read(avatarPickerProvider)();
    if (picked == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(usersRepositoryProvider).setAvatar(user.id, picked.bytes, filename: picked.name);
      ref.invalidate(profileProvider);
    } catch (error) {
      if (mounted) showMessage(context, context.s.errorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(profileProvider).valueOrNull == null) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: _busy ? null : _change,
        icon: const Icon(Icons.photo_camera_outlined),
        label: Text(context.s.t('avatar.change')),
      ),
    );
  }
}
