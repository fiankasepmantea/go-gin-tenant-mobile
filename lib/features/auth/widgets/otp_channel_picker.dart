import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';

/// Chooses where a one-time code is sent: `email` or `whatsapp`.
class OtpChannelPicker extends StatelessWidget {
  const OtpChannelPicker({super.key, required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(s.t('otp.channel'), style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: <ButtonSegment<String>>[
            ButtonSegment<String>(value: 'email', label: Text(s.t('otp.channelEmail')), icon: const Icon(Icons.mail_outline)),
            ButtonSegment<String>(value: 'whatsapp', label: Text(s.t('otp.channelWhatsapp')), icon: const Icon(Icons.chat_outlined)),
          ],
          selected: <String>{value},
          onSelectionChanged: (Set<String> next) => onChanged(next.first),
        ),
      ],
    );
  }
}
