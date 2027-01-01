import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/widgets/feedback.dart';
import 'package:go_gin_tenant_mobile/features/account/widgets/contact_change_dialog.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/users_providers.dart';

/// The e-mail address and the WhatsApp number of the signed-in user, with the buttons to change them. Both go through
/// a one-time code sent to the new value. Hidden until the profile is read.
class ContactCard extends ConsumerWidget {
  const ContactCard({super.key});

  Future<void> _change(BuildContext context, WidgetRef ref, String channel) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => ContactChangeDialog(channel: channel),
    );
    if (saved != true) return;
    ref.invalidate(profileProvider);
    if (context.mounted) showMessage(context, context.s.t('contact.done'));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(profileProvider).valueOrNull;
    if (user == null) return const SizedBox.shrink();
    final s = context.s;
    final phone = user.phone;
    final hasPhone = phone != null && phone.isNotEmpty;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Text(s.t('contact.title'), style: Theme.of(context).textTheme.titleMedium),
          ),
          ListTile(
            leading: const Icon(Icons.mail_outline),
            title: Text(s.t('contact.email')),
            subtitle: Text(user.email.isEmpty ? s.t('contact.none') : user.email),
            trailing: TextButton(
              onPressed: () => _change(context, ref, 'email'),
              child: Text(s.t('contact.changeEmail')),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.chat_outlined),
            title: Text(s.t('contact.phone')),
            subtitle: Text(hasPhone ? phone : s.t('contact.none')),
            trailing: TextButton(
              onPressed: () => _change(context, ref, 'whatsapp'),
              child: Text(hasPhone ? s.t('contact.changePhone') : s.t('contact.addPhone')),
            ),
          ),
        ],
      ),
    );
  }
}
