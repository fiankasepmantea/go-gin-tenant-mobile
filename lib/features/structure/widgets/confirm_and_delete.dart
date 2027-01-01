import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/widgets/confirm_dialog.dart';
import 'package:go_gin_tenant_mobile/core/widgets/feedback.dart';

/// A delete that the API may refuse (409): a unit with users or units below, a position still in use.
Future<void> confirmAndDelete(
  BuildContext context, {
  required String title,
  required String body,
  required String blockedTitle,
  required String blockedBody,
  required Future<void> Function() delete,
}) async {
  final s = context.s;
  final ok = await confirmDialog(context, title: title, body: body, confirmLabel: s.t('structure.delete'), destructive: true);
  if (!ok || !context.mounted) return;
  try {
    await delete();
  } on ApiException catch (error) {
    if (!context.mounted) return;
    if (error.code == 'conflict') {
      await infoDialog(context, title: blockedTitle, body: blockedBody);
    } else {
      showMessage(context, s.errorText(error));
    }
  }
}
