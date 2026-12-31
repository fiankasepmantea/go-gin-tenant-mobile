import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';

/// A message that tells the user only that something happened or failed.
void showMessage(BuildContext context, String text) {
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// A dialog with one message and one close button.
Future<void> infoDialog(BuildContext context, {required String title, required String body}) {
  final s = context.s;
  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: <Widget>[
        FilledButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(s.t('form.close'))),
      ],
    ),
  );
}
